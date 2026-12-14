// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'daos.dart';

// ignore_for_file: type=lint
mixin _$HouseholdDaoMixin on DatabaseAccessor<AppDatabase> {
  $HouseholdsTable get households => attachedDatabase.households;
  HouseholdDaoManager get managers => HouseholdDaoManager(this);
}

class HouseholdDaoManager {
  final _$HouseholdDaoMixin _db;
  HouseholdDaoManager(this._db);
  $$HouseholdsTableTableManager get households =>
      $$HouseholdsTableTableManager(_db.attachedDatabase, _db.households);
}

mixin _$CookbookDaoMixin on DatabaseAccessor<AppDatabase> {
  $HouseholdsTable get households => attachedDatabase.households;
  $CookbooksTable get cookbooks => attachedDatabase.cookbooks;
  CookbookDaoManager get managers => CookbookDaoManager(this);
}

class CookbookDaoManager {
  final _$CookbookDaoMixin _db;
  CookbookDaoManager(this._db);
  $$HouseholdsTableTableManager get households =>
      $$HouseholdsTableTableManager(_db.attachedDatabase, _db.households);
  $$CookbooksTableTableManager get cookbooks =>
      $$CookbooksTableTableManager(_db.attachedDatabase, _db.cookbooks);
}

mixin _$RecipesDaoMixin on DatabaseAccessor<AppDatabase> {
  $HouseholdsTable get households => attachedDatabase.households;
  $CookbooksTable get cookbooks => attachedDatabase.cookbooks;
  $RecipesTable get recipes => attachedDatabase.recipes;
  RecipesDaoManager get managers => RecipesDaoManager(this);
}

class RecipesDaoManager {
  final _$RecipesDaoMixin _db;
  RecipesDaoManager(this._db);
  $$HouseholdsTableTableManager get households =>
      $$HouseholdsTableTableManager(_db.attachedDatabase, _db.households);
  $$CookbooksTableTableManager get cookbooks =>
      $$CookbooksTableTableManager(_db.attachedDatabase, _db.cookbooks);
  $$RecipesTableTableManager get recipes =>
      $$RecipesTableTableManager(_db.attachedDatabase, _db.recipes);
}

mixin _$MealPlanDaoMixin on DatabaseAccessor<AppDatabase> {
  $HouseholdsTable get households => attachedDatabase.households;
  $CookbooksTable get cookbooks => attachedDatabase.cookbooks;
  $RecipesTable get recipes => attachedDatabase.recipes;
  $MealPlansTable get mealPlans => attachedDatabase.mealPlans;
  MealPlanDaoManager get managers => MealPlanDaoManager(this);
}

class MealPlanDaoManager {
  final _$MealPlanDaoMixin _db;
  MealPlanDaoManager(this._db);
  $$HouseholdsTableTableManager get households =>
      $$HouseholdsTableTableManager(_db.attachedDatabase, _db.households);
  $$CookbooksTableTableManager get cookbooks =>
      $$CookbooksTableTableManager(_db.attachedDatabase, _db.cookbooks);
  $$RecipesTableTableManager get recipes =>
      $$RecipesTableTableManager(_db.attachedDatabase, _db.recipes);
  $$MealPlansTableTableManager get mealPlans =>
      $$MealPlansTableTableManager(_db.attachedDatabase, _db.mealPlans);
}

mixin _$PantryDaoMixin on DatabaseAccessor<AppDatabase> {
  $HouseholdsTable get households => attachedDatabase.households;
  $PantryItemsTable get pantryItems => attachedDatabase.pantryItems;
  PantryDaoManager get managers => PantryDaoManager(this);
}

class PantryDaoManager {
  final _$PantryDaoMixin _db;
  PantryDaoManager(this._db);
  $$HouseholdsTableTableManager get households =>
      $$HouseholdsTableTableManager(_db.attachedDatabase, _db.households);
  $$PantryItemsTableTableManager get pantryItems =>
      $$PantryItemsTableTableManager(_db.attachedDatabase, _db.pantryItems);
}

mixin _$GroceryDaoMixin on DatabaseAccessor<AppDatabase> {
  $HouseholdsTable get households => attachedDatabase.households;
  $CookbooksTable get cookbooks => attachedDatabase.cookbooks;
  $RecipesTable get recipes => attachedDatabase.recipes;
  $GroceryItemsTable get groceryItems => attachedDatabase.groceryItems;
  GroceryDaoManager get managers => GroceryDaoManager(this);
}

class GroceryDaoManager {
  final _$GroceryDaoMixin _db;
  GroceryDaoManager(this._db);
  $$HouseholdsTableTableManager get households =>
      $$HouseholdsTableTableManager(_db.attachedDatabase, _db.households);
  $$CookbooksTableTableManager get cookbooks =>
      $$CookbooksTableTableManager(_db.attachedDatabase, _db.cookbooks);
  $$RecipesTableTableManager get recipes =>
      $$RecipesTableTableManager(_db.attachedDatabase, _db.recipes);
  $$GroceryItemsTableTableManager get groceryItems =>
      $$GroceryItemsTableTableManager(_db.attachedDatabase, _db.groceryItems);
}

mixin _$SyncOutboxDaoMixin on DatabaseAccessor<AppDatabase> {
  $SyncOutboxTable get syncOutbox => attachedDatabase.syncOutbox;
  SyncOutboxDaoManager get managers => SyncOutboxDaoManager(this);
}

class SyncOutboxDaoManager {
  final _$SyncOutboxDaoMixin _db;
  SyncOutboxDaoManager(this._db);
  $$SyncOutboxTableTableManager get syncOutbox =>
      $$SyncOutboxTableTableManager(_db.attachedDatabase, _db.syncOutbox);
}
