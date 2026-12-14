import 'package:flutter_test/flutter_test.dart';
import 'package:plated/features/recipe_box/recipe_summary.dart';

RecipeSummary _recipe(
  String title, {
  String cookbook = 'Weeknight',
  int minutes = 20,
  bool favorite = false,
  bool inPantry = false,
}) => RecipeSummary(
  id: title,
  title: title,
  cookbook: cookbook,
  totalMinutes: minutes,
  rating: 4.5,
  servings: 4,
  isFavorite: favorite,
  isInPantry: inPantry,
  gradientStart: 0,
  gradientEnd: 0,
);

void main() {
  final recipes = [
    _recipe('Charred Lime Chicken Tacos', minutes: 35, favorite: true),
    _recipe(
      'Golden Lentil Soup',
      cookbook: 'Meal Prep',
      minutes: 25,
      inPantry: true,
    ),
    _recipe(
      'Sourdough Pancakes',
      cookbook: 'Baking',
      minutes: 20,
      favorite: true,
      inPantry: true,
    ),
  ];

  test('starts empty on a fresh install', () {
    expect(initialRecipes, isEmpty);
    expect(initialFeatured, isEmpty);
    expect(initialCookbooks, isEmpty);
  });

  test('no filter returns everything in order', () {
    expect(filterRecipes(recipes), recipes);
  });

  test('query matches title case-insensitively', () {
    final result = filterRecipes(recipes, query: 'TACOS');
    expect(result.map((r) => r.title), ['Charred Lime Chicken Tacos']);
  });

  test('query matches cookbook name', () {
    final result = filterRecipes(recipes, query: 'baking');
    expect(result.map((r) => r.title), ['Sourdough Pancakes']);
  });

  test('favorites filter keeps only favorites', () {
    final result = filterRecipes(recipes, filter: RecipeFilter.favorites);
    expect(result.map((r) => r.title), [
      'Charred Lime Chicken Tacos',
      'Sourdough Pancakes',
    ]);
  });

  test('under 30 min filter excludes 35-minute recipes', () {
    final result = filterRecipes(recipes, filter: RecipeFilter.under30Min);
    expect(result.map((r) => r.title), [
      'Golden Lentil Soup',
      'Sourdough Pancakes',
    ]);
  });

  test('pantry match filter keeps only fully stocked recipes', () {
    final result = filterRecipes(recipes, filter: RecipeFilter.pantryMatch);
    expect(result.map((r) => r.title), [
      'Golden Lentil Soup',
      'Sourdough Pancakes',
    ]);
  });

  test('query and filter combine', () {
    final result = filterRecipes(
      recipes,
      query: 'soup',
      filter: RecipeFilter.pantryMatch,
    );
    expect(result.map((r) => r.title), ['Golden Lentil Soup']);
  });

  test('unmatched query returns empty', () {
    expect(filterRecipes(recipes, query: 'sushi'), isEmpty);
  });
}
