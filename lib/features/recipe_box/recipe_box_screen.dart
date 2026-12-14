// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../theme/app_motion.dart';
import '../../theme/app_shape.dart';
import 'recipe_summary.dart';

/// Recipe Box destination: searchable catalog with cookbook strip,
/// featured carousel, and recipe list. Starts empty on a fresh install;
/// populated by imports and manual entry.
class RecipeBoxScreen extends StatefulWidget {
  const RecipeBoxScreen({super.key});

  @override
  State<RecipeBoxScreen> createState() => _RecipeBoxScreenState();
}

class _RecipeBoxScreenState extends State<RecipeBoxScreen> {
  final TextEditingController _searchController = TextEditingController();
  RecipeFilter _filter = RecipeFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = filterRecipes(
      initialRecipes,
      query: _searchController.text,
      filter: _filter,
    );
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _header(context)),
          if (initialRecipes.isEmpty)
            SliverToBoxAdapter(child: _welcomeEmptyState(context))
          else ...[
            SliverToBoxAdapter(child: _searchRow(context)),
            SliverToBoxAdapter(child: _chips(context)),
            if (initialCookbooks.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: _sectionHead(context, 'Cookbooks', 'SEE ALL'),
              ),
              SliverToBoxAdapter(child: _cookbooks(context)),
            ],
            if (initialFeatured.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: _sectionHead(context, "Tonight's pick", '1 / 3'),
              ),
              SliverToBoxAdapter(child: _featured(context)),
            ],
            SliverToBoxAdapter(
              child: _sectionHead(context, 'Recent recipes', 'SORT'),
            ),
            if (visible.isEmpty)
              SliverToBoxAdapter(child: _emptyState(context))
            else
              SliverList.builder(
                itemCount: visible.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: _recipeCard(context, visible[index]),
                ),
              ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 96)),
        ],
      ),
      floatingActionButton: _addRecipePill(context),
    );
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YOUR KITCHEN',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.secondary,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Recipe Box',
                  style: theme.textTheme.headlineLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          CircleAvatar(
            radius: 20,
            backgroundColor: theme.colorScheme.secondary,
            child: Text(
              'JD',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchRow(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pillBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(23),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search recipes, ingredients\u2026',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: scheme.surfaceContainerLowest,
                border: pillBorder,
                enabledBorder: pillBorder,
                focusedBorder: pillBorder.copyWith(
                  borderSide: BorderSide(color: scheme.primary, width: 1.5),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            onPressed: () {},
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
    );
  }

  Widget _chips(BuildContext context) {
    const labels = {
      RecipeFilter.all: 'All recipes',
      RecipeFilter.favorites: 'Favorites',
      RecipeFilter.under30Min: 'Under 30 min',
      RecipeFilter.pantryMatch: 'Pantry match',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final filter in RecipeFilter.values) ...[
              ChoiceChip(
                label: Text(labels[filter]!),
                avatar: filter == RecipeFilter.favorites
                    ? const Icon(Icons.favorite, size: 14)
                    : null,
                selected: _filter == filter,
                onSelected: (_) {
                  setState(() => _filter = filter);
                  PlatedHaptics.checkboxToggle();
                },
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionHead(BuildContext context, String title, String action) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(fontSize: 20),
          ),
          const Spacer(),
          Text(
            action,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cookbooks(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: 124,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: initialCookbooks.length,
        separatorBuilder: (context, index) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final cookbook = initialCookbooks[index];
          return Container(
            width: 104,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(cookbook.gradientStart),
                        Color(cookbook.gradientEnd),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  cookbook.name,
                  style: theme.textTheme.titleSmall?.copyWith(fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${cookbook.recipeCount} recipes',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _featured(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: 214,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        itemCount: initialFeatured.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final recipe = initialFeatured[index];
          return Container(
            width: 300,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: PlatedShapes.heroBorderRadius,
              border: Border.all(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 108,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(recipe.gradientStart),
                        Color(recipe.gradientEnd),
                      ],
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 0, 0),
                      child: Chip(
                        label: const Text('Featured'),
                        labelStyle: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                        backgroundColor: scheme.surface.withValues(alpha: 0.9),
                        side: BorderSide.none,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.title,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontSize: 20,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${recipe.totalMinutes} min \u00b7 ${recipe.servings} servings \u00b7 ${recipe.cookbook}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.play_arrow, size: 16),
                        label: const Text('Start Cook Mode'),
                        style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _recipeCard(BuildContext context, RecipeSummary recipe) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final metaStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: PlatedShapes.cardBorderRadius,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(recipe.gradientStart),
                      Color(recipe.gradientEnd),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 17,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_outlined,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text('${recipe.totalMinutes} min', style: metaStyle),
                        const SizedBox(width: 10),
                        Icon(Icons.star, size: 14, color: scheme.tertiary),
                        const SizedBox(width: 4),
                        Text(
                          recipe.rating.toStringAsFixed(1),
                          style: metaStyle?.copyWith(
                            color: scheme.tertiary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (recipe.isFavorite) ...[
                          const SizedBox(width: 10),
                          Icon(Icons.favorite, size: 14, color: scheme.primary),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _welcomeEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 48, 20, 32),
      child: Center(
        child: Column(
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: scheme.secondaryContainer,
              child: Icon(
                Icons.menu_book_outlined,
                size: 40,
                color: scheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            Text('No recipes yet', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Import a Paprika export or add your first recipe\nto start your Recipe Box.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.search_off,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'No recipes match your search',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Try a different search or filter.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _addRecipePill(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return Material(
      color: scheme.primary,
      borderRadius: PlatedShapes.toolbarBorderRadius,
      elevation: 6,
      shadowColor: scheme.primary.withValues(alpha: 0.35),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: PlatedShapes.toolbarHeight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton.icon(
              onPressed: () {},
              icon: Icon(Icons.add, color: scheme.onPrimary),
              label: Text(
                'Add recipe',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onPrimary,
                  fontSize: 15,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: scheme.onPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
            ),
            Container(
              width: 36,
              height: 36,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                color: scheme.onPrimary.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                onPressed: () {},
                icon: Icon(
                  Icons.expand_more,
                  size: 18,
                  color: scheme.onPrimary,
                ),
                padding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
