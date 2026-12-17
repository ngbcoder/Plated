import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/data/app_database.dart';
import 'package:castiron/features/recipe_box/recipe_edit_service.dart';

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late RecipeEditService service;
  late Recipe original;

  const values = RecipeEditValues(
    title: 'Renamed Pancakes',
    cookbookId: null,
    servings: 6,
    prepTimeMinutes: 5,
    cookTimeMinutes: 15,
    rating: 4,
    isFavorite: true,
    sourceUrl: 'https://example.com/pancakes',
    ingredients: ['flour', 'eggs'],
    instructions: ['Mix.', 'Fry.'],
    notes: 'Fluffy!',
  );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('castiron_edit_test');
    service = RecipeEditService(
      db,
      photosDirectoryProvider: () async => tempDir,
    );
    await db.householdDao.insertHousehold(
      HouseholdsCompanion.insert(
        id: 'hh-1',
        name: 'Test Household',
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    await db.recipesDao.insertRecipe(
      RecipesCompanion.insert(
        id: 'recipe-1',
        householdId: 'hh-1',
        title: 'Pancakes',
        ingredientsJson: json.encode(['flour']),
        instructionsJson: json.encode(['Mix.']),
        updatedAt: 100,
      ),
    );
    original = (await db.recipesDao.recipeById('recipe-1'))!;
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('saveRecipe persists edits and enqueues a sync mutation', () async {
    final saved = await service.saveRecipe(
      original,
      values,
      removePhoto: false,
    );

    expect(saved.title, 'Renamed Pancakes');
    expect(saved.servings, 6);
    expect(saved.rating, 4);
    expect(saved.isFavorite, isTrue);
    expect(saved.ingredientsJson, contains('eggs'));
    expect(saved.updatedAt, greaterThan(100));

    final pending = await db.syncOutboxDao.pendingMutations();
    expect(pending, hasLength(1));
    expect(pending.single.entityId, 'recipe-1');
    final payload = json.decode(pending.single.payloadJson);
    expect(payload['title'], 'Renamed Pancakes');
  });

  test('saveRecipe can remove the existing photo', () async {
    final withPhoto = original.copyWith(photoPath: const Value('/tmp/old.jpg'));
    final saved = await service.saveRecipe(
      withPhoto,
      values,
      removePhoto: true,
    );
    expect(saved.photoPath, isNull);
  });

  test('deleteRecipe soft-deletes and enqueues a tombstone', () async {
    await service.deleteRecipe(original);

    final stored = await db.recipesDao.recipeById('recipe-1');
    expect(stored!.deletedAt, isNotNull);

    final pending = await db.syncOutboxDao.pendingMutations();
    expect(pending, hasLength(1));
    final payload = json.decode(pending.single.payloadJson);
    expect(payload['deletedAt'], isNotNull);
  });

  test('copyPhoto copies into the recipe photos directory', () async {
    final source = File('${tempDir.path}/picked.jpg');
    await source.writeAsBytes([1, 2, 3]);

    final copied = await service.copyPhoto(source.path, 'recipe-1');

    expect(await File(copied).exists(), isTrue);
    expect(copied, contains('recipe_photos'));
    expect(await File(copied).readAsBytes(), [1, 2, 3]);
  });
}
