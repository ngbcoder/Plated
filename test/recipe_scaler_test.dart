import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/recipe_box/recipe_scaler.dart';

void main() {
  group('ParsedIngredient.formatFraction', () {
    test('formats whole numbers', () {
      expect(ParsedIngredient.formatFraction(4.0), '4');
      expect(ParsedIngredient.formatFraction(1.0), '1');
    });

    test('formats simple fractions', () {
      expect(ParsedIngredient.formatFraction(0.5), '½');
      expect(ParsedIngredient.formatFraction(0.25), '¼');
      expect(ParsedIngredient.formatFraction(0.75), '¾');
      expect(ParsedIngredient.formatFraction(0.333), '⅓');
    });

    test('formats mixed numbers', () {
      expect(ParsedIngredient.formatFraction(1.5), '1 ½');
      expect(ParsedIngredient.formatFraction(2.25), '2 ¼');
      expect(ParsedIngredient.formatFraction(3.75), '3 ¾');
    });
  });

  group('RecipeScaler.parse & formatScaled', () {
    test('parses fractional cups and scales x2', () {
      final parsed = RecipeScaler.parse('1/2 cup (100 g) granulated sugar');
      expect(parsed.quantity, 0.5);
      expect(parsed.unit, 'cup');
      expect(parsed.formatScaled(2.0), '1 cup (100 g) granulated sugar');
    });

    test('parses mixed numbers and scales x0.5', () {
      final parsed = RecipeScaler.parse('3¼ cups all-purpose flour');
      expect(parsed.quantity, 3.25);
      expect(parsed.unit, 'cups');

      // 3.25 * 0.5 = 1.625 -> 1 ⅝ cups all-purpose flour
      expect(parsed.formatScaled(0.5), '1 ⅝ cups all-purpose flour');
    });

    test('handles unquantified text gracefully', () {
      final parsed = RecipeScaler.parse('Salt and pepper to taste');
      expect(parsed.quantity, isNull);
      expect(parsed.formatScaled(2.0), 'Salt and pepper to taste');
    });
  });
}
