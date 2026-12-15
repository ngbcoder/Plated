// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/app_database.dart';
import '../../data/database_provider.dart';
import '../../data/tables.dart';
import '../../theme/app_motion.dart';
import 'grocery_service.dart';
import 'meal_planner_service.dart';

final DateFormat _dateKeyFormat = DateFormat('yyyy-MM-dd');

DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _mondayOf(DateTime d) =>
    _dayOnly(d).subtract(Duration(days: d.weekday - 1));
DateTime _addDays(DateTime d, int days) =>
    _dayOnly(d).add(Duration(days: days));
bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _slotLabel(SlotType slot) => switch (slot) {
  SlotType.breakfast => 'Breakfast',
  SlotType.lunch => 'Lunch',
  SlotType.dinner => 'Dinner',
  SlotType.snack => 'Snack',
};

IconData _slotIcon(SlotType slot) => switch (slot) {
  SlotType.breakfast => Icons.wb_sunny_outlined,
  SlotType.lunch => Icons.lunch_dining_outlined,
  SlotType.dinner => Icons.dinner_dining_outlined,
  SlotType.snack => Icons.cookie_outlined,
};

/// Weekly/monthly meal planner: four slots per day, recipes assignable
/// by drag-and-drop from the tray, tap-to-pick, or custom titles.
/// Compiles a pantry-aware grocery list for the visible week.
class MealPlannerScreen extends ConsumerStatefulWidget {
  const MealPlannerScreen({super.key});

  @override
  ConsumerState<MealPlannerScreen> createState() => _MealPlannerScreenState();
}

