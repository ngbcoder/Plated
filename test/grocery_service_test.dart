import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/data/app_database.dart';
import 'package:castiron/features/planning/grocery_list_builder.dart';
import 'package:castiron/features/planning/grocery_service.dart';
import 'package:castiron/features/planning/ingredient_parser.dart';

void main() {
  late AppDatabase db;
  late GroceryService service;
  const householdId = 'hh-1';

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    service = GroceryService(db);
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
        id: 'r1',
        householdId: householdId,
        title: 'Test Recipe',
        ingredientsJson: '[]',
        instructionsJson: '[]',
        updatedAt: 1,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'addDrafts assigns per-aisle sort order and enqueues mutations',
    () async {
      final added = await service.addDrafts(
        householdId: householdId,
        drafts: [
          GroceryDraftItem(
            name: 'flour',
            aisle: GroceryAisle.baking,
            recipeIds: const {'r1'},
            quantity: 473.18,
            unit: 'ml',
            dimension: QuantityDimension.volume,
          ),
          GroceryDraftItem(
            name: 'sugar',
            aisle: GroceryAisle.baking,
            recipeIds: const {'r1'},
            quantity: 200,
            unit: 'g',
            dimension: QuantityDimension.mass,
          ),
          GroceryDraftItem(
            name: 'eggs',
            aisle: GroceryAisle.dairy,
            recipeIds: const {},
            quantity: 6,
            unit: 'piece',
            dimension: QuantityDimension.count,
          ),
        ],
      );

      expect(added, hasLength(3));
      expect(added.map((i) => i.sortOrder), containsAll([0, 0, 1]));

      final pending = await db.syncOutboxDao.pendingMutations();
      expect(pending, hasLength(3));
      expect(pending.every((m) => m.entityType.name == 'grocery'), isTrue);
    },
  );

  test('addLine parses quantities and aisle from free text', () async {
    final item = await service.addLine(
      householdId: householdId,
      line: '2 cups all-purpose flour',
    );

    expect(item, isNotNull);
    expect(item!.name, 'all-purpose flour');
    expect(item.aisle, 'Baking');
    expect(item.unit, 'ml');
  });

  test('setChecked and reorder persist and enqueue', () async {
    final added = await service.addDrafts(
      householdId: householdId,
      drafts: [
        GroceryDraftItem(
          name: 'flour',
          aisle: GroceryAisle.baking,
          recipeIds: const {},
          quantity: 1,
          unit: 'g',
          dimension: QuantityDimension.mass,
        ),
        GroceryDraftItem(
          name: 'sugar',
          aisle: GroceryAisle.baking,
          recipeIds: const {},
          quantity: 1,
          unit: 'g',
          dimension: QuantityDimension.mass,
        ),
      ],
    );

    await service.setChecked(added.first, true);
    var stored = await db.groceryDao.itemById(added.first.id);
    expect(stored!.isChecked, isTrue);

    await service.reorderAisle([added[1], added[0]]);
    final ordered = await db.groceryDao.watchGroceryItems(householdId).first;
    expect(ordered.map((i) => i.name), ['sugar', 'flour']);

    final pending = await db.syncOutboxDao.pendingMutations();
    // 2 adds + 1 check + 2 reorder writes.
    expect(pending, hasLength(5));
    stored = await db.groceryDao.itemById(added.first.id);
    expect(stored!.sortOrder, 1);
  });
}
