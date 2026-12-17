import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Households,
    Cookbooks,
    Recipes,
    MealPlans,
    PantryItems,
    GroceryItems,
    SyncOutbox,
  ],
  daos: [
    HouseholdDao,
    CookbookDao,
    RecipesDao,
    MealPlanDao,
    PantryDao,
    GroceryDao,
    SyncOutboxDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Injectable executor for tests (e.g. an in-memory database).
  AppDatabase(super.executor);

  /// Platform database stored in the application documents directory.
  AppDatabase.defaults() : super(driftDatabase(name: 'castiron'));

  @override
  int get schemaVersion => 2;

  /// Migration strategy.
  ///
  /// v2 (M4): added `grocery_items.sort_order` for user-controlled
  /// grocery ordering. Future schema changes add data-preserving steps
  /// here (e.g. `if (from < 3) ...`) — never drop/recreate tables in an
  /// upgrade, local data is sacred.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(groceryItems, groceryItems.sortOrder);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
