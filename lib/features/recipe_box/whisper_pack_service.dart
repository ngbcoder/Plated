import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// One downloadable Whisper model file (size + SHA-256 verified).
class WhisperPackFile {
  const WhisperPackFile({
    required this.name,
    required this.url,
    required this.sizeBytes,
    this.sha256,
  });

  final String name;
  final String url;
  final int sizeBytes;
  final String? sha256;
}

/// Downloads and loads the on-demand Whisper "base" int8 voice pack
/// (sherpa-onnx ONNX export of openai/whisper-base, ~153 MB) used for
/// hands-free voice macros in Cook Mode. Kept out of the APK: users
/// explicitly download it once, on Wi-Fi ideally.
class WhisperPackService {
  WhisperPackService({http.Client? httpClient, this.directoryProvider})
    : _client = httpClient ?? http.Client();

  static const String _baseUrl =
      'https://huggingface.co/csukuangfj/sherpa-onnx-whisper-base/resolve/main';

  static const List<WhisperPackFile> files = [
    WhisperPackFile(
      name: 'base-encoder.int8.onnx',
      url: '$_baseUrl/base-encoder.int8.onnx',
      sizeBytes: 29120534,
      sha256:
          '0b8fb1304b6109976038efff5ace81720e00386f3ff6b54ee8c75291ca0a1e11',
    ),
    WhisperPackFile(
      name: 'base-decoder.int8.onnx',
      url: '$_baseUrl/base-decoder.int8.onnx',
      sizeBytes: 130672026,
      sha256:
          '9759d217388a01b3a4c7c15533201067b48ae819c4daafc8624e64b9409dc02d',
    ),
    WhisperPackFile(
      name: 'base-tokens.txt',
      url: '$_baseUrl/base-tokens.txt',
      sizeBytes: 816730,
    ),
  ];

  static int get totalBytes =>
      files.fold(0, (sum, file) => sum + file.sizeBytes);

  final http.Client _client;
  final Future<Directory> Function()? directoryProvider;
  sherpa.OfflineRecognizer? _recognizer;

  String _join(Directory dir, String name) =>
      '${dir.path}${Platform.pathSeparator}$name';

  Future<Directory> packDirectory() async {
    final base =
        await (directoryProvider?.call() ?? getApplicationSupportDirectory());
    final dir = Directory(_join(base, 'whisper-base-int8'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<bool> isDownloaded() async {
    final dir = await packDirectory();
    for (final file in files) {
      final target = File(_join(dir, file.name));
      if (!await target.exists() || await target.length() != file.sizeBytes) {
        return false;
      }
    }
    return true;
  }

  /// Downloads missing/corrupt pack files, verifying size and SHA-256.
  /// [onProgress] receives 0..1 across the whole pack.
  Future<void> download({
    required void Function(double progress) onProgress,
  }) async {
    final dir = await packDirectory();
    var received = 0;
    for (final file in files) {
      final target = File(_join(dir, file.name));
      if (await target.exists() && await target.length() == file.sizeBytes) {
        received += file.sizeBytes;
        onProgress(received / totalBytes);
        continue;
      }
      final part = File('${target.path}.part');
      if (await part.exists()) await part.delete();
      final request = http.Request('GET', Uri.parse(file.url));
      final response = await _client.send(request);
      if (response.statusCode != 200) {
        throw Exception(
          'Download of ${file.name} failed (HTTP ${response.statusCode}).',
        );
      }
      final sink = part.openWrite();
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress((received / totalBytes).clamp(0.0, 1.0));
      }
      await sink.close();

      if (await part.length() != file.sizeBytes) {
        await part.delete();
        throw Exception('Incomplete download of ${file.name}. Try again.');
      }
      final expectedSha = file.sha256;
      if (expectedSha != null) {
        final digest = await sha256.bind(part.openRead()).first;
        if (digest.toString() != expectedSha) {
          await part.delete();
          throw Exception('Checksum mismatch for ${file.name}. Try again.');
        }
      }
      if (await target.exists()) await target.delete();
      await part.rename(target.path);
    }
    onProgress(1.0);
  }

  Future<sherpa.OfflineRecognizer> _loadRecognizer() async {
    final existing = _recognizer;
    if (existing != null) return existing;
    await sherpa.initBindingsAsync();
    final dir = await packDirectory();
    final config = sherpa.OfflineRecognizerConfig(
      model: sherpa.OfflineModelConfig(
        whisper: sherpa.OfflineWhisperModelConfig(
          encoder: _join(dir, files[0].name),
          decoder: _join(dir, files[1].name),
          language: 'en',
          task: 'transcribe',
        ),
        tokens: _join(dir, files[2].name),
        numThreads: 2,
        provider: 'cpu',
        debug: false,
      ),
      decodingMethod: 'greedy_search',
    );
    final recognizer = sherpa.OfflineRecognizer(config);
    _recognizer = recognizer;
    return recognizer;
  }

  /// Transcribes mono 16 kHz float samples with the downloaded pack.
  Future<String> transcribe(Float32List samples) async {
    final recognizer = await _loadRecognizer();
    final stream = recognizer.createStream();
    try {
      stream.acceptWaveform(samples: samples, sampleRate: 16000);
      recognizer.decode(stream);
      return recognizer.getResult(stream).text.trim();
    } finally {
      stream.free();
    }
  }

  /// Deletes all downloaded pack files and releases the recognizer.
  Future<void> deletePack() async {
    dispose();
    final dir = await packDirectory();
    await for (final entity in dir.list()) {
      try {
        await entity.delete(recursive: true);
      } catch (_) {
        // Best-effort cleanup.
      }
    }
  }

  void dispose() {
    _recognizer?.free();
    _recognizer = null;
  }
}

/// Converts little-endian PCM16 bytes to normalized float samples.
Float32List pcm16leToFloat32(Uint8List bytes) {
  final frames = bytes.lengthInBytes ~/ 2;
  final data = ByteData.sublistView(bytes);
  final samples = Float32List(frames);
  for (var i = 0; i < frames; i++) {
    samples[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
  }
  return samples;
}

final whisperPackServiceProvider = Provider<WhisperPackService>((ref) {
  final service = WhisperPackService();
  ref.onDispose(service.dispose);
  return service;
});
