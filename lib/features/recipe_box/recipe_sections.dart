/// Section headings inside a recipe's instruction lines.
///
/// Web-clipped recipes with grouped `HowToSection` instructions (and some
/// Paprika exports) carry headings such as "Prep the meat" between steps.
/// Older imports stored them verbatim as `--- Prep the meat ---`, which
/// then rendered — and was read aloud — as if it were a numbered step.
///
/// The canonical stored form is a markdown heading line (`## Prep the
/// meat`); [sectionHeadingOf] also recognises the legacy dash-wrapped
/// form so recipes saved before this cleanup display correctly without a
/// data migration.
library;

/// Returns the heading text if [line] is a section heading, an empty
/// string for a bare separator line (`---`, `***`, …), or null for a
/// regular instruction line.
String? sectionHeadingOf(String line) {
  final trimmed = line.trim();
  if (trimmed.isEmpty) return null;

  // Bare separator: a rule with no heading text.
  if (RegExp(r'^[-=*_]{2,}$').hasMatch(trimmed)) return '';

  // Markdown heading: `## Prep the meat` (trailing hashes optional).
  final markdown = RegExp(r'^#{1,6}\s+(.+?)\s*$').firstMatch(trimmed);
  if (markdown != null) return _cleanHeading(markdown.group(1)!);

  // Legacy dash-wrapped heading: `--- Prep the meat ---`. Short,
  // non-sentence text only, so dash-wrapped prose is not a heading.
  final dashed = RegExp(r'^-{2,}\s*(.+?)\s*-{2,}$').firstMatch(trimmed);
  if (dashed != null && _looksLikeHeading(dashed.group(1)!)) {
    return _cleanHeading(dashed.group(1)!);
  }

  // Leading dashes only: `--- Prep the meat`. Short, non-sentence text
  // only, so an ordinary step that happens to start with dashes is
  // not mistaken for a heading.
  final leading = RegExp(r'^-{2,}\s+(.+)$').firstMatch(trimmed);
  if (leading != null && _looksLikeHeading(leading.group(1)!)) {
    return _cleanHeading(leading.group(1)!);
  }

  // Whole-line bold short phrase: `**Prep the meat**`.
  final bold = RegExp(r'^\*\*(.+?)\*\*$').firstMatch(trimmed);
  if (bold != null && _looksLikeHeading(bold.group(1)!)) {
    return _cleanHeading(bold.group(1)!);
  }

  return null;
}

/// True if [line] is a section heading or a bare separator line.
bool isSectionLine(String line) => sectionHeadingOf(line) != null;

/// Canonical stored form of a section heading line: `## Prep the meat`.
String formatSectionHeading(String name) => '## ${_cleanHeading(name)}';

/// Canonical form of an instruction line: headings become `## …`, bare
/// separators become null (drop them), anything else is returned trimmed.
String? canonicalInstructionLine(String line) {
  final heading = sectionHeadingOf(line);
  if (heading == null) return line.trim();
  if (heading.isEmpty) return null;
  return formatSectionHeading(heading);
}

/// [canonicalInstructionLine] applied to a list of lines.
List<String> canonicalInstructionLines(Iterable<String> lines) => lines
    .map(canonicalInstructionLine)
    .whereType<String>()
    .where((line) => line.isNotEmpty)
    .toList();

bool _looksLikeHeading(String text) {
  final trimmed = text.trim();
  return trimmed.length <= 80 &&
      !trimmed.endsWith('.') &&
      !trimmed.endsWith('!') &&
      !trimmed.endsWith('?');
}

String _cleanHeading(String text) {
  var heading = text.trim();
  // Strip decorations left over from any source format: surrounding
  // bold markers, trailing markdown hashes/dashes, trailing colon.
  heading = heading.replaceFirst(RegExp(r'^\*\*'), '');
  heading = heading.replaceFirst(RegExp(r'\*\*$'), '');
  heading = heading.replaceFirst(RegExp(r'^#{1,6}\s*'), '');
  heading = heading.replaceFirst(RegExp(r'^-{2,}\s*'), '');
  heading = heading.replaceAll(RegExp(r'\s*(?:#*\s*-{2,}|#{1,6})\s*$'), '');
  heading = heading.replaceFirst(RegExp(r'[:\s]+$'), '');
  return heading.trim();
}
