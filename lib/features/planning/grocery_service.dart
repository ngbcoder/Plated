import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/app_database.dart';
import '../../data/database_provider.dart';
import '../../data/tables.dart';
import 'grocery_list_builder.dart';
import 'ingredient_parser.dart';

/// Grocery writes with sync-outbox enqueueing: every mutation is queued
/// so strike-through, appends, and reorders reach other shoppers.
class GroceryService {
  GroceryService(this._db);

  final AppDatabase _db;

  Future<List<GroceryItem>> addDrafts({
    required String householdId,
    required List<GroceryDraftItem> drafts,
  }) async {
    if (drafts.isEmpty) return [];
    final now = nowMs();
    final existing = await _db.groceryDao.watchGroceryItems(householdId).first;
    final nextByAisle = <String, int>{};
    for (final item in existing) {
      final current = nextByAisle[item.aisle] ?? 0;
      if (item.sortOrder >= current) {
        nextByAisle[item.aisle] = item.sortOrder + 1;
      }
    }

    final added = <GroceryItem>[];
    await _db.transaction(() async {
      for (final draft in drafts) {
        final aisleLabel = draft.aisle.label;
        final order = nextByAisle[aisleLabel] ?? 0;
        nextByAisle[aisleLabel] = order + 1;
        final id = const Uuid().v4();
        await _db.groceryDao.insertGroceryItem(
          GroceryItemsCompanion.insert(
            id: id,
            householdId: householdId,
            recipeId: Value(
              draft.recipeIds.length == 1 ? draft.recipeIds.single : null,
            ),
            name: draft.name,
            quantity: Value(draft.quantity ?? 1),
            unit: draft.unit ?? '',
            aisle: Value(aisleLabel),
            isChecked: const Value(false),
            sortOrder: Value(order),
            updatedAt: now,
          ),
        );
        final stored = await _db.groceryDao.itemById(id);
        if (stored != null) {
          added.add(stored);
          await _enqueue(stored, now);
        }
      }
    });
    return added;
  }

  /// Parses one free-text line ("2 cups flour") and adds it.
  Future<GroceryItem?> addLine({
    required String householdId,
    required String line,
  }) async {
    final parsed = IngredientParser.parse(line);
    if (parsed.name.isEmpty) return null;
    final added = await addDrafts(
      householdId: householdId,
      drafts: [
        GroceryDraftItem(
          name: parsed.name,
          aisle: parsed.aisle,
          recipeIds: const {},
          quantity: parsed.quantity,
          unit: parsed.unit,
          dimension: parsed.dimension,
        ),
      ],
    );
    return added.isEmpty ? null : added.first;
  }

  Future<void> setChecked(GroceryItem item, bool checked) async {
    final now = nowMs();
    await _db.groceryDao.setChecked(item.id, checked);
    final stored = await _db.groceryDao.itemById(item.id);
    if (stored != null) await _enqueue(stored, now);
  }

  Future<void> deleteItem(GroceryItem item) async {
    final now = nowMs();
    await _db.groceryDao.softDelete(item.id);
    final stored = await _db.groceryDao.itemById(item.id);
    if (stored != null) await _enqueue(stored, now);
  }

  /// Persists a new ordering for one aisle (sortOrder 0..n-1), enqueuing
  /// a mutation for each item whose position changed.
  Future<void> reorderAisle(List<GroceryItem> ordered) async {
    final now = nowMs();
    await _db.transaction(() async {
      for (var i = 0; i < ordered.length; i++) {
        if (ordered[i].sortOrder == i) continue;
        await _db.groceryDao.setSortOrder(ordered[i].id, i);
        final stored = await _db.groceryDao.itemById(ordered[i].id);
        if (stored != null) await _enqueue(stored, now);
      }
    });
  }

  Future<void> _enqueue(GroceryItem item, int now) {
    return _db.syncOutboxDao.insertMutation(
      SyncOutboxCompanion.insert(
        entityType: SyncEntityType.grocery,
        entityId: item.id,
        payloadJson: json.encode({
          'name': item.name,
          'quantity': item.quantity,
          'unit': item.unit,
          'aisle': item.aisle,
          'isChecked': item.isChecked,
          'recipeId': item.recipeId,
          'sortOrder': item.sortOrder,
          'deletedAt': item.deletedAt,
        }),
        createdAt: now,
      ),
    );
  }
}

final groceryServiceProvider = Provider<GroceryService>((ref) {
  return GroceryService(ref.watch(databaseProvider));
});
