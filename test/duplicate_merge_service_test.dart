import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/data/app_database.dart';
import 'package:castiron/features/recipe_box/duplicate_merge_service.dart';

void main() {
  late AppDatabase db;
  late DuplicateMergeService service;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    service = DuplicateMergeService(db);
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
        id: 'keeper',
        householdId: 'hh-1',
        title: 'Chocolate Chip Cookies',
        ingredientsJson: json.encode(['flour']),
        instructionsJson: json.encode(<String>[]),
        notes: const Value('Keeper notes'),
        rating: const Value(3),
        updatedAt: 100,
      ),
    );
    await db.recipesDao.insertRecipe(
      RecipesCompanion.insert(
        id: 'duplicate',
        householdId: 'hh-1',
        title: 'Chocolate Chip Cookie',
        ingredientsJson: json.encode(['flour', 'sugar']),
        instructionsJson: json.encode(['Mix and bake.']),
        notes: const Value('Duplicate notes'),
        sourceUrl: const Value('https://example.com/cookies'),
        rating: const Value(5),
        isFavorite: const Value(true),
        updatedAt: 200,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('merge combines fields and soft-deletes the duplicate', () async {
    final merged = await service.mergeRecipes(
      keeperId: 'keeper',
      duplicateId: 'duplicate',
    );

    expect(merged.id, 'keeper');
    expect(merged.rating, 5);
    expect(merged.isFavorite, isTrue);
    expect(merged.sourceUrl, 'https://example.com/cookies');
    expect(merged.notes, contains('Keeper notes'));
    expect(merged.notes, contains('Duplicate notes'));
    // Keeper's non-empty ingredients win; empty instructions filled in.
    expect(merged.ingredientsJson, contains('flour'));
    expect(merged.ingredientsJson, isNot(contains('sugar')));
    expect(merged.instructionsJson, contains('Mix and bake.'));
    expect(merged.deletedAt == null, isTrue);

    final duplicate = await db.recipesDao.recipeById('duplicate');
    expect(duplicate != null, isTrue);
    expect(duplicate!.deletedAt != null, isTrue);

    // Both the keeper update and the delete tombstone are queued.
    final pending = await db.syncOutboxDao.pendingMutations();
    expect(pending.map((m) => m.entityId).toSet(), {'keeper', 'duplicate'});
  });

  test('merging a recipe with itself is rejected', () async {
    await expectLater(
      service.mergeRecipes(keeperId: 'keeper', duplicateId: 'keeper'),
      throwsArgumentError,
    );
  });
}
