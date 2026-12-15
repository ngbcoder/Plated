import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

/// Singleton provider for the app SQLite database.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.defaults();
  ref.onDispose(() => db.close());
  return db;
});

/// Default household ID for single-user local storage before multi-tenant sync.
final currentHouseholdIdProvider = Provider<String>((ref) {
  return 'default-household';
});

/// Provider for watching all active (non-deleted) recipes in current household.
final recipesStreamProvider = StreamProvider.autoDispose<List<Recipe>>((
  ref,
) async* {
  final db = ref.watch(databaseProvider);
  final householdId = ref.watch(currentHouseholdIdProvider);

  // Ensure default household exists
  final existing = await db.householdDao.householdById(householdId);
  if (existing == null) {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.householdDao.insertHousehold(
      HouseholdsCompanion.insert(
        id: householdId,
        name: 'My Kitchen',
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  yield* db.recipesDao.watchRecipes(householdId);
});

/// Provider for watching active cookbooks.
final cookbooksStreamProvider = StreamProvider.autoDispose<List<Cookbook>>((
  ref,
) async* {
  final db = ref.watch(databaseProvider);
  final householdId = ref.watch(currentHouseholdIdProvider);

  // Ensure default household exists
  final existing = await db.householdDao.householdById(householdId);
  if (existing == null) {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.householdDao.insertHousehold(
      HouseholdsCompanion.insert(
        id: householdId,
        name: 'My Kitchen',
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  yield* db.cookbookDao.watchCookbooks(householdId);
});
