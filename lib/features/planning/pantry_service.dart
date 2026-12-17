import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../data/app_database.dart';
import '../../data/database_provider.dart';
import '../../data/tables.dart';

/// Freshness buckets for pantry expiration rings:
/// fresh = more than 3 days out, soon = within 3 days, expired = past.
enum Freshness { fresh, soon, expired, none }

int? daysUntilExpiry(String? expirationDate, {DateTime? now}) {
  if (expirationDate == null || expirationDate.isEmpty) return null;
  final parsed = DateTime.tryParse(expirationDate);
  if (parsed == null) return null;
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  final expiryDay = DateTime(parsed.year, parsed.month, parsed.day);
  return expiryDay.difference(today).inDays;
}

Freshness freshnessFor(String? expirationDate, {DateTime? now}) {
  final days = daysUntilExpiry(expirationDate, now: now);
  if (days == null) return Freshness.none;
  if (days < 0) return Freshness.expired;
  if (days <= 3) return Freshness.soon;
  return Freshness.fresh;
}

/// An Open Food Facts product resolved from a barcode.
class OffProduct {
  const OffProduct({required this.name, this.brand, this.quantityText});

  final String name;
  final String? brand;
  final String? quantityText;
}

/// Returns [value] trimmed when it is a non-empty string, else null.
///
/// The OFF API is not perfectly typed — never cast its fields directly:
/// a cast failure used to abort the whole lookup (the catch-all in
/// [PantryService.lookupBarcode] turned it into "no match").
String? _stringField(dynamic value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Package size for display. The API sends `quantity` as a human-readable
/// string ("400 g", "20 fl oz") and `product_quantity` as a number
/// (400, 591.47) — prefer the string, fall back to the number coerced.
String? _quantityText(dynamic quantity, dynamic productQuantity) {
  final humanReadable = _stringField(quantity);
  if (humanReadable != null) return humanReadable;
  if (productQuantity is num) return productQuantity.toString();
  return _stringField(productQuantity);
}

/// Pantry writes with sync-outbox enqueueing, plus Open Food Facts
/// barcode lookup.
class PantryService {
  PantryService(this._db, {http.Client? httpClient})
    : _client = httpClient ?? http.Client();

  final AppDatabase _db;
  final http.Client _client;

  Future<PantryItem> addItem({
    required String householdId,
    required String name,
    double quantity = 1,
    String unit = '',
    required StorageZone zone,
    String? expirationDate,
    String? barcode,
  }) async {
    final now = nowMs();
    final id = const Uuid().v4();
    late PantryItem stored;
    await _db.transaction(() async {
      await _db.pantryDao.insertPantryItem(
        PantryItemsCompanion.insert(
          id: id,
          householdId: householdId,
          name: name,
          quantity: Value(quantity),
          unit: unit,
          storageZone: zone,
          expirationDate: Value(expirationDate),
          barcode: Value(barcode),
          updatedAt: now,
        ),
      );
      stored = (await _db.pantryDao.itemById(id))!;
      await _enqueue(stored, now);
    });
    return stored;
  }

  Future<void> deleteItem(PantryItem item) async {
    final now = nowMs();
    await _db.pantryDao.softDelete(item.id);
    final stored = await _db.pantryDao.itemById(item.id);
    if (stored != null) await _enqueue(stored, now);
  }

  Future<void> adjustQuantity(PantryItem item, double delta) async {
    final now = nowMs();
    final adjusted = math.max(0.0, item.quantity + delta);
    await _db.pantryDao.setQuantity(item.id, adjusted);
    final stored = await _db.pantryDao.itemById(item.id);
    if (stored != null) await _enqueue(stored, now);
  }

  /// Looks up [barcode] on Open Food Facts (API v2 product read, no auth
  /// needed). OFF asks for an identifying User-Agent and limits product
  /// reads to 15 req/min/IP — this is only called from a manual scan or
  /// lookup tap, never in a loop. Returns null when unknown/failed.
  Future<OffProduct?> lookupBarcode(String barcode) async {
    try {
      final uri =
          Uri.parse(
            'https://world.openfoodfacts.org/api/v2/product/$barcode.json',
          ).replace(
            queryParameters: {
              'fields': 'product_name,product_name_en,brands,product_quantity,quantity',
            },
          );
      final response = await _client.get(
        uri,
        headers: {
          'User-Agent': 'Castiron/1.0 (https://github.com/ngbcoder/Castiron)',
        },
      );
      if (response.statusCode != 200) return null;
      final decoded = json.decode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['status'] != 1) {
        return null;
      }
      final product = decoded['product'];
      if (product is! Map<String, dynamic>) return null;
      final name =
          _stringField(product['product_name_en']) ??
          _stringField(product['product_name']);
      if (name == null) return null;
      return OffProduct(
        name: name,
        brand: _stringField(product['brands']),
        quantityText: _quantityText(
          product['quantity'],
          product['product_quantity'],
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _enqueue(PantryItem item, int now) {
    return _db.syncOutboxDao.insertMutation(
      SyncOutboxCompanion.insert(
        entityType: SyncEntityType.pantry,
        entityId: item.id,
        payloadJson: json.encode({
          'name': item.name,
          'quantity': item.quantity,
          'unit': item.unit,
          'storageZone': item.storageZone.name,
          'expirationDate': item.expirationDate,
          'barcode': item.barcode,
          'deletedAt': item.deletedAt,
        }),
        createdAt: now,
      ),
    );
  }
}

final pantryServiceProvider = Provider<PantryService>((ref) {
  return PantryService(ref.watch(databaseProvider));
});
