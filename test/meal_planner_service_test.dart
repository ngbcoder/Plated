import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/data/app_database.dart';
import 'package:castiron/data/tables.dart';
import 'package:castiron/features/planning/meal_planner_service.dart';
import 'package:castiron/features/planning/pantry_service.dart';

void main() {
  late AppDatabase db;
  late MealPlannerService service;
  const householdId = 'hh-1';
  final saturday = DateTime(2026, 12, 19);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    service = MealPlannerService(db);
    await db.householdDao.insertHousehold(
      HouseholdsCompanion.insert(
        id: householdId,
        name: 'Test Household',
        createdAt: 1,
        updatedAt: 1,
      ),
    );
    await db.recipesDao.insertRecipe(
      RecipesCompanion.insert(
        id: 'recipe-1',
        householdId: householdId,
        title: 'Flatbread',
        servings: const Value(4),
        ingredientsJson: json.encode(['500 g flour', '1 tsp salt']),
        instructionsJson: json.encode(['Mix and bake.']),
        updatedAt: 100,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('assign creates a plan and enqueues a mealPlan mutation', () async {
    final plan = await service.assign(
      householdId: householdId,
      date: saturday,
      slot: SlotType.dinner,
      recipeId: 'recipe-1',
    );

    expect(plan.date, '2026-12-19');
    expect(plan.slotType, SlotType.dinner);

    final pending = await db.syncOutboxDao.pendingMutations();
    expect(pending, hasLength(1));
    expect(pending.single.entityType, SyncEntityType.mealPlan);
  });

  test(
    'compile subtracts matching pantry stock by canonical quantity',
    () async {
      await service.assign(
        householdId: householdId,
        date: saturday,
        slot: SlotType.dinner,
        recipeId: 'recipe-1',
      );
      await PantryService(db).addItem(
        householdId: householdId,
        name: 'Flour',
        quantity: 200,
        unit: 'g',
        zone: StorageZone.cupboard,
      );

      final drafts = await service.compileGroceryDrafts(
        householdId: householdId,
        from: saturday,
        to: saturday,
      );

      final flour = drafts.firstWhere((d) => d.name == 'flour');
      // 500 g needed - 200 g in pantry = 300 g remaining.
      expect(flour.quantity, closeTo(300, 0.01));
      // Salt is not in the pantry, so it stays on the list.
      expect(drafts.any((d) => d.name == 'salt'), isTrue);
    },
  );

  test('remove soft-deletes and enqueues a tombstone', () async {
    final plan = await service.assign(
      householdId: householdId,
      date: saturday,
      slot: SlotType.lunch,
      customTitle: 'Leftovers',
    );
    await service.remove(plan.id);

    final stored = await db.mealPlanDao.itemById(plan.id);
    expect(stored!.deletedAt, isNotNull);

    final pending = await db.syncOutboxDao.pendingMutations();
    expect(pending, hasLength(2));
    final tombstone = json.decode(pending.last.payloadJson);
    expect(tombstone['deletedAt'], isNotNull);
  });
}