class _MealPlannerScreenState extends ConsumerState<MealPlannerScreen> {
  late DateTime _weekStart;
  late DateTime _monthCursor;
  DateTime _selectedDate = _dayOnly(DateTime.now());
  bool _monthView = false;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _weekStart = _mondayOf(today);
    _monthCursor = DateTime(today.year, today.month);
  }

  ({DateTime from, DateTime to}) get _visibleRange {
    if (_monthView) {
      final first = DateTime(_monthCursor.year, _monthCursor.month);
      final last = DateTime(_monthCursor.year, _monthCursor.month + 1, 0);
      return (from: first, to: last);
    }
    return (from: _weekStart, to: _addDays(_weekStart, 6));
  }

  void _shift(int direction) {
    setState(() {
      if (_monthView) {
        _monthCursor = DateTime(
          _monthCursor.year,
          _monthCursor.month + direction,
        );
      } else {
        _weekStart = _addDays(_weekStart, 7 * direction);
      }
    });
  }

  void _goToday() {
    final today = DateTime.now();
    setState(() {
      _weekStart = _mondayOf(today);
      _monthCursor = DateTime(today.year, today.month);
      _selectedDate = _dayOnly(today);
    });
  }

  Future<void> _assign(
    DateTime date,
    SlotType slot, {
    String? recipeId,
    String? customTitle,
  }) async {
    final householdId = ref.read(currentHouseholdIdProvider);
    var servings = 4;
    if (recipeId != null) {
      final recipes = ref.read(recipesStreamProvider).value ?? [];
      for (final recipe in recipes) {
        if (recipe.id == recipeId) {
          servings = recipe.servings > 0 ? recipe.servings : 4;
          break;
        }
      }
    }
    await ref
        .read(mealPlannerServiceProvider)
        .assign(
          householdId: householdId,
          date: date,
          slot: slot,
          recipeId: recipeId,
          customTitle: customTitle,
          servings: servings,
        );
    if (mounted) PlatedHaptics.checkboxToggle();
  }

  Future<void> _remove(MealPlan plan) async {
    await ref.read(mealPlannerServiceProvider).remove(plan.id);
    if (mounted) PlatedHaptics.checkboxToggle();
  }

  Future<String?> _promptCustomTitle() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Custom meal title'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'e.g. Leftovers'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Plan it'),
          ),
        ],
      ),
    );
    controller.dispose();
    return (result == null || result.isEmpty) ? null : result;
  }

  Future<void> _pickForSlot(
    DateTime date,
    SlotType slot,
    MealPlan? existing,
  ) async {
    final recipes = ref.read(recipesStreamProvider).value ?? [];
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${_slotLabel(slot)} · ${DateFormat.MMMd().format(date)}'),
        content: SizedBox(
          width: 360,
          child: recipes.isEmpty
              ? const Text('No recipes yet. Import or add one first.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final recipe in recipes)
                      ListTile(
                        leading: const Icon(Icons.restaurant_menu),
                        title: Text(recipe.title),
                        subtitle: Text('${recipe.servings} servings'),
                        onTap: () => Navigator.of(dialogContext).pop(recipe.id),
                      ),
                  ],
                ),
        ),
        actions: [
          if (existing != null)
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('__remove__'),
              child: const Text('Remove from plan'),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('__custom__'),
            child: const Text('Custom title…'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    if (result == '__remove__') {
      if (existing != null) await _remove(existing);
    } else if (result == '__custom__') {
      final title = await _promptCustomTitle();
      if (title != null && mounted) {
        await _assign(date, slot, customTitle: title);
      }
    } else {
      await _assign(date, slot, recipeId: result);
    }
  }

  Future<void> _showDayEditor(DateTime date) async {
    final householdId = ref.read(currentHouseholdIdProvider);
    final db = ref.read(databaseProvider);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(DateFormat.EEEE().format(date)),
        content: SizedBox(
          width: 360,
          child: StreamBuilder<List<MealPlan>>(
            stream: db.mealPlanDao.watchMealPlansForDate(householdId, date),
            builder: (context, snapshot) {
              final plans = snapshot.data ?? [];
              final bySlot = {for (final p in plans) p.slotType: p};
              final recipes = ref.watch(recipesStreamProvider).value ?? [];
              final titles = {for (final r in recipes) r.id: r.title};
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final slot in SlotType.values)
                    ListTile(
                      leading: Icon(_slotIcon(slot)),
                      title: Text(_slotLabel(slot)),
                      subtitle: Text(
                        bySlot[slot] == null
                            ? 'Nothing planned'
                            : (bySlot[slot]!.customTitle ??
                                  titles[bySlot[slot]!.recipeId] ??
                                  'Meal'),
                      ),
                      trailing: bySlot[slot] == null
                          ? IconButton(
                              icon: const Icon(Icons.add),
                              tooltip: 'Assign recipe',
                              onPressed: () {
                                Navigator.of(dialogContext).pop();
                                _pickForSlot(date, slot, null);
                              },
                            )
                          : IconButton(
                              icon: const Icon(Icons.close),
                              tooltip: 'Remove',
                              onPressed: () => _remove(bySlot[slot]!),
                            ),
                      onTap: () {
                        Navigator.of(dialogContext).pop();
                        _pickForSlot(date, slot, bySlot[slot]);
                      },
                    ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _compileWeek() async {
    final householdId = ref.read(currentHouseholdIdProvider);
    final messenger = ScaffoldMessenger.of(context);
    final from = _weekStart;
    final to = _addDays(_weekStart, 6);
    final drafts = await ref
        .read(mealPlannerServiceProvider)
        .compileGroceryDrafts(householdId: householdId, from: from, to: to);
    final added = await ref
        .read(groceryServiceProvider)
        .addDrafts(householdId: householdId, drafts: drafts);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          added.isEmpty
              ? 'Nothing to add — pantry covers this week (or no recipes planned).'
              : 'Added ${added.length} item(s) to your grocery list.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    PlatedHaptics.checkboxToggle();
  }

  Future<void> _copyIcsLink(String householdId) async {
    final url = 'https://platedapp.vercel.app/api/calendar/$householdId.ics';
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Calendar feed link copied. In Google Calendar: Settings → '
          'Add calendar → Subscribe from web.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final householdId = ref.watch(currentHouseholdIdProvider);
    final db = ref.watch(databaseProvider);
    final recipes = ref.watch(recipesStreamProvider).value ?? [];
    final recipesById = {for (final r in recipes) r.id: r};
    final range = _visibleRange;

    return Scaffold(
      appBar: AppBar(title: const Text('Meal Planner')),
      body: StreamBuilder<List<MealPlan>>(
        stream: db.mealPlanDao.watchMealPlans(
          householdId,
          range.from,
          range.to,
        ),
        builder: (context, snapshot) {
          final plans = snapshot.data ?? [];
          final byKey = <String, MealPlan>{};
          final byDateCount = <String, int>{};
          for (final plan in plans) {
            byKey['${plan.date}|${plan.slotType.name}'] = plan;
            byDateCount[plan.date] = (byDateCount[plan.date] ?? 0) + 1;
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => _shift(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        _monthView
                            ? DateFormat.yMMMM().format(_monthCursor)
                            : '${DateFormat.MMMd().format(range.from)} – ${DateFormat.MMMd().format(range.to)}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    TextButton(onPressed: _goToday, child: const Text('Today')),
                    IconButton(
                      onPressed: () => _shift(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Week')),
                    ButtonSegment(value: true, label: Text('Month')),
                  ],
                  selected: {_monthView},
                  onSelectionChanged: (selection) =>
                      setState(() => _monthView = selection.first),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _monthView
                    ? _monthGrid(theme, scheme, byDateCount)
                    : _weekGrid(theme, scheme, byKey, recipesById),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _compileWeek,
                        icon: const Icon(Icons.shopping_cart_outlined),
                        label: const Text('Compile week grocery list'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      onPressed: () => _copyIcsLink(householdId),
                      icon: const Icon(Icons.rss_feed),
                      tooltip: 'Copy .ics calendar feed link',
                    ),
                  ],
                ),
              ),
              _recipeTray(theme, scheme, recipes),
            ],
          );
        },
      ),
    );
  }

  Widget _recipeTray(
    ThemeData theme,
    ColorScheme scheme,
    List<Recipe> recipes,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            recipes.isEmpty
                ? 'Import recipes to drag them into the planner.'
                : 'Drag recipes into slots — or tap a slot to pick.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final recipe in recipes)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: LongPressDraggable<String>(
                      data: recipe.id,
                      feedback: Material(
                        color: Colors.transparent,
                        child: Chip(label: Text(recipe.title)),
                      ),
                      childWhenDragging: Opacity(
                        opacity: 0.4,
                        child: Chip(label: Text(recipe.title)),
                      ),
                      child: Chip(
                        avatar: const Icon(Icons.restaurant_menu, size: 16),
                        label: Text(recipe.title),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _weekGrid(
    ThemeData theme,
    ColorScheme scheme,
    Map<String, MealPlan> byKey,
    Map<String, Recipe> recipesById,
  ) {
    final days = [for (var i = 0; i < 7; i++) _addDays(_weekStart, i)];
    final today = _dayOnly(DateTime.now());
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 52),
              for (final day in days)
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        DateFormat.E().format(day),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _sameDay(day, today)
                              ? scheme.primary
                              : Colors.transparent,
                        ),
                        child: Text(
                          '${day.day}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: _sameDay(day, today)
                                ? scheme.onPrimary
                                : scheme.onSurface,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final slot in SlotType.values)
            Row(
              children: [
                SizedBox(
                  width: 52,
                  child: Text(
                    _slotLabel(slot),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                for (final day in days)
                  Expanded(
                    child: _slotCell(
                      day,
                      slot,
                      byKey['${_dateKeyFormat.format(day)}|${slot.name}'],
                      recipesById,
                      theme,
                      scheme,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _slotCell(
    DateTime date,
    SlotType slot,
    MealPlan? plan,
    Map<String, Recipe> recipesById,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final title = plan == null
        ? null
        : (plan.customTitle ?? recipesById[plan.recipeId]?.title ?? 'Meal');
    return DragTarget<String>(
      onAcceptWithDetails: (details) =>
          _assign(date, slot, recipeId: details.data),
      builder: (context, candidate, rejected) {
        final active = candidate.isNotEmpty;
        return Container(
          height: 62,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: active
                ? scheme.primaryContainer
                : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: plan == null
              ? InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _pickForSlot(date, slot, null),
                  child: Center(
                    child: Icon(
                      Icons.add,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              : InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _pickForSlot(date, slot, plan),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 6, 2, 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Text(
                            title!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomRight,
                          child: IconButton(
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 24,
                              minHeight: 24,
                            ),
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.close, size: 14),
                            tooltip: 'Remove from plan',
                            onPressed: () => _remove(plan),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _monthGrid(
    ThemeData theme,
    ColorScheme scheme,
    Map<String, int> byDateCount,
  ) {
    final first = DateTime(_monthCursor.year, _monthCursor.month);
    final daysInMonth = DateTime(
      _monthCursor.year,
      _monthCursor.month + 1,
      0,
    ).day;
    final leading = first.weekday - 1;
    final today = _dayOnly(DateTime.now());

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          Row(
            children: [
              for (final label in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 0.85,
              ),
              itemCount: leading + daysInMonth,
              itemBuilder: (context, index) {
                if (index < leading) return const SizedBox.shrink();
                final day = DateTime(
                  _monthCursor.year,
                  _monthCursor.month,
                  index - leading + 1,
                );
                final planned = byDateCount[_dateKeyFormat.format(day)] ?? 0;
                final selected = _sameDay(day, _selectedDate);
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    setState(() => _selectedDate = day);
                    _showDayEditor(day);
                  },
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.primaryContainer
                          : scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                      border: selected
                          ? Border.all(color: scheme.primary)
                          : Border.all(color: scheme.outlineVariant),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${day.day}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: _sameDay(day, today)
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: _sameDay(day, today)
                                ? scheme.primary
                                : scheme.onSurface,
                          ),
                        ),
                        if (planned > 0)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < planned && i < 4; i++)
                                Container(
                                  width: 5,
                                  height: 5,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: scheme.primary,
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
