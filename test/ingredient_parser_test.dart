import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/planning/ingredient_parser.dart';

void main() {
  group('IngredientParser.parse', () {
    test('normalizes volume to milliliters and classifies baking', () {
      final parsed = IngredientParser.parse('2 cups all-purpose flour');
      expect(parsed.quantity, closeTo(473.18, 0.6));
      expect(parsed.unit, 'ml');
      expect(parsed.dimension, QuantityDimension.volume);
      expect(parsed.name, 'all-purpose flour');
      expect(parsed.aisle, GroceryAisle.baking);
    });

    test('normalizes mass to grams and classifies meat', () {
      final parsed = IngredientParser.parse('1 lb ground beef');
      expect(parsed.quantity, closeTo(453.59, 0.01));
      expect(parsed.unit, 'g');
      expect(parsed.dimension, QuantityDimension.mass);
      expect(parsed.name, 'ground beef');
      expect(parsed.aisle, GroceryAisle.meat);
    });

    test('fractions and small units', () {
      final parsed = IngredientParser.parse('1/2 tsp vanilla extract');
      expect(parsed.quantity, closeTo(2.46, 0.01));
      expect(parsed.unit, 'ml');
      expect(parsed.aisle, GroceryAisle.baking);
    });

    test('count items without units become pieces', () {
      final parsed = IngredientParser.parse('3 eggs');
      expect(parsed.quantity, 3);
      expect(parsed.unit, 'piece');
      expect(parsed.dimension, QuantityDimension.count);
      expect(parsed.aisle, GroceryAisle.dairy);
      expect(parsed.displayLine, '3 eggs');
    });

    test('article quantities ("a bunch of cilantro")', () {
      final parsed = IngredientParser.parse('a bunch of fresh cilantro');
      expect(parsed.quantity, 1);
      expect(parsed.unit, 'bunch');
      expect(parsed.aisle, GroceryAisle.produce);
    });

    test('canned goods via unit and via phrase', () {
      final canned = IngredientParser.parse('1 can (14 oz) diced tomatoes');
      expect(canned.aisle, GroceryAisle.cannedGoods);
      expect(canned.name, 'tomatoes');

      final paste = IngredientParser.parse('2 tbsp tomato paste');
      expect(paste.aisle, GroceryAisle.cannedGoods);
    });

    test('unquantified lines stay quantity-less', () {
      final parsed = IngredientParser.parse('salt to taste');
      expect(parsed.hasQuantity, isFalse);
      expect(parsed.name, 'salt to taste');
      expect(parsed.displayLine, 'salt to taste');
    });

    test('name drops prep suffix after first comma', () {
      final parsed = IngredientParser.parse('1 onion, finely chopped');
      expect(parsed.name, 'onion');
      expect(parsed.aisle, GroceryAisle.produce);
    });
  });

  group('normalizeQuantity', () {
    test('converts common synonyms', () {
      expect(
        IngredientParser.normalizeQuantity(2, 'oz').value,
        closeTo(56.7, 0.01),
      );
      expect(
        IngredientParser.normalizeQuantity(1, 'tbsp').value,
        closeTo(14.79, 0.01),
      );
      expect(IngredientParser.normalizeQuantity(3, null).unit, 'piece');
      expect(
        IngredientParser.normalizeQuantity(1, 'kg').dimension,
        QuantityDimension.mass,
      );
    });
  });
}
