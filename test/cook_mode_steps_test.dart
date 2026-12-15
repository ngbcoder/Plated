import 'package:flutter_test/flutter_test.dart';
import 'package:plated/features/recipe_box/cook_mode_steps.dart';

void main() {
  group('splitSteps', () {
    test('splits numbered lines into single actions', () {
      final steps = CookModeSteps.splitSteps([
        'Step 1. Preheat the oven to 350 degrees. Grease the pan.',
        '2) Mix the flour and sugar. Add the eggs.',
      ]);

      expect(steps.map((s) => s.text), [
        'Preheat the oven to 350 degrees.',
        'Grease the pan.',
        'Mix the flour and sugar.',
        'Add the eggs.',
      ]);
    });

    test('scopes ingredients to the steps that mention them', () {
      final steps = CookModeSteps.splitSteps(
        ['Chop the onion. Add the basil leaves and simmer. Served hot.'],
        ingredients: ['2 cups chopped fresh basil', '1 tsp salt'],
      );

      final basilStep = steps.firstWhere((s) => s.text.contains('basil'));
      expect(basilStep.ingredientLines, ['2 cups chopped fresh basil']);
      final first = steps.first;
      expect(first.ingredientLines, isEmpty);
    });

    test('empty input yields no steps', () {
      expect(CookModeSteps.splitSteps(const []), isEmpty);
      expect(CookModeSteps.splitSteps(const ['', '  ']), isEmpty);
    });
  });

  group('scaleStepText', () {
    test('scales unit-bearing quantities only', () {
      expect(
        CookModeSteps.scaleStepText(
          'Add 2 cups flour and bake 12 minutes at 350 degrees',
          2,
        ),
        'Add 4 cups flour and bake 12 minutes at 350 degrees',
      );
    });

    test('scales fractions', () {
      expect(
        CookModeSteps.scaleStepText('Stir in 1/2 tsp vanilla', 2),
        'Stir in 1 tsp vanilla',
      );
    });

    test('ratio 1 returns text unchanged', () {
      const text = 'Add 2 cups flour';
      expect(CookModeSteps.scaleStepText(text, 1), text);
    });
  });
}
