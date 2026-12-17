import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/planning/grocery_list_builder.dart';
import 'package:castiron/features/planning/ingredient_parser.dart';

void main() {
  group('GroceryListBuilder.build', () {
    test('sums quantities across recipes in canonical units', () {
      final items = GroceryListBuilder.build([
        (
          recipeId: 'r1',
          ingredientLines: ['2 cups flour', '1 tsp salt', '3 eggs'],
        ),
        (
          recipeId: 'r2',
          ingredientLines: [
            '1 cup flour',
            '1/2 tsp salt',
            '2 eggs',
            '1 lb ground beef',
          ],
        ),
      ]);

      final flour = items.firstWhere((i) => i.name == 'flour');
      expect(flour.quantity, closeTo(3 * 236.588, 0.1));
      expect(flour.unit, 'ml');
      expect(flour.recipeIds, {'r1', 'r2'});

      final salt = items.firstWhere((i) => i.name == 'salt');
      expect(salt.quantity, closeTo(1.5 * 4.92892, 0.01));

      final eggs = items.firstWhere((i) => i.name == 'eggs');
      expect(eggs.quantity, 5);
      expect(eggs.unit, 'piece');

      final beef = items.firstWhere((i) => i.name == 'ground beef');
      expect(beef.quantity, closeTo(453.59, 0.01));
      expect(beef.aisle, GroceryAisle.meat);
    });

    test('results are grouped/sorted by aisle then name', () {
      final items = GroceryListBuilder.build([
        (
          recipeId: 'r1',
          ingredientLines: ['1 lb ground beef', '3 eggs', '2 cups flour'],
        ),
      ]);

      expect(items.map((i) => i.aisle), [
        GroceryAisle.dairy,
        GroceryAisle.baking,
        GroceryAisle.meat,
      ]);
    });

    test('unquantified entries merge by name with quantity null', () {
      final items = GroceryListBuilder.build([
        (recipeId: 'r1', ingredientLines: ['salt to taste']),
        (recipeId: 'r2', ingredientLines: ['salt to taste']),
      ]);

      expect(items, hasLength(1));
      expect(items.single.quantity, isNull);
      expect(items.single.recipeIds, {'r1', 'r2'});
    });

    test('same name in different dimensions stays separate', () {
      final items = GroceryListBuilder.build([
        (
          recipeId: 'r1',
          ingredientLines: ['1 cup grated cheese', '2 slices cheese'],
        ),
      ]);

      expect(items.where((i) => i.name == 'cheese'), hasLength(2));
    });

    test('formatGroceryQuantity uses friendly kitchen units', () {
      expect(formatGroceryQuantity(29.5735, 'ml'), '2 tbsp');
      expect(formatGroceryQuantity(473.176, 'ml'), '2 cups');
      expect(formatGroceryQuantity(236.588, 'ml'), '1 cup');
      expect(formatGroceryQuantity(4.92892, 'ml'), '1 tsp');
      expect(formatGroceryQuantity(453.592, 'g'), '1 lb');
      expect(formatGroceryQuantity(28.35, 'g'), '1 oz');
      expect(formatGroceryQuantity(500, 'g'), '500 g');
      expect(formatGroceryQuantity(250, 'ml'), contains('ml'));
      expect(formatGroceryQuantity(3, 'piece'), '3');
      expect(formatGroceryQuantity(1500, 'ml'), contains('l'));
    });

    test('display promotes grams/milliliters at 1000+', () {
      final items = GroceryListBuilder.build([
        (recipeId: 'r1', ingredientLines: ['5 cups flour']),
      ]);

      expect(items.single.displayQuantity?.unit, 'l');
      expect(items.single.displayLine, startsWith('1.2 l flour'));
    });
  });
}
