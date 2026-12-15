import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

import 'voice_commands.dart';
import 'voice_segmenter.dart';
import 'whisper_pack_service.dart';

/// Continuously captures microphone audio, endpoint-segments it into
/// utterances with [VoiceSegmenter], transcribes each with the
/// on-device Whisper pack, and dispatches parsed voice macros.
///
/// Robustness vs. the original fixed-3-second-window design:
/// - segmentation follows speech pauses, so commands aren't split
///   across arbitrary boundaries and Whisper never sees pure silence;
/// - stream errors are reported via `onError` and stop listening
///   visibly, instead of dying silently while the UI says "on";
/// - while a transcription is running, at most one newer segment is
///   kept (the latest) — stale audio is dropped rather than pile up
///   into a merged multi-command window;
/// - [pause]/[resume] let Cook Mode mute the mic while TTS is speaking
///   so the phone doesn't transcribe its own narration.
class VoiceCommandListener {
  VoiceCommandListener({
    this._whisper,
    this.transcriber,
    VoiceSegmenter? segmenter,
  }) : _segmenter = segmenter ?? VoiceSegmenter() {
    assert(
      _whisper != null || transcriber != null,
      'Provide a whisper service or a transcriber for testing.',
    );
  }

  /// Optional transcription seam for tests; defaults to [WhisperPackService].
  final Future<String> Function(Float32List samples)? transcriber;

  final WhisperPackService? _whisper;
  final VoiceSegmenter _segmenter;
  final AudioRecorder _recorder = AudioRecorder();

  StreamSubscription<Uint8List>? _subscription;
  void Function(VoiceCommand command)? _onCommand;
  void Function(String transcript)? _onTranscript;
  void Function(String message)? _onError;
  bool _active = false;
  bool _paused = false;
  bool _transcribing = false;
  Float32List? _pendingSegment;
  int _generation = 0;

  bool get isListening => _active;

  Future<void> start({
    required void Function(VoiceCommand command) onCommand,
    void Function(String transcript)? onTranscript,
    void Function(String message)? onError,
  }) async {
    if (_active) return;
    if (!await _recorder.hasPermission()) {
      throw Exception('Microphone permission was denied.');
    }
    _onCommand = onCommand;
    _onTranscript = onTranscript;
    _onError = onError;
    _generation++;
    _paused = false;
    _pendingSegment = null;
    _segmenter.reset();
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        // Kitchen noise + the phone's own speaker make AEC/NS worth
        // asking for; the platform ignores them where unsupported.
        echoCancel: true,
        noiseSuppress: true,
      ),
    );
    _active = true;
    _subscription = stream.listen(
      (chunk) {
        if (!_active || _paused) return;
        for (final segment in _segmenter.feed(chunk)) {
          _handleSegment(segment);
        }
      },
      onError: (Object error, StackTrace _) => _handleStreamFailure(error),
      onDone: () => _handleStreamFailure('Audio stream ended unexpectedly.'),
    );
  }

  /// Discards incoming audio until [resume]. Used while TTS speaks.
  Future<void> pause() async {
    if (!_active || _paused) return;
    _paused = true;
    _segmenter.reset();
    _pendingSegment = null;
  }

  /// Resumes after [pause], discarding any partial segment.
  Future<void> resume() async {
    if (!_active) return;
    _paused = false;
    _segmenter.reset();
    _pendingSegment = null;
  }

  Future<void> stop() async {
    _active = false;
    _paused = false;
    _generation++;
    await _subscription?.cancel();
    _subscription = null;
    _segmenter.reset();
    _pendingSegment = null;
    try {
      await _recorder.stop();
    } catch (e) {
      debugPrint('Voice recorder stop failed (already stopped?): $e');
    }
  }

  void _handleSegment(Float32List segment) {
    if (_transcribing) {
      // Keep only the freshest segment; stale speech would only
      // produce a late, confusing command.
      _pendingSegment = segment;
      return;
    }
    unawaited(_transcribe(segment));
  }

  Future<void> _transcribe(Float32List segment) async {
    _transcribing = true;
    final generation = _generation;
    try {
      final transcribe = transcriber ?? _whisper!.transcribe;
      final text = await transcribe(segment);
      // Drop results that arrive after stop/restart or while paused
      // for TTS playback — acting on them would be wrong/late.
      if (generation != _generation || !_active || _paused) return;
      if (text.isEmpty) return;
      _onTranscript?.call(text);
      final command = parseVoiceCommand(text);
      if (command.type != VoiceCommandType.unknown) {
        _onCommand?.call(command);
      }
    } catch (e) {
      // Transient decode failures shouldn't kill listening; the next
      // utterance may transcribe cleanly.
      debugPrint('Voice transcription failed: $e');
    } finally {
      _transcribing = false;
      final pending = _pendingSegment;
      _pendingSegment = null;
      if (pending != null && _active && !_paused) {
        unawaited(_transcribe(pending));
      }
    }
  }

  void _handleStreamFailure(Object error) {
    if (!_active) return;
    _active = false;
    _paused = false;
    _generation++;
    _segmenter.reset();
    _pendingSegment = null;
    final subscription = _subscription;
    _subscription = null;
    unawaited(subscription?.cancel());
    unawaited(
      _recorder.stop().catchError((Object e) {
        debugPrint('Voice recorder stop after failure failed: $e');
        return null;
      }),
    );
    _onError?.call('Voice control stopped: $error');
  }
}

final voiceCommandListenerProvider = Provider<VoiceCommandListener>((ref) {
  final listener = VoiceCommandListener(
    whisper: ref.read(whisperPackServiceProvider),
  );
  ref.onDispose(() => listener.stop());
  return listener;
});
