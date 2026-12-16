/// Filter chips on the Recipe Box screen.
enum RecipeFilter { all, favorites, under30Min, pantryMatch }

/// Display-ready recipe data for recipe cards. Pure Dart (no Flutter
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
    this.sampleRecipePhotoPath,
  });

  final String name;
  final int recipeCount;
  final int gradientStart;
  final int gradientEnd;
  final String? sampleRecipePhotoPath;
}

/// Multi-rule filter criteria for advanced search.
class AdvancedSearchCriteria {
  final String query;
  final RecipeFilter chipFilter;
  final String? selectedCookbook;
  final int? maxTimeMinutes;
  final double? minRating;
  final bool pantryMatchOnly;

  const AdvancedSearchCriteria({
    this.query = '',
    this.chipFilter = RecipeFilter.all,
    this.selectedCookbook,
    this.maxTimeMinutes,
    this.minRating,
    this.pantryMatchOnly = false,
  });

  bool get hasActiveFilters =>
      query.isNotEmpty ||
      chipFilter != RecipeFilter.all ||
      (selectedCookbook != null && selectedCookbook!.isNotEmpty) ||
      maxTimeMinutes != null ||
      minRating != null ||
      pantryMatchOnly;

  AdvancedSearchCriteria copyWith({
    String? query,
    RecipeFilter? chipFilter,
    String? selectedCookbook,
    int? maxTimeMinutes,
    double? minRating,
    bool? pantryMatchOnly,
    bool clearCookbook = false,
    bool clearMaxTime = false,
    bool clearMinRating = false,
  }) {
    return AdvancedSearchCriteria(
      query: query ?? this.query,
      chipFilter: chipFilter ?? this.chipFilter,
      selectedCookbook: clearCookbook
          ? null
          : (selectedCookbook ?? this.selectedCookbook),
      maxTimeMinutes: clearMaxTime
          ? null
          : (maxTimeMinutes ?? this.maxTimeMinutes),
      minRating: clearMinRating ? null : (minRating ?? this.minRating),
      pantryMatchOnly: pantryMatchOnly ?? this.pantryMatchOnly,
    );
  }
}

/// Applies a multi-rule search criteria to [recipes], preserving order.
List<RecipeSummary> filterRecipes(
  Iterable<RecipeSummary> recipes, {
  String query = '',
  RecipeFilter filter = RecipeFilter.all,
  AdvancedSearchCriteria? criteria,
}) {
  final c =
      criteria ?? AdvancedSearchCriteria(query: query, chipFilter: filter);
  final q = c.query.trim().toLowerCase();

  return recipes.where((recipe) {
    if (q.isNotEmpty &&
        !recipe.title.toLowerCase().contains(q) &&
        !recipe.cookbook.toLowerCase().contains(q)) {
      return false;
    }

    if (c.selectedCookbook != null &&
        c.selectedCookbook!.isNotEmpty &&
        recipe.cookbook.toLowerCase() != c.selectedCookbook!.toLowerCase()) {
      return false;
    }

    if (c.maxTimeMinutes != null && recipe.totalMinutes > c.maxTimeMinutes!) {
      return false;
    }

    if (c.minRating != null && recipe.rating < c.minRating!) {
      return false;
    }

    if (c.pantryMatchOnly && !recipe.isInPantry) {
      return false;
    }

    return switch (c.chipFilter) {
      RecipeFilter.all => true,
      RecipeFilter.favorites => recipe.isFavorite,
      RecipeFilter.under30Min => recipe.totalMinutes <= 30,
      RecipeFilter.pantryMatch => recipe.isInPantry,
    };
  }).toList();
}

const List<RecipeSummary> initialRecipes = [];
const List<CookbookSummary> initialCookbooks = [];
