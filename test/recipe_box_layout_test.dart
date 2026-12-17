// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/data/app_database.dart';
import 'package:castiron/data/database_provider.dart';
import 'package:castiron/features/recipe_box/recipe_box_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(List<Recipe> recipes, List<Cookbook> cookbooks, double scale) {
  return ProviderScope(
    overrides: [
      recipesStreamProvider.overrideWith((ref) => Stream.value(recipes)),
      cookbooksStreamProvider.overrideWith((ref) => Stream.value(cookbooks)),
    ],
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: const RecipeBoxScreen(),
    ),
  );
}

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  final recipes = [
    Recipe(
      id: 'recipe-1',
      householdId: 'default-household',
      title: 'Charred Lime Chicken Tacos',
      cookbookId: 'cookbook-1',
      servings: 4,
      prepTimeMinutes: 10,
      cookTimeMinutes: 20,
      ingredientsJson: '[]',
      instructionsJson: '[]',
      rating: 0,
      isFavorite: false,
      updatedAt: 0,
    ),
  ];

  final cookbooks = [
    Cookbook(
      id: 'cookbook-1',
      householdId: 'default-household',
      name: 'Weeknight Dinners',
      updatedAt: 0,
    ),
  ];

  for (final scale in [1.0, 1.15, 1.3, 1.5]) {
    testWidgets('cookbook strip fits at ${scale}x text scale', (tester) async {
      await tester.pumpWidget(_app(recipes, cookbooks, scale));
      await tester.pumpAndSettle();

      expect(find.text('Weeknight Dinners'), findsOneWidget);
      expect(find.text('1 recipe'), findsOneWidget);

      if (scale == 1.0) {
        // The fixture recipe is unrated (rating 0): no star or "0.0".
        expect(find.text('0.0'), findsNothing);
        expect(find.byIcon(Icons.star), findsNothing);

        final image = find.byKey(const ValueKey('cookbook_image'));
        final size = tester.getSize(image);
        expect(size.width, 78);
        expect(size.height, greaterThan(40));
      }
    });
  }
}
