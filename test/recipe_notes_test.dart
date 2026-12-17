import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/recipe_box/recipe_detail_screen.dart';

void main() {
  group('parseNotesSections', () {
    test('splits markdown headers from body', () {
      final sections = parseNotesSections(
        '### Nutritional Information\n'
        'calories: 339kcal, carbohydrates: 41g, protein: 4g',
      );

      expect(sections, hasLength(1));
      expect(sections.single.header, 'Nutritional Information');
      expect(sections.single.body, contains('calories: 339kcal'));
    });

    test('plain notes become a single headerless section', () {
      final sections = parseNotesSections(
        'Serve warm.\n\nLeftovers freeze well.',
      );

      expect(sections, hasLength(1));
      expect(sections.single.header, isNull);
      expect(sections.single.body, contains('Serve warm.'));
    });

    test('multiple headers split into multiple sections', () {
      final sections = parseNotesSections(
        '# Storage\nKeep airtight.\n## Serving\nServe warm.',
      );

      expect(sections.map((s) => s.header), ['Storage', 'Serving']);
    });
  });

  group('parseNutritionEntries', () {
    test('parses Paprika nutrition lines into label/value entries', () {
      final entries = parseNutritionEntries(
        'calories: 339kcal, carbohydrates: 41g, protein: 4g, fat: 17g, '
        'sodium: 63mg, vitamin a: 530IU, iron: 1.5mg',
      );

      expect(entries, isNotNull);
      expect(entries!.first, (label: 'Calories', value: '339kcal'));
      expect(entries[1].label, 'Carbohydrates');
      expect(entries[1].value, '41g');
      expect(entries.last, (label: 'Iron', value: '1.5mg'));
    });

    test('returns null for non-nutrition text', () {
      expect(parseNutritionEntries('Serve warm with coffee.'), isNull);
      expect(parseNutritionEntries('calories were counted yesterday'), isNull);
    });
  });
}
