import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/importer/recipe_schema.dart';

Map<String, dynamic> validPayload() => {
  'name': 'Tomato Pasta',
  'description': 'A weeknight staple.',
  'prepTimeMinutes': 10,
  'cookTimeMinutes': 20,
  'servings': 4,
  'ingredients': [
    {
      'raw': '200 g spaghetti',
      'quantity': 200,
      'unit': 'g',
      'name': 'spaghetti',
      'notes': null,
    },
    {
      'raw': '2 cloves garlic',
      'quantity': 2,
      'unit': 'clove',
      'name': 'garlic',
    },
  ],
  'instructions': [
    {
      'stepNumber': 1,
      'text': 'Boil salted water and cook the pasta.',
      'detectedTimerSeconds': 600,
    },
    {'stepNumber': 2, 'text': 'Sizzle garlic in olive oil.'},
  ],
};

void main() {
  group('RecipeSchema.validate', () {
    test('accepts a well-formed payload', () {
      expect(RecipeSchema.validate(validPayload()).errors, isEmpty);
    });

    test('rejects unknown top-level and nested fields', () {
      final payload = validPayload()..['surprise'] = true;
      (payload['ingredients'] as List).first['bogus'] = 1;
      final errors = RecipeSchema.validate(payload).errors;
      expect(errors, contains(contains('unknown field: surprise')));
      expect(
        errors,
        contains(contains('ingredients[0]: unknown field: bogus')),
      );
    });

    test('requires a non-empty name', () {
      final payload = validPayload()..['name'] = '  ';
      expect(
        RecipeSchema.validate(payload).errors,
        contains(contains('name is required')),
      );
    });

    test('bounds servings and minutes', () {
      final payload = validPayload()
        ..['servings'] = 0
        ..['cookTimeMinutes'] = -5;
      final errors = RecipeSchema.validate(payload).errors;
      expect(errors, contains(contains('servings must be between 1 and 100')));
      expect(errors, contains(contains('cookTimeMinutes must be between 0')));
    });

    test('requires ingredient raw and name', () {
      final payload = validPayload();
      payload['ingredients'] = [
        {'raw': '', 'name': 'flour'},
        {'raw': '1 egg', 'quantity': -1},
      ];
      final errors = RecipeSchema.validate(payload).errors;
      expect(errors, contains(contains('ingredients[0].raw is required')));
      expect(errors, contains(contains('ingredients[1].name is required')));
      expect(errors, contains(contains('ingredients[1].quantity')));
    });

    test('requires positive integer step numbers and step text', () {
      final payload = validPayload();
      payload['instructions'] = [
        {'stepNumber': 0, 'text': ''},
        {'stepNumber': 1.5, 'text': 'Do a thing.'},
      ];
      final errors = RecipeSchema.validate(payload).errors;
      expect(
        errors,
        contains(contains('instructions[0].stepNumber must be a positive')),
      );
      expect(errors, contains(contains('instructions[0].text is required')));
      expect(
        errors,
        contains(contains('instructions[1].stepNumber must be a positive')),
      );
    });

    test('rejects empty ingredient and instruction lists', () {
      final payload = validPayload()
        ..['ingredients'] = []
        ..['instructions'] = [];
      final errors = RecipeSchema.validate(payload).errors;
      expect(errors, contains(contains('ingredients must contain')));
      expect(errors, contains(contains('instructions must contain')));
    });
  });

  group('RecipeDraft.fromJson', () {
    test('parses and normalizes a valid payload', () {
      final payload = validPayload()..['name'] = '  Tomato Pasta  ';
      final draft = RecipeDraft.fromJson(payload);
      expect(draft.name, 'Tomato Pasta');
      expect(draft.servings, 4);
      expect(draft.prepTimeMinutes, 10);
      expect(draft.ingredients, hasLength(2));
      expect(draft.ingredients.first.raw, '200 g spaghetti');
      expect(draft.ingredients.first.quantity, 200);
      expect(draft.instructions[1].detectedTimerSeconds, 0);
    });

    test('throws with all errors on an invalid payload', () {
      final payload = validPayload()..['servings'] = 'four';
      expect(
        () => RecipeDraft.fromJson(payload),
        throwsA(
          isA<RecipeSchemaException>().having(
            (e) => e.errors.length,
            'error count',
            greaterThanOrEqualTo(1),
          ),
        ),
      );
    });

    test('toPaprikaRecipe orders steps and keeps raw ingredients', () {
      final payload = validPayload();
      payload['instructions'] = [
        {'stepNumber': 2, 'text': 'Second.'},
        {'stepNumber': 1, 'text': 'First.'},
      ];
      final recipe = RecipeDraft.fromJson(payload)
          .toPaprikaRecipe(uid: 'abc', sourceUrl: 'https://example.com/r');
      expect(recipe.uid, 'abc');
      expect(recipe.directions, ['First.', 'Second.']);
      expect(recipe.ingredients.first, '200 g spaghetti');
      expect(recipe.sourceUrl, 'https://example.com/r');
    });
  });
}
