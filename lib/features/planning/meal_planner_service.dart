import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../data/app_database.dart';
import '../../data/database_provider.dart';
import '../../data/tables.dart';
import '../recipe_box/fuzzy_duplicates.dart';
import '../recipe_box/recipe_scaler.dart';
import 'grocery_list_builder.dart';
import 'ingredient_parser.dart';

/// Meal-plan assignments plus pantry-aware grocery compilation.
class MealPlannerService {
  MealPlannerService(this._db);

  final AppDatabase _db;
  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');

  Future<MealPlan> assign({
    required String householdId,
    required DateTime date,
    required SlotType slot,
    String? recipeId,
    String? customTitle,
    int servings = 4,
  }) async {
    final now = nowMs();
    final id = const Uuid().v4();
    late MealPlan stored;
    await _db.transaction(() async {
      await _db.mealPlanDao.insertMealPlan(
        MealPlansCompanion.insert(
          id: id,
          householdId: householdId,
          recipeId: Value(recipeId),
          customTitle: Value(customTitle),
          date: _dateFormat.format(date),
          slotType: slot,
          servings: Value(servings),
          updatedAt: now,
        ),
      );
      stored = (await _db.mealPlanDao.itemById(id))!;
      await _enqueue(stored, now);
    });
    return stored;
  }

  Future<void> remove(String planId) async {
    final now = nowMs();
    await _db.mealPlanDao.softDelete(planId);
    final stored = await _db.mealPlanDao.itemById(planId);
    if (stored != null) await _enqueue(stored, now);
  }

  /// Builds the deduplicated grocery draft list for [from]..[to],
  /// serving-scaled per plan and reduced by matching pantry stock
  /// (same canonical name + dimension + unit).
  Future<List<GroceryDraftItem>> compileGroceryDrafts({
    required String householdId,
    required DateTime from,
    required DateTime to,
  }) async {
    final plans = await _db.mealPlanDao
        .watchMealPlans(householdId, from, to)
        .first;

    final entries = <({String recipeId, Iterable<String> ingredientLines})>[];
    for (final plan in plans) {
      final recipeId = plan.recipeId;
      if (recipeId == null) continue;
      final recipe = await _db.recipesDao.recipeById(recipeId);
      if (recipe == null) continue;
      final baseServings = recipe.servings > 0 ? recipe.servings : 4;
      final ratio = plan.servings / baseServings;
      final lines = RecipeDuplicateCandidate.parseIngredientLines(
        recipe.ingredientsJson,
      ).map((line) => RecipeScaler.parse(line).formatScaled(ratio));
      entries.add((recipeId: recipeId, ingredientLines: lines));
    }

    final drafts = GroceryListBuilder.build(entries);
    if (drafts.isEmpty) return drafts;

    final pantryItems = await _db.pantryDao.watchPantryItems(householdId).first;
    final pantryByKey = <String, double>{};
    for (final item in pantryItems) {
      final parsed = IngredientParser.parse(
        '${item.quantity} ${item.unit} ${item.name}',
      );
      if (!parsed.hasQuantity) continue;
      final key = _key(parsed.name, parsed.dimension, parsed.unit);
      pantryByKey[key] = (pantryByKey[key] ?? 0) + parsed.quantity!;
    }

    final remaining = <GroceryDraftItem>[];
    for (final draft in drafts) {
      final qty = draft.quantity;
      if (qty == null) {
        remaining.add(draft);
        continue;
      }
      final have =
          pantryByKey[_key(draft.name, draft.dimension, draft.unit)] ?? 0;
      final left = qty - have;
      if (left <= 0) continue;
      remaining.add(
        GroceryDraftItem(
          name: draft.name,
          aisle: draft.aisle,
          recipeIds: draft.recipeIds,
          quantity: left,
          unit: draft.unit,
          dimension: draft.dimension,
        ),
      );
    }
    return remaining;
  }

  String _key(String name, QuantityDimension? dimension, String? unit) =>
      '${name.toLowerCase()}|${dimension?.name}|$unit';

  Future<void> _enqueue(MealPlan plan, int now) {
    return _db.syncOutboxDao.insertMutation(
      SyncOutboxCompanion.insert(
        entityType: SyncEntityType.mealPlan,
        entityId: plan.id,
        payloadJson: json.encode({
          'recipeId': plan.recipeId,
          'customTitle': plan.customTitle,
          'date': plan.date,
          'slotType': plan.slotType.name,
          'servings': plan.servings,
          'deletedAt': plan.deletedAt,
        }),
        createdAt: now,
      ),
    );
  }
}

final mealPlannerServiceProvider = Provider<MealPlannerService>((ref) {
  return MealPlannerService(ref.watch(databaseProvider));
});
