/// Filter chips on the Recipe Box screen.
enum RecipeFilter { all, favorites, under30Min, pantryMatch }

/// Display-ready recipe data for list/hero cards. Pure Dart (no Flutter
/// types) so filtering can be unit tested without widget bindings;
/// color values are raw ARGB ints converted at the widget layer.
class RecipeSummary {
  const RecipeSummary({
    required this.id,
    required this.title,
    required this.cookbook,
    required this.totalMinutes,
    required this.rating,
    required this.servings,
    required this.isFavorite,
    required this.isInPantry,
    required this.gradientStart,
    required this.gradientEnd,
    this.photoPath,
  });

  final String id;
  final String title;
  final String cookbook;
  final int totalMinutes;
  final double rating;
  final int servings;
  final bool isFavorite;
  final String? photoPath;

  /// True when every ingredient is already stocked in the pantry.
  final bool isInPantry;

  /// ARGB gradient stops for the card artwork placeholder.
  final int gradientStart;
  final int gradientEnd;
}

/// A cookbook shown as a tappable tile in the horizontal strip.
class CookbookSummary {
  const CookbookSummary({
    required this.name,
    required this.recipeCount,
    required this.gradientStart,
    required this.gradientEnd,
  });

  final String name;
  final int recipeCount;
  final int gradientStart;
  final int gradientEnd;
}

/// Applies a text query (title/cookbook, case-insensitive) and a filter
/// chip to [recipes], preserving order.
List<RecipeSummary> filterRecipes(
  Iterable<RecipeSummary> recipes, {
  String query = '',
  RecipeFilter filter = RecipeFilter.all,
}) {
  final q = query.trim().toLowerCase();
  return recipes.where((recipe) {
    if (q.isNotEmpty &&
        !recipe.title.toLowerCase().contains(q) &&
        !recipe.cookbook.toLowerCase().contains(q)) {
      return false;
    }
    return switch (filter) {
      RecipeFilter.all => true,
      RecipeFilter.favorites => recipe.isFavorite,
      RecipeFilter.under30Min => recipe.totalMinutes <= 30,
      RecipeFilter.pantryMatch => recipe.isInPantry,
    };
  }).toList();
}

/// The catalog starts empty on a fresh install; recipes arrive via
/// Paprika import (M1.8), the web clipper (M1.7), or manual entry.
/// These consts are the initial value the screen renders until the
/// local database is wired in.
const List<RecipeSummary> initialRecipes = [];

/// Featured ("Tonight's pick") carousel entries, once promoted.
const List<RecipeSummary> initialFeatured = [];

/// Cookbook strip entries, once cookbooks exist.
const List<CookbookSummary> initialCookbooks = [];
