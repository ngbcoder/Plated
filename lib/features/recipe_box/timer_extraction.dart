/// A duration mention found in instruction text.
class TimerMatch {
  const TimerMatch({
    required this.duration,
    required this.matchedText,
    required this.start,
    required this.end,
  });

  final Duration duration;
  final String matchedText;
  final int start;
  final int end;
}

/// Extracts cooking durations ("12 minutes", "1 hour 30 minutes",
/// "10-12 minutes", "90 seconds") from instruction text so they can be
/// offered as tappable inline timers in Cook Mode.
class TimerTextParser {
  static const String _number = r'(\d+\s+\d+/\d+|\d+/\d+|\d+(?:\.\d+)?)';
  static const String _unit =
      r'(hours?|hrs?|h|minutes?|mins?|m|seconds?|secs?|s)';

  /// Combined form first: "1 hour 30 minutes" is one 90-minute timer,
  /// not two separate ones.
  static final RegExp _combined = RegExp(
    '$_number\\s*$_unit\\s*(?:and\\s*)?$_number\\s*$_unit\\b',
    caseSensitive: false,
  );

  static final RegExp _range = RegExp(
    '$_number\\s*(?:-|–|to)\\s*$_number\\s*$_unit\\b',
    caseSensitive: false,
  );

  static final RegExp _single = RegExp(
    '(?:\\b$_number\\s*$_unit\\b|\\b(?:a|an)\\s+(hours?|minutes?|seconds?)\\b)',
    caseSensitive: false,
  );

  static List<TimerMatch> extract(String text) {
    final matches = <TimerMatch>[];

    void addFrom(
      RegExpMatch match,
      double Function(RegExpMatch) valueOf,
      String unit,
    ) {
      final seconds = valueOf(match) * _unitSeconds(unit);
      if (seconds <= 0) return;
      final duration = Duration(milliseconds: (seconds * 1000).round());
      if (duration <= Duration.zero) return;
      matches.add(
        TimerMatch(
          duration: duration,
          matchedText: match.group(0)!,
          start: match.start,
          end: match.end,
        ),
      );
    }

    bool overlaps(TimerMatch candidate) =>
        matches.any((m) => candidate.start < m.end && candidate.end > m.start);

    for (final match in _combined.allMatches(text)) {
      // Groups: 1=num1, 2=unit1, 3=num2, 4=unit2.
      addFrom(match, (m) {
        final a = _parseNumber(m.group(1)!) * _unitSeconds(m.group(2)!);
        final b = _parseNumber(m.group(3)!) * _unitSeconds(m.group(4)!);
        return (a + b) / _unitSeconds(m.group(2)!);
      }, match.group(2)!);
    }
    for (final match in _range.allMatches(text)) {
      // Groups: 1=low, 2=high, 3=unit. A range timer uses the high end.
      final candidate = TimerMatch(
        duration: Duration(
          milliseconds:
              (_parseNumber(match.group(2)!) *
                      _unitSeconds(match.group(3)!) *
                      1000)
                  .round(),
        ),
        matchedText: match.group(0)!,
        start: match.start,
        end: match.end,
      );
      if (candidate.duration > Duration.zero && !overlaps(candidate)) {
        matches.add(candidate);
      }
    }
    for (final match in _single.allMatches(text)) {
      // Groups: 1=number (numeric form), 2=unit, 3=unit (a/an form).
      final isArticleForm = match.group(3) != null;
      final value = isArticleForm ? 1.0 : _parseNumber(match.group(1)!);
      final unit = isArticleForm ? match.group(3)! : match.group(2)!;
      final candidate = TimerMatch(
        duration: Duration(
          milliseconds: (value * _unitSeconds(unit) * 1000).round(),
        ),
        matchedText: match.group(0)!,
        start: match.start,
        end: match.end,
      );
      if (candidate.duration > Duration.zero && !overlaps(candidate)) {
        matches.add(candidate);
      }
    }

    matches.sort((a, b) => a.start.compareTo(b.start));
    return matches;
  }

  /// The first duration mentioned in [text], if any.
  static Duration? parseDuration(String text) {
    final matches = extract(text);
    return matches.isEmpty ? null : matches.first.duration;
  }

  static double _parseNumber(String text) {
    final trimmed = text.trim();
    final mixed = RegExp(r'^(\d+)\s+(\d+)/(\d+)$').firstMatch(trimmed);
    if (mixed != null) {
      final den = double.tryParse(mixed.group(3)!) ?? 1;
      if (den == 0) return 0;
      return (double.tryParse(mixed.group(1)!) ?? 0) +
          (double.tryParse(mixed.group(2)!) ?? 0) / den;
    }
    final fraction = RegExp(r'^(\d+)/(\d+)$').firstMatch(trimmed);
    if (fraction != null) {
      final den = double.tryParse(fraction.group(2)!) ?? 1;
      if (den == 0) return 0;
      return (double.tryParse(fraction.group(1)!) ?? 0) / den;
    }
    return double.tryParse(trimmed) ?? 0;
  }

  static double _unitSeconds(String unit) {
    final lower = unit.toLowerCase();
    if (lower.startsWith('h')) return 3600;
    if (lower.startsWith('m')) return 60;
    return 1; // seconds / secs / s
  }
}
