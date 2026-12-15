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
  AppDatabase.defaults() : super(driftDatabase(name: 'plated'));

  @override
  int get schemaVersion => 1;

  /// Migration strategy (v1 baseline).
  ///
  /// [onUpgrade] is intentionally a no-op while the schema is at version
  /// 1. Before bumping [schemaVersion] past 1, add data-preserving steps
  /// here (e.g. `if (from < 2) await m.addColumn(recipes, recipes.rating);`)
  /// — never drop/recreate tables in an upgrade, local data is sacred.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      // No schema changes since v1 yet; add steps above when one lands.
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
