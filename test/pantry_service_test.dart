import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:castiron/data/app_database.dart';
import 'package:castiron/data/tables.dart';
import 'package:castiron/features/planning/pantry_service.dart';

void main() {
  group('freshnessFor', () {
    final now = DateTime(2026, 12, 15, 18, 30);

    test('buckets by days until expiry', () {
      expect(freshnessFor('2026-12-25', now: now), Freshness.fresh);
      expect(freshnessFor('2026-12-17', now: now), Freshness.soon);
      expect(freshnessFor('2026-12-15', now: now), Freshness.soon);
      expect(freshnessFor('2026-12-14', now: now), Freshness.expired);
      expect(freshnessFor(null, now: now), Freshness.none);
      expect(daysUntilExpiry('2026-12-20', now: now), 5);
    });
  });

  group('PantryService', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.householdDao.insertHousehold(
        HouseholdsCompanion.insert(
          id: 'hh-1',
          name: 'Test Household',
          createdAt: 1,
          updatedAt: 1,
        ),
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('add, adjust and delete enqueue pantry mutations', () async {
      final service = PantryService(db);
      final item = await service.addItem(
        householdId: 'hh-1',
        name: 'Flour',
        quantity: 500,
        unit: 'g',
        zone: StorageZone.cupboard,
        expirationDate: '2027-01-01',
        barcode: '3017620422003',
      );
      expect(item.storageZone, StorageZone.cupboard);

      await service.adjustQuantity(item, -100);
      final adjusted = await db.pantryDao.itemById(item.id);
      expect(adjusted!.quantity, 400);

      await service.deleteItem(item);
      final deleted = await db.pantryDao.itemById(item.id);
      expect(deleted!.deletedAt, isNotNull);

      final pending = await db.syncOutboxDao.pendingMutations();
      expect(pending, hasLength(3));
      expect(pending.every((m) => m.entityType.name == 'pantry'), isTrue);
    });

    test('lookupBarcode parses Open Food Facts responses', () async {
      final client = MockClient((request) async {
        expect(request.url.path, contains('/api/v2/product/3017620422003'));
        return http.Response(
          json.encode({
            'status': 1,
            'product': {
              'product_name': 'Nutella',
              'product_name_en': 'Nutella',
              'brands': 'Ferrero',
              // Real API shape: product_quantity is numeric (400),
              // quantity is the human-readable string ("400 g").
              'product_quantity': 400,
              'quantity': '400 g',
            },
          }),
          200,
        );
      });
      final service = PantryService(db, httpClient: client);

      final product = await service.lookupBarcode('3017620422003');
      expect(product, isNotNull);
      expect(product!.name, 'Nutella');
      expect(product.brand, 'Ferrero');
      expect(product.quantityText, '400 g');
    });

    test('lookupBarcode falls back to numeric product_quantity', () async {
      final client = MockClient((request) async {
        return http.Response(
          json.encode({
            'status': 1,
            'product': {
              'product_name': 'Coca-Cola',
              'brands': 'Coca-Cola',
              'product_quantity': 591.47,
            },
          }),
          200,
        );
      });
      final service = PantryService(db, httpClient: client);

      final product = await service.lookupBarcode('049000000443');
      expect(product, isNotNull);
      expect(product!.name, 'Coca-Cola');
      expect(product.quantityText, '591.47');
    });

    test('lookupBarcode returns null for unknown products', () async {
      final client = MockClient((request) async {
        return http.Response(json.encode({'status': 0}), 200);
      });
      final service = PantryService(db, httpClient: client);
      expect(await service.lookupBarcode('0000000000000'), isNull);
    });
  });
}
