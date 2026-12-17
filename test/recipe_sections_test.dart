import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/recipe_box/recipe_sections.dart';

void main() {
  group('sectionHeadingOf', () {
    test('recognises markdown headings', () {
      expect(sectionHeadingOf('## Prep the meat'), 'Prep the meat');
      expect(sectionHeadingOf('# Prep the meat'), 'Prep the meat');
      expect(sectionHeadingOf('### For the sauce:'), 'For the sauce');
      expect(sectionHeadingOf('## Cook ##'), 'Cook');
    });

    test('recognises legacy dash-wrapped headings', () {
      expect(sectionHeadingOf('--- Prep the meat ---'), 'Prep the meat');
      expect(sectionHeadingOf('---Prep The Meat---'), 'Prep The Meat');
      expect(sectionHeadingOf('-- Simmer --'), 'Simmer');
      expect(sectionHeadingOf('--- Prep the meat'), 'Prep the meat');
    });

    test('bare separators are empty headings', () {
      expect(sectionHeadingOf('---'), '');
      expect(sectionHeadingOf('***'), '');
    });

    test('whole-line bold short phrases are headings', () {
      expect(sectionHeadingOf('**Prep the meat**'), 'Prep the meat');
    });

    test('ordinary steps are not headings', () {
      expect(sectionHeadingOf('Chop the meat into cubes.'), isNull);
      expect(sectionHeadingOf('- Chop the onion.'), isNull);
      expect(sectionHeadingOf('#1 can tomatoes, drained'), isNull);
      expect(sectionHeadingOf('Add 1 - 2 cups of flour.'), isNull);
      expect(sectionHeadingOf(''), isNull);
      expect(sectionHeadingOf('   '), isNull);
    });

    test('long dashed sentences are not headings', () {
      const sentence =
          '--- Season the meat generously with salt and pepper and set aside for fifteen minutes at room temperature ---';
      expect(sectionHeadingOf(sentence), isNull);
    });
  });

  group('canonicalInstructionLines', () {
    test('rewrites legacy headings and drops separators', () {
      expect(
        canonicalInstructionLines([
          '--- Prep the meat ---',
          'Chop the meat.',
          '---',
          '## Cook it',
          'Sear the meat.',
        ]),
        ['## Prep the meat', 'Chop the meat.', '## Cook it', 'Sear the meat.'],
      );
    });

    test('formatSectionHeading strips decorations', () {
      expect(formatSectionHeading('Prep the meat:'), '## Prep the meat');
      expect(formatSectionHeading('--- Prep the meat ---'), '## Prep the meat');
    });
  });
}
