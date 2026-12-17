import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:castiron/data/app_database.dart';
import 'package:castiron/data/sync_service.dart';
import 'package:castiron/data/tables.dart';

void main() {
  late AppDatabase db;
  late SyncService syncService;
  const householdId = 'test-household-sync';

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());

    // Insert dummy household
    await db.householdDao.insertHousehold(
      HouseholdsCompanion.insert(
        id: householdId,
        name: 'Sync Test Family',
        createdAt: DateTime.now().millisecondsSinceEpoch,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'SyncService drains outbox and applies incoming recipe deltas',
    () async {
      // 1. Insert a pending mutation into sync outbox
      await db.syncOutboxDao.insertMutation(
        SyncOutboxCompanion.insert(
          entityType: SyncEntityType.recipe,
          entityId: 'recipe-1',
          payloadJson: json.encode({'title': 'Outbox Recipe'}),
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );

      final pendingBefore = await db.syncOutboxDao.pendingMutations();
      expect(pendingBefore.length, 1);
      final mutationId = pendingBefore.first.mutationId;

      // 2. Mock HTTP client returning successful sync response
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/api/sync');
        final reqBody = json.decode(request.body) as Map<String, dynamic>;
        expect(reqBody['householdId'], householdId);
        expect((reqBody['mutations'] as List).length, 1);

        return http.Response(
          json.encode({
            'serverTime': 1700000000000,
            'recipes': [
              {
                'id': 'recipe-2',
                'householdId': householdId,
                'title': 'Server Delta Recipe',
                'ingredientsJson': '["1 cup flour"]',
                'instructionsJson': '["Bake at 350F"]',
                'updatedAt': 1700000000000,
              },
            ],
            'acknowledgedMutations': [mutationId],
          }),
          200,
        );
      });

      syncService = SyncService(db: db, httpClient: mockClient);
      syncService.apiUrl = 'https://castironapp.vercel.app/api/sync';

      // 3. Perform sync
      await syncService.performSync(
        householdId: householdId,
        authToken: 'dev-secret-token',
      );

      // 4. Verify outbox mutation was purged
      final pendingAfter = await db.syncOutboxDao.pendingMutations();
      expect(pendingAfter, isEmpty);

      // 5. Verify incoming server delta was saved locally
      final recipes = await db.recipesDao.watchRecipes(householdId).first;
      expect(recipes.length, 1);
      expect(recipes.first.title, 'Server Delta Recipe');
      expect(syncService.lastSyncAt, 1700000000000);
    },
  );

  test('SyncService applies incoming grocery deltas', () async {
    final mockClient = MockClient((request) async {
      return http.Response(
        json.encode({
          'serverTime': 1700000000000,
          'recipes': [],
          'groceries': [
            {
              'id': 'grocery-1',
              'householdId': householdId,
              'name': 'flour',
              'quantity': 473.18,
              'unit': 'ml',
              'aisle': 'Baking',
              'isChecked': false,
              'recipeId': null,
              'sortOrder': 0,
              'updatedAt': 1700000000000,
              'deletedAt': null,
            },
          ],
          'acknowledgedMutations': [],
        }),
        200,
      );
    });

    syncService = SyncService(db: db, httpClient: mockClient);
    await syncService.performSync(
      householdId: householdId,
      authToken: 'dev-secret-token',
    );

    final groceries = await db.groceryDao.watchGroceryItems(householdId).first;
    expect(groceries, hasLength(1));
    expect(groceries.first.name, 'flour');
    expect(groceries.first.aisle, 'Baking');
  });
}
