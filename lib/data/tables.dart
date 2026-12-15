import 'package:drift/drift.dart';

/// Meal slots on the planning calendar. Stored as TEXT.
enum SlotType { breakfast, lunch, dinner, snack }

/// Temperature zones used to partition pantry inventory. Stored as TEXT.
enum StorageZone { fridge, freezer, cupboard, spice }

/// Entity kinds tracked by the synchronization outbox. Stored as TEXT.
enum SyncEntityType { recipe, grocery, pantry, mealPlan }

/// Epoch milliseconds for all sync-capable timestamps.
int nowMs() => DateTime.now().millisecondsSinceEpoch;

class Households extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class Cookbooks extends Table {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();
  TextColumn get name => text()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Recipes extends Table {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();
  TextColumn get title => text()();
  TextColumn get cookbookId => text().nullable().references(Cookbooks, #id)();
  TextColumn get photoPath => text().nullable()();
  IntColumn get servings => integer().withDefault(const Constant(4))();
  IntColumn get prepTimeMinutes => integer().withDefault(const Constant(0))();
  IntColumn get cookTimeMinutes => integer().withDefault(const Constant(0))();
  TextColumn get ingredientsJson => text()();
  TextColumn get instructionsJson => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get sourceUrl => text().nullable()();
  IntColumn get rating => integer().withDefault(const Constant(0))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class MealPlans extends Table {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();
  TextColumn get recipeId => text().nullable().references(Recipes, #id)();
  TextColumn get customTitle => text().nullable()();
  TextColumn get date => text()();
  TextColumn get slotType => textEnum<SlotType>()();
  IntColumn get servings => integer().withDefault(const Constant(4))();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class PantryItems extends Table {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();
  TextColumn get name => text()();
  RealColumn get quantity => real().withDefault(const Constant(1.0))();
  TextColumn get unit => text()();
  TextColumn get storageZone => textEnum<StorageZone>()();
  TextColumn get expirationDate => text().nullable()();
  TextColumn get barcode => text().nullable()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class GroceryItems extends Table {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();
  TextColumn get recipeId => text().nullable().references(Recipes, #id)();
  TextColumn get name => text()();
  RealColumn get quantity => real().withDefault(const Constant(1.0))();
  TextColumn get unit => text()();
  TextColumn get aisle => text().withDefault(const Constant('Other'))();
  BoolColumn get isChecked => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class SyncOutbox extends Table {
  IntColumn get mutationId => integer().autoIncrement()();
  TextColumn get entityType => textEnum<SyncEntityType>()();
  TextColumn get entityId => text()();
  TextColumn get payloadJson => text()();
  IntColumn get createdAt => integer()();
}
