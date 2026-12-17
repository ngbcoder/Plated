import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/recipe_box/voice_segmenter.dart';

/// Builds PCM16LE audio from (durationMs, amplitude) runs.
Uint8List _pcm(List<(int, double)> runs) {
  final bytes = BytesBuilder(copy: true);
  for (final (ms, amplitude) in runs) {
    final samples = 16000 * ms ~/ 1000;
    final value = (amplitude * 32767).round();
    final data = ByteData(samples * 2);
    for (var i = 0; i < samples; i++) {
      data.setInt16(i * 2, value, Endian.little);
    }
    bytes.add(data.buffer.asUint8List());
  }
  return bytes.toBytes();
}

const _speech = 0.3;
const _silence = 0.0;

void main() {
  group('VoiceSegmenter', () {
    test('emits nothing for silence only', () {
      final segmenter = VoiceSegmenter();
      expect(segmenter.feed(_pcm([(2000, _silence)])), isEmpty);
    });

    test('emits one segment for speech followed by a pause', () {
      final segmenter = VoiceSegmenter();
      final segments = segmenter.feed(_pcm([(600, _speech), (1200, _silence)]));
      expect(segments, hasLength(1));
      final seconds = segments.single.length / 16000;
      // 600 ms of speech plus up to 200 ms pre-roll and 100 ms tail.
      expect(seconds, inInclusiveRange(0.7, 1.1));
      expect(segments.single.reduce((a, b) => a > b ? a : b), greaterThan(0.2));
    });

    test('discards short clicks and bumps', () {
      final segmenter = VoiceSegmenter();
      final segments = segmenter.feed(_pcm([(40, _speech), (1200, _silence)]));
      expect(segments, isEmpty);
    });

    test('splits two utterances separated by a pause', () {
      final segmenter = VoiceSegmenter();
      final segments = segmenter.feed(
        _pcm([
          (500, _speech),
          (1200, _silence),
          (500, _speech),
          (1200, _silence),
        ]),
      );
      expect(segments, hasLength(2));
    });

    test('handles arbitrary chunk boundaries', () {
      final segmenter = VoiceSegmenter();
      final audio = _pcm([(600, _speech), (1200, _silence)]);
      final segments = <Float32List>[];
      for (var offset = 0; offset < audio.length; offset += 100) {
        final end = (offset + 100).clamp(0, audio.length);
        segments.addAll(segmenter.feed(audio.sublist(offset, end)));
      }
      expect(segments, hasLength(1));
    });

    test('reset discards a partial segment', () {
      final segmenter = VoiceSegmenter();
      expect(segmenter.feed(_pcm([(500, _speech)])), isEmpty);
      segmenter.reset();
      expect(segmenter.feed(_pcm([(1200, _silence)])), isEmpty);
    });
  });
}
