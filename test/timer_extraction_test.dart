import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/recipe_box/timer_extraction.dart';

void main() {
  group('TimerTextParser.extract', () {
    test('finds a simple duration', () {
      final matches = TimerTextParser.extract('Bake for 25 minutes.');
      expect(matches, hasLength(1));
      expect(matches.single.duration, const Duration(minutes: 25));
      expect(matches.single.matchedText, contains('25 minutes'));
    });

    test('combines hours and minutes into one timer', () {
      final matches = TimerTextParser.extract('Simmer 1 hour 30 minutes');
      expect(matches, hasLength(1));
      expect(matches.single.duration, const Duration(minutes: 90));
    });

    test('ranges use the high end', () {
      final matches = TimerTextParser.extract('Cook 10-12 minutes');
      expect(matches.single.duration, const Duration(minutes: 12));
    });

    test('handles seconds and decimals', () {
      expect(
        TimerTextParser.extract('Wait 90 seconds').single.duration,
        const Duration(seconds: 90),
      );
      expect(
        TimerTextParser.extract('about 1.5 hours').single.duration,
        const Duration(minutes: 90),
      );
    });

    test('handles "a minute"', () {
      expect(
        TimerTextParser.extract('rest for a minute').single.duration,
        const Duration(minutes: 1),
      );
    });

    test('multiple durations in one step', () {
      final matches = TimerTextParser.extract(
        'Boil 10 minutes, then rest 5 minutes',
      );
      expect(matches.map((m) => m.duration), [
        const Duration(minutes: 10),
        const Duration(minutes: 5),
      ]);
    });

    test('no duration yields no matches', () {
      expect(TimerTextParser.extract('Stir the sauce.'), isEmpty);
      expect(TimerTextParser.parseDuration('Stir the sauce.'), isNull);
    });
  });

  test('parseDuration returns the first match', () {
    expect(
      TimerTextParser.parseDuration('set timer for 5 minutes'),
      const Duration(minutes: 5),
    );
  });
}
