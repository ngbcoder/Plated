import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

import 'voice_commands.dart';
import 'whisper_pack_service.dart';

/// Continuously captures microphone audio, transcribes fixed windows
/// with the on-device Whisper pack, and dispatches parsed voice macros.
class VoiceCommandListener {
  VoiceCommandListener({required this.whisper});

  /// 3 seconds of mono 16 kHz PCM16 per transcription window.
  static const int _windowBytes = 16000 * 2 * 3;

  final WhisperPackService whisper;
  final AudioRecorder _recorder = AudioRecorder();
  final BytesBuilder _buffer = BytesBuilder(copy: false);

  StreamSubscription<Uint8List>? _subscription;
  void Function(VoiceCommand)? _onCommand;
  void Function(String)? _onTranscript;
  bool _active = false;
  bool _transcribing = false;

  bool get isListening => _active;

  Future<void> start({
    required void Function(VoiceCommand command) onCommand,
    void Function(String transcript)? onTranscript,
  }) async {
    if (_active) return;
    if (!await _recorder.hasPermission()) {
      throw Exception('Microphone permission was denied.');
    }
    _onCommand = onCommand;
    _onTranscript = onTranscript;
    _buffer.clear();
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );
    _active = true;
    _subscription = stream.listen((chunk) {
      _buffer.add(chunk);
      _maybeTranscribeWindow();
    }, onError: (_) {});
  }

  Future<void> _maybeTranscribeWindow() async {
    if (!_active || _transcribing || _buffer.length < _windowBytes) return;
    _transcribing = true;
    final bytes = _buffer.takeBytes();
    try {
      final text = await whisper.transcribe(pcm16leToFloat32(bytes));
      if (text.isEmpty || !_active) return;
      _onTranscript?.call(text);
      final command = parseVoiceCommand(text);
      if (command.type != VoiceCommandType.unknown) {
        _onCommand?.call(command);
      }
    } catch (_) {
      // Keep listening; the next window may transcribe cleanly.
    } finally {
      _transcribing = false;
      // Audio buffered while transcribing may already fill a window.
      _maybeTranscribeWindow();
    }
  }

  Future<void> stop() async {
    _active = false;
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _recorder.stop();
    } catch (_) {
      // Recorder already stopped.
    }
    _buffer.clear();
  }
}

final voiceCommandListenerProvider = Provider<VoiceCommandListener>((ref) {
  final listener = VoiceCommandListener(
    whisper: ref.read(whisperPackServiceProvider),
  );
  ref.onDispose(() => listener.stop());
  return listener;
});
