import 'dart:math' as math;
import 'dart:typed_data';

/// Speech endpointing for the Cook Mode microphone stream.
///
/// Fed a continuous mono PCM16LE byte stream (see `record`), emits one
/// [Float32List] per utterance: a segment starts after speech energy is
/// detected, ends after a pause in speech, and is discarded if it is
/// only a click/bump. Pure Dart so it can be unit tested without audio
/// hardware. Replaces the old fixed 3-second chopping, which routinely
/// split commands across window boundaries and sent pure silence to
/// Whisper (which hallucinates text for silence).
class VoiceSegmenter {
  VoiceSegmenter({this.sampleRate = 16000, this.speechThreshold = 0.02});

  /// Sample rate of the incoming PCM stream.
  final int sampleRate;

  /// RMS amplitude (normalized float, 0..1) at/above which a 20 ms
  /// frame counts as speech. Room tone on phone mics is typically well
  /// below this; close-range speech is well above it.
  final double speechThreshold;

  static const int _frameMs = 20;
  static const int _startFrames = 2; // 40 ms of speech to open a segment
  static const int _minSpeechFrames = 15; // 300 ms of speech minimum
  static const int _endSilenceFrames = 35; // 700 ms pause ends a segment
  static const int _trailingKeepFrames = 5; // 100 ms tail kept on emit
  static const int _preRollFrames = 10; // 200 ms kept before onset
  static const int _maxSegmentFrames = 310; // ~6 s hard cap per segment

  int get _frameSamples => sampleRate * _frameMs ~/ 1000;
  int get _frameBytes => _frameSamples * 2;

  final BytesBuilder _pending = BytesBuilder(copy: true);
  final List<Float32List> _preRoll = [];
  List<Float32List> _segment = [];
  bool _active = false;
  int _candidateFrames = 0;
  int _speechFrames = 0;
  int _silenceFrames = 0;
  int _lastSpeechFrame = -1;

  /// Feeds the next chunk of PCM16LE audio. Returns any segments that
  /// completed while consuming it (usually none, occasionally one).
  List<Float32List> feed(Uint8List bytes) {
    _pending.add(bytes);
    final completed = <Float32List>[];
    while (_pending.length >= _frameBytes) {
      final all = _pending.takeBytes();
      final frame = Float32List(_frameSamples);
      final data = ByteData.sublistView(all, 0, _frameBytes);
      for (var i = 0; i < _frameSamples; i++) {
        frame[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
      }
      _pending
        ..clear()
        ..add(all.sublist(_frameBytes));
      final segment = _processFrame(frame);
      if (segment != null) completed.add(segment);
    }
    return completed;
  }

  /// Drops all buffered audio and state (pause/stop boundaries).
  void reset() {
    _pending.clear();
    _preRoll.clear();
    _segment = [];
    _active = false;
    _candidateFrames = 0;
    _speechFrames = 0;
    _silenceFrames = 0;
    _lastSpeechFrame = -1;
  }

  Float32List? _processFrame(Float32List frame) {
    if (!_active) {
      _preRoll.add(frame);
      if (_preRoll.length > _preRollFrames) _preRoll.removeAt(0);
      if (_rms(frame) >= speechThreshold) {
        _candidateFrames++;
        if (_candidateFrames >= _startFrames) {
          _active = true;
          _segment = List.of(_preRoll);
          _speechFrames = _candidateFrames;
          _silenceFrames = 0;
          _lastSpeechFrame = _segment.length - 1;
          _candidateFrames = 0;
          _preRoll.clear();
        }
      } else {
        _candidateFrames = 0;
      }
      return null;
    }

    _segment.add(frame);
    if (_rms(frame) >= speechThreshold) {
      _silenceFrames = 0;
      _speechFrames++;
      _lastSpeechFrame = _segment.length - 1;
    } else {
      _silenceFrames++;
    }
    final ended =
        _silenceFrames >= _endSilenceFrames ||
        _segment.length >= _maxSegmentFrames;
    if (!ended) return null;
    return _emit();
  }

  Float32List? _emit() {
    final speechFrames = _speechFrames;
    final keepFrames = math.min(
      _segment.length,
      _lastSpeechFrame + 1 + _trailingKeepFrames,
    );
    final frames = _segment.take(keepFrames).toList();
    _segment = [];
    _active = false;
    _speechFrames = 0;
    _silenceFrames = 0;
    _lastSpeechFrame = -1;
    _candidateFrames = 0;
    if (speechFrames < _minSpeechFrames) return null;
    final samples = Float32List(frames.length * _frameSamples);
    var offset = 0;
    for (final frame in frames) {
      samples.setRange(offset, offset + frame.length, frame);
      offset += frame.length;
    }
    return samples;
  }

  static double _rms(Float32List frame) {
    var sum = 0.0;
    for (final sample in frame) {
      sum += sample * sample;
    }
    return math.sqrt(sum / frame.length);
  }
}
