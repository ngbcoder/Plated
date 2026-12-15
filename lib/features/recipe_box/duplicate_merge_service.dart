import 'dart:convert';

import 'package:drift/drift.dart';

import '../../data/app_database.dart';
import '../../data/tables.dart';

/// Merges two probable-duplicate recipes, keeping [keeperId] as the
/// canonical copy. Field-level merge is conservative: the keeper's own
/// content wins, gaps are filled from the duplicate, favorite/rating
/// combine by OR/max, and notes are concatenated when distinct. The
/// duplicate is soft-deleted (tombstone kept in the database and synced
/// as a deletion), so merges are non-destructive and reversible in data
/// terms — nothing is hard-deleted. Both changes enqueue outbox
/// mutations for the next sync.
class DuplicateMergeService {
  DuplicateMergeService(this._db);

  final AppDatabase _db;

  Future<Recipe> mergeRecipes({
    required String keeperId,
    required String duplicateId,
  }) async {
    if (keeperId == duplicateId) {
      throw ArgumentError('Cannot merge a recipe with itself.');
    }
    return _db.transaction(() async {
      final keeper = await _db.recipesDao.recipeById(keeperId);
      final duplicate = await _db.recipesDao.recipeById(duplicateId);
      if (keeper == null || duplicate == null) {
        throw StateError('Recipe not found for merge.');
      }
      if (keeper.householdId != duplicate.householdId) {
        throw StateError('Cannot merge recipes across households.');
      }
      if (keeper.deletedAt != null || duplicate.deletedAt != null) {
        throw StateError('Cannot merge a deleted recipe.');
      }

      final now = nowMs();
      final merged = keeper.copyWith(
        cookbookId: Value(keeper.cookbookId ?? duplicate.cookbookId),
        photoPath: Value(keeper.photoPath ?? duplicate.photoPath),
        ingredientsJson: _nonEmptyList(keeper.ingredientsJson)
            ? keeper.ingredientsJson
            : duplicate.ingredientsJson,
        instructionsJson: _nonEmptyList(keeper.instructionsJson)
            ? keeper.instructionsJson
            : duplicate.instructionsJson,
        notes: Value(_mergeNotes(keeper.notes, duplicate.notes)),
        sourceUrl: Value(keeper.sourceUrl ?? duplicate.sourceUrl),
        rating: keeper.rating > duplicate.rating
            ? keeper.rating
            : duplicate.rating,
        isFavorite: keeper.isFavorite || duplicate.isFavorite,
        updatedAt: now,
      );
      await _db.recipesDao.updateRecipe(merged.toCompanion(false));

      await _db.recipesDao.softDelete(duplicateId);
      final deleted = await _db.recipesDao.recipeById(duplicateId);

      await _enqueue(merged, now);
      if (deleted != null) await _enqueue(deleted, now);

      final stored = await _db.recipesDao.recipeById(keeperId);
      return stored ?? merged;
    });
  }

  bool _nonEmptyList(String json) {
    try {
      final decoded = jsonDecode(json);
      return decoded is List && decoded.isNotEmpty;
    } catch (_) {
      return json.trim().isNotEmpty;
    }
  }

  String? _mergeNotes(String? keeperNotes, String? duplicateNotes) {
    final a = keeperNotes?.trim() ?? '';
    final b = duplicateNotes?.trim() ?? '';
    if (a.isEmpty) return b.isEmpty ? null : b;
    if (b.isEmpty || b == a) return a;
    return '$a\n\n$b';
  }

  Map<String, dynamic> _syncPayload(Recipe recipe) => {
    'title': recipe.title,
    'cookbookId': recipe.cookbookId,
    'servings': recipe.servings,
    'prepTimeMinutes': recipe.prepTimeMinutes,
    'cookTimeMinutes': recipe.cookTimeMinutes,
    'ingredientsJson': recipe.ingredientsJson,
    'instructionsJson': recipe.instructionsJson,
    'notes': recipe.notes,
    'sourceUrl': recipe.sourceUrl,
    'rating': recipe.rating,
    'isFavorite': recipe.isFavorite,
    'deletedAt': recipe.deletedAt,
  };

  Future<void> _enqueue(Recipe recipe, int now) {
    return _db.syncOutboxDao.insertMutation(
      SyncOutboxCompanion.insert(
        entityType: SyncEntityType.recipe,
        entityId: recipe.id,
        payloadJson: json.encode(_syncPayload(recipe)),
        createdAt: now,
      ),
    );
  }
}
