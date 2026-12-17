import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/recipe_box/fuzzy_duplicates.dart';

RecipeDuplicateCandidate candidate(
  String id,
  String title,
  List<String> ingredients,
) => RecipeDuplicateCandidate(id: id, title: title, ingredients: ingredients);

void main() {
  group('normalizeTitle', () {
    test('lowercases, strips punctuation/articles, singularizes', () {
      expect(
        FuzzyDuplicates.normalizeTitle('The Best Lemon Bars!'),
        'best lemon bar',
      );
      expect(
        FuzzyDuplicates.normalizeTitle('Chicken & Rice'),
        'chicken and rice',
      );
    });

    test('folds accents', () {
      expect(
        FuzzyDuplicates.normalizeTitle('Crème Brûlée'),
        FuzzyDuplicates.normalizeTitle('Creme Brulee'),
      );
    });
  });

  group('levenshteinDistance', () {
    test('known distances', () {
      expect(FuzzyDuplicates.levenshteinDistance('kitten', 'sitting'), 3);
      expect(FuzzyDuplicates.levenshteinDistance('', 'abc'), 3);
      expect(FuzzyDuplicates.levenshteinDistance('same', 'same'), 0);
      expect(FuzzyDuplicates.levenshteinDistance('abc', ''), 3);
    });
  });

  group('titleSimilarity', () {
    test('identical normalized titles score 1', () {
      expect(
        FuzzyDuplicates.titleSimilarity(
          'Chocolate Chip Cookies',
          'chocolate chip cookie!',
        ),
        1.0,
      );
    });

    test('unrelated titles score low', () {
      expect(
        FuzzyDuplicates.titleSimilarity('Tomato Soup', 'Beef Stew'),
        lessThan(0.5),
      );
    });
  });

  group('canonical ingredients', () {
    test('strips quantities, units and descriptors', () {
      expect(
        FuzzyDuplicates.canonicalIngredientName('2 cups chopped fresh basil'),
        'basil',
      );
      expect(FuzzyDuplicates.canonicalIngredientName('1/2 tsp salt'), 'salt');
      expect(FuzzyDuplicates.canonicalIngredientName('3 eggs'), 'egg');
    });

    test('jaccard similarity', () {
      expect(
        FuzzyDuplicates.jaccardSimilarity({'a', 'b', 'c'}, {'b', 'c', 'd'}),
        closeTo(0.5, 0.001),
      );
      expect(FuzzyDuplicates.jaccardSimilarity({}, {}), 1.0);
      expect(FuzzyDuplicates.jaccardSimilarity({'a'}, {}), 0.0);
    });
  });

  group('duplicate scoring', () {
    test('near-identical recipes are flagged', () {
      final a = candidate('a', 'Chocolate Chip Cookies', [
        '2 cups flour',
        '1 cup sugar',
        '1/2 cup butter',
        '2 eggs',
        '1 tsp vanilla extract',
      ]);
      final b = candidate('b', 'Chocolate Chip Cookie', [
        '2 cups flour',
        '1 cup sugar',
        '1/2 cup butter',
        '2 eggs',
        '1 tsp vanilla',
      ]);

      expect(FuzzyDuplicates.duplicateScore(a, b), greaterThanOrEqualTo(0.8));

      final pairs = FuzzyDuplicates.findProbableDuplicatePairs([a, b]);
      expect(pairs, hasLength(1));
      expect(pairs.single.score, greaterThanOrEqualTo(0.8));
      expect(pairs.single.key, 'a|b');
    });

    test('title + ingredient evidence combines below exact titles', () {
      // Titles differ by one word; ingredient sets substantially overlap.
      final a = candidate('a', 'Creamy Tomato Pasta', [
        'pasta',
        'tomatoes',
        'cream',
        'garlic',
        'basil',
      ]);
      final b = candidate('b', 'Tomato Pasta', [
        'pasta',
        'tomatoes',
        'cream',
        'garlic',
        'olive oil',
      ]);

      final score = FuzzyDuplicates.duplicateScore(a, b);
      expect(score, inInclusiveRange(0.5, 1.0));
    });

    test('unrelated recipes are not flagged', () {
      final a = candidate('a', 'Tomato Soup', ['tomatoes', 'onion', 'garlic']);
      final b = candidate('b', 'Beef Stew', ['beef', 'carrots', 'potatoes']);

      expect(FuzzyDuplicates.duplicateScore(a, b), lessThan(0.8));
      expect(FuzzyDuplicates.findProbableDuplicatePairs([a, b]), isEmpty);
    });

    test('pair keys are orientation-independent', () {
      final a = candidate('x-id', 'Pancakes', ['flour', 'eggs']);
      final b = candidate('a-id', 'Pancakes', ['flour', 'eggs']);
      final pairs = FuzzyDuplicates.findProbableDuplicatePairs([a, b]);
      expect(pairs.single.key, 'a-id|x-id');
    });
  });
}
