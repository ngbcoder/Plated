// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import '../../data/database_provider.dart';
import '../../theme/app_motion.dart';
import 'duplicate_merge_service.dart';
import 'fuzzy_duplicates.dart';

/// Review screen for probable duplicate recipes (score ≥ 80%).
///
/// Merging is non-destructive: the keeper absorbs the duplicate's
/// missing fields, and the duplicate is soft-deleted (tombstone synced,
/// row retained). "Keep both" dismisses the pair persistently.
class DuplicateReviewScreen extends ConsumerStatefulWidget {
  const DuplicateReviewScreen({
    super.key,
    required this.dismissedPairs,
    required this.onDismissedChanged,
  });

  final Set<String> dismissedPairs;
  final ValueChanged<Set<String>> onDismissedChanged;

  @override
  ConsumerState<DuplicateReviewScreen> createState() =>
      _DuplicateReviewScreenState();
}

class _DuplicateReviewScreenState extends ConsumerState<DuplicateReviewScreen> {
  late Set<String> _dismissed;
  bool _merging = false;

  @override
  void initState() {
    super.initState();
    _dismissed = {...widget.dismissedPairs};
  }

  void _dismissPair(DuplicatePair pair) {
    setState(() => _dismissed.add(pair.key));
    widget.onDismissedChanged(Set.of(_dismissed));
    CastironHaptics.checkboxToggle();
  }

  Future<void> _merge(DuplicatePair pair, {required bool keepFirst}) async {
    if (_merging) return;
    final keeper = keepFirst ? pair.first : pair.second;
    final duplicate = keepFirst ? pair.second : pair.first;
    setState(() => _merging = true);
    CastironHaptics.checkboxToggle();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await DuplicateMergeService(ref.read(databaseProvider))
          .mergeRecipes(keeperId: keeper.id, duplicateId: duplicate.id);
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Merged. The other copy was soft-deleted.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text('Merge failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _merging = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final recipes = ref.watch(recipesStreamProvider).value ?? [];
    final cookbooks = ref.watch(cookbooksStreamProvider).value ?? [];
    final cookbookNames = {for (final cb in cookbooks) cb.id: cb.name};
    final byId = {for (final r in recipes) r.id: r};

    final pairs = FuzzyDuplicates.findProbableDuplicatePairs(
      recipes.map(RecipeDuplicateCandidate.fromRecipe),
    ).where((p) => !_dismissed.contains(p.key)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Possible duplicates')),
      body: pairs.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 48,
                      color: scheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No probable duplicates found.',
                      style: theme.textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Recipes scoring 80% or higher on title and '
                      'ingredient similarity appear here for review.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                for (final pair in pairs)
                  _pairCard(pair, byId, cookbookNames, theme, scheme),
              ],
            ),
    );
  }

  Widget _pairCard(
    DuplicatePair pair,
    Map<String, Recipe> byId,
    Map<String, String> cookbookNames,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final first = byId[pair.first.id];
    final second = byId[pair.second.id];
    if (first == null || second == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Chip(
                label: Text('${(pair.score * 100).round()}% match'),
                backgroundColor: scheme.secondaryContainer,
              ),
              const Spacer(),
              TextButton(
                onPressed: _merging ? null : () => _dismissPair(pair),
                child: const Text('Keep both'),
              ),
            ],
          ),
          _recipeSide(first, cookbookNames[first.cookbookId]),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '— vs —',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          _recipeSide(second, cookbookNames[second.cookbookId]),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: _merging
                      ? null
                      : () => _merge(pair, keepFirst: true),
                  child: const Text('Keep first'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: _merging
                      ? null
                      : () => _merge(pair, keepFirst: false),
                  child: const Text('Keep second'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _recipeSide(Recipe recipe, String? cookbookName) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final totalMinutes = recipe.prepTimeMinutes + recipe.cookTimeMinutes;
    final meta = [
      cookbookName ?? 'General',
      '${recipe.servings} servings',
      if (totalMinutes > 0) '$totalMinutes min',
      if (recipe.rating > 0) '★ ${recipe.rating}',
    ].join(' • ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                recipe.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (recipe.isFavorite)
              Icon(Icons.favorite, size: 18, color: scheme.primary),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          meta,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
