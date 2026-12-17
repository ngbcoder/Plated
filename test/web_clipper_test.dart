import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/importer/web_clipper.dart';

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

    test('HowToSection headings become ## lines, not --- steps', () {
      const html = '''
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org/",
          "@type": "Recipe",
          "name": "Weeknight Meat Skillet",
          "recipeIngredient": ["1 lb beef"],
          "image": [
            {"@type": "ImageObject", "url": "/images/skillet.jpg"}
          ],
          "recipeInstructions": [
            {
              "@type": "HowToSection",
              "name": "Prep the meat",
              "itemListElement": [
                {"@type": "HowToStep", "text": "Chop the meat into cubes."},
                {"@type": "HowToStep", "text": "Season well with salt."}
              ]
            },
            {
              "@type": "HowToSection",
              "name": "Cook it:",
              "itemListElement": [
                {"@type": "HowToDirection", "text": "Sear until browned."}
              ]
            }
          ]
        }
        </script>
        </head><body></body></html>
      ''';

      final recipe = WebClipper.parseHtml(
        html,
        sourceUrl: 'https://example.com/recipes/skillet',
      );

      expect(recipe, isNotNull);
      expect(recipe!.directions, [
        '## Prep the meat',
        'Chop the meat into cubes.',
        'Season well with salt.',
        '## Cook it',
        'Sear until browned.',
      ]);
      // Relative ImageObject URL resolved against the page URL.
      expect(recipe.photoData, 'https://example.com/images/skillet.jpg');
    });

    test('protocol-relative image URLs resolve against the page', () {
      expect(
        WebClipper.resolveImageUrl(
          '//cdn.example.com/a.jpg',
          'https://example.com/r',
        ),
        'https://cdn.example.com/a.jpg',
      );
      expect(
        WebClipper.resolveImageUrl(
          'https://cdn.example.com/a.jpg',
          'https://example.com/r',
        ),
        'https://cdn.example.com/a.jpg',
      );
    });

    test('HTML tags and entities in instructions are cleaned', () {
      const html = '''
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org/",
          "@type": "Recipe",
          "name": "Sauce &amp; Pasta",
          "recipeIngredient": ["&frac12; cup cream"],
          "recipeInstructions": [
            "<p>Melt butter &amp; garlic.</p><p>Stir in &frac12; cup cream at 200&deg;F.<br>Simmer gently.</p>",
            {"@type": "HowToStep", "text": "<strong>Fold</strong> pasta through — don&#8217;t break it."}
          ]
        }
        </script>
        </head><body></body></html>
      ''';

      final recipe = WebClipper.parseHtml(
        html,
        sourceUrl: 'https://example.com/sauce-pasta',
      );

      expect(recipe, isNotNull);
      expect(recipe!.name, 'Sauce & Pasta');
      expect(recipe.ingredients, ['½ cup cream']);
      expect(recipe.directions, [
        'Melt butter & garlic.',
        'Stir in ½ cup cream at 200°F.',
        'Simmer gently.',
        'Fold pasta through — don’t break it.',
      ]);
    });
  });
}
