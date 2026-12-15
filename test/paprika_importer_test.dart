import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plated/data/app_database.dart';
import 'package:plated/features/importer/paprika_importer.dart';

void main() {
  late AppDatabase db;
  late PaprikaImporter importer;
  const householdId = 'test-household-123';

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    importer = PaprikaImporter();

    // Insert dummy household required by foreign key
    await db.householdDao.insertHousehold(
      HouseholdsCompanion.insert(
        id: householdId,
        name: 'Test Family',
        createdAt: DateTime.now().millisecondsSinceEpoch,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('PaprikaImporter parsing helpers', () {
    test('parseHumanDuration extracts correct minutes', () {
      expect(importer.parseHumanDuration('20 mins'), 20);
      expect(importer.parseHumanDuration('1 hour 30 mins'), 90);
      expect(importer.parseHumanDuration('2 hrs 15 min'), 135);
      expect(importer.parseHumanDuration('45'), 45);
      expect(importer.parseHumanDuration(''), 0);
    });

    test('parseServings extracts integer numbers', () {
      expect(importer.parseServings('Yield: 16 scones', null, null), 16);
      expect(importer.parseServings('4-6', null, null), 4);
      expect(importer.parseServings(12, null, null), 12);
      expect(importer.parseServings(null, 8, null), 8);
      expect(importer.parseServings(null, null, null), 4);
    });
  });

  group('PaprikaImporter fixture parsing', () {
    test('parses test fixture recipe.paprikarecipes correctly', () {
      final file = File('test/fixtures/paprika/recipe.paprikarecipes');
      final bytes = file.readAsBytesSync();

      final recipes = importer.parseFileBytes(bytes, 'recipe.paprikarecipes');
      expect(recipes.length, 1);

      final r = recipes.first;
      expect(r.name, 'Chocolate Chip Scones');
      expect(r.prepMinutes, 20);
      expect(r.cookMinutes, 15);
      expect(r.servings, 16);
      expect(r.rating, 5);
      expect(r.categories, contains('Breakfast'));
      expect(
        r.sourceUrl,
        'https://www.browneyedbaker.com/chocolatey-morning-goodness/',
      );
      expect(r.ingredients.length, greaterThan(5));
      expect(r.directions.length, greaterThan(3));
      expect(r.nutritionalInfo, contains('339kcal'));
    });
  });

  group('PaprikaImporter database integration', () {
    test('imports fixture recipes into database cleanly', () async {
      final file = File('test/fixtures/paprika/recipe.paprikarecipes');
      final bytes = file.readAsBytesSync();
      final parsed = importer.parseFileBytes(bytes, 'recipe.paprikarecipes');

      final result = await importer.importToDatabase(
        db: db,
        householdId: householdId,
        paprikaRecipes: parsed,
      );

      expect(result.total, 1);
      expect(result.imported, 1);
      expect(result.skipped, 0);
      expect(result.errors, isEmpty);

      final recipes = await db.recipesDao.watchRecipes(householdId).first;
      expect(recipes.length, 1);

      final recipe = recipes.first;
      expect(recipe.title, 'Chocolate Chip Scones');
      expect(recipe.servings, 16);
      expect(recipe.prepTimeMinutes, 20);
      expect(recipe.cookTimeMinutes, 15);
      expect(recipe.rating, 5);

      final ingredients = (json.decode(recipe.ingredientsJson) as List)
          .cast<String>();
      expect(ingredients, contains('3¼ cups (406.25 g) all-purpose flour'));

      final cookbooks = await db.cookbookDao.watchCookbooks(householdId).first;
      expect(cookbooks.length, 1);
      expect(cookbooks.first.name, 'Breakfast');
      expect(recipe.cookbookId, cookbooks.first.id);
    });

    test('idempotent re-import does not duplicate recipes', () async {
      final file = File('test/fixtures/paprika/recipe.paprikarecipes');
      final bytes = file.readAsBytesSync();
      final parsed = importer.parseFileBytes(bytes, 'recipe.paprikarecipes');

      // First import
      await importer.importToDatabase(
        db: db,
        householdId: householdId,
        paprikaRecipes: parsed,
      );

      // Second import
      final reimportResult = await importer.importToDatabase(
        db: db,
        householdId: householdId,
        paprikaRecipes: parsed,
      );

      expect(reimportResult.imported, 1);

      final recipes = await db.recipesDao.watchRecipes(householdId).first;
      expect(
        recipes.length,
        1,
        reason: 'Duplicate recipe should not be inserted on re-import',
      );
    });
  });
}
