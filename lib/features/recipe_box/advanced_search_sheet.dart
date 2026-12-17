// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../theme/app_motion.dart';
import 'recipe_summary.dart';

Future<AdvancedSearchCriteria?> showAdvancedSearchSheet({
  required BuildContext context,
  required AdvancedSearchCriteria currentCriteria,
  required List<CookbookSummary> cookbooks,
}) {
  return showModalBottomSheet<AdvancedSearchCriteria>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (context) => AdvancedSearchSheet(
      initialCriteria: currentCriteria,
      cookbooks: cookbooks,
    ),
  );
}

class AdvancedSearchSheet extends StatefulWidget {
  final AdvancedSearchCriteria initialCriteria;
  final List<CookbookSummary> cookbooks;

  const AdvancedSearchSheet({
    super.key,
    required this.initialCriteria,
    required this.cookbooks,
  });

  @override
  State<AdvancedSearchSheet> createState() => _AdvancedSearchSheetState();
}

class _AdvancedSearchSheetState extends State<AdvancedSearchSheet> {
  late String? _selectedCookbook;
  late int? _maxTimeMinutes;
  late double? _minRating;
  late bool _pantryMatchOnly;

  @override
  void initState() {
    super.initState();
    _selectedCookbook = widget.initialCriteria.selectedCookbook;
    _maxTimeMinutes = widget.initialCriteria.maxTimeMinutes;
    _minRating = widget.initialCriteria.minRating;
    _pantryMatchOnly = widget.initialCriteria.pantryMatchOnly;
  }

  void _reset() {
    setState(() {
      _selectedCookbook = null;
      _maxTimeMinutes = null;
      _minRating = null;
      _pantryMatchOnly = false;
    });
    CastironHaptics.checkboxToggle();
  }

  void _apply() {
    CastironHaptics.checkboxToggle();
    final updated = widget.initialCriteria.copyWith(
      selectedCookbook: _selectedCookbook,
      maxTimeMinutes: _maxTimeMinutes,
      minRating: _minRating,
      pantryMatchOnly: _pantryMatchOnly,
      clearCookbook: _selectedCookbook == null,
      clearMaxTime: _maxTimeMinutes == null,
      clearMinRating: _minRating == null,
    );
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Filter Recipes',
                style: theme.textTheme.headlineSmall?.copyWith(fontSize: 22),
              ),
              const Spacer(),
              TextButton(onPressed: _reset, child: const Text('Reset All')),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Cookbook selection
          if (widget.cookbooks.isNotEmpty) ...[
            Text('Cookbook', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All Cookbooks'),
                    selected: _selectedCookbook == null,
                    onSelected: (_) {
                      setState(() => _selectedCookbook = null);
                      CastironHaptics.checkboxToggle();
                    },
                  ),
                  const SizedBox(width: 8),
                  for (final cb in widget.cookbooks) ...[
                    ChoiceChip(
                      label: Text(cb.name),
                      selected:
                          _selectedCookbook?.toLowerCase() ==
                          cb.name.toLowerCase(),
                      onSelected: (selected) {
                        setState(() {
                          _selectedCookbook = selected ? cb.name : null;
                        });
                        CastironHaptics.checkboxToggle();
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Max Cooking Time
          Text('Max Total Time', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final timeOption in const [null, 15, 30, 45, 60]) ...[
                  ChoiceChip(
                    label: Text(
                      timeOption == null ? 'Any time' : '≤ $timeOption min',
                    ),
                    selected: _maxTimeMinutes == timeOption,
                    onSelected: (_) {
                      setState(() => _maxTimeMinutes = timeOption);
                      CastironHaptics.checkboxToggle();
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Minimum Rating
          Text('Minimum Rating', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final ratingOption in const [null, 3.0, 4.0, 5.0]) ...[
                  ChoiceChip(
                    label: Text(
                      ratingOption == null
                          ? 'Any rating'
                          : '${ratingOption.toInt()}+ ★',
                    ),
                    selected: _minRating == ratingOption,
                    onSelected: (_) {
                      setState(() => _minRating = ratingOption);
                      CastironHaptics.checkboxToggle();
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Pantry Match Only
          SwitchListTile(
            title: const Text('Pantry Match Only'),
            subtitle: const Text(
              'Only show recipes using ingredients in your pantry',
            ),
            value: _pantryMatchOnly,
            onChanged: (val) {
              setState(() => _pantryMatchOnly = val);
              CastironHaptics.checkboxToggle();
            },
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 24),

          // Apply button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: _apply,
              style: FilledButton.styleFrom(shape: const StadiumBorder()),
              child: const Text('Apply Filters'),
            ),
          ),
        ],
      ),
    );
  }
}
