import 'package:flutter_test/flutter_test.dart';
import 'package:plated/features/importer/web_clipper.dart';

void main() {
  group('WebClipper ISO 8601 duration parser', () {
    test('parses PT20M correctly', () {
      expect(WebClipper.parseIsoDuration('PT20M'), 20);
    });

    test('parses PT1H30M correctly', () {
      expect(WebClipper.parseIsoDuration('PT1H30M'), 90);
    });

    test('parses empty or invalid duration', () {
      expect(WebClipper.parseIsoDuration(''), 0);
      expect(WebClipper.parseIsoDuration(null), 0);
    });
  });

  group('WebClipper JSON-LD extraction', () {
    test('extracts Schema.org Recipe JSON-LD successfully', () {
      const html = '''
        <html lang="en">
          <head>
            <script type="application/ld+json">
            {
              "@context": "https://schema.org/",
              "@type": "Recipe",
              "name": "Classic Pancakes",
              "description": "Fluffy homemade pancakes.",
              "prepTime": "PT15M",
              "cookTime": "PT10M",
              "recipeYield": "4 servings",
              "recipeIngredient": [
                "1 cup all-purpose flour",
                "1 cup milk",
                "1 egg"
              ],
              "recipeInstructions": [
                {
                  "@type": "HowToStep",
                  "text": "Mix dry ingredients."
                },
                {
                  "@type": "HowToStep",
                  "text": "Cook on griddle until golden."
                }
              ]
            }
            </script>
          </head>
          <body></body>
        </html>
      ''';

      final recipe = WebClipper.parseHtml(
        html,
        sourceUrl: 'https://example.com/pancakes',
      );
      expect(recipe, isNotNull);
      expect(recipe!.name, 'Classic Pancakes');
      expect(recipe.description, 'Fluffy homemade pancakes.');
      expect(recipe.prepMinutes, 15);
      expect(recipe.cookMinutes, 10);
      expect(recipe.servings, 4);
      expect(recipe.ingredients.length, 3);
      expect(recipe.ingredients[0], '1 cup all-purpose flour');
      expect(recipe.directions.length, 2);
      expect(recipe.directions[1], 'Cook on griddle until golden.');
      expect(recipe.sourceUrl, 'https://example.com/pancakes');
    });
  });
}
