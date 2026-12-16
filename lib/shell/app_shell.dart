// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/planning/grocery_screen.dart';
import '../features/planning/meal_planner_screen.dart';
import '../features/planning/pantry_screen.dart';
import '../features/recipe_box/recipe_box_screen.dart';
import '../features/recipe_box/cook_timers.dart';
import '../shell/kitchen_toolbar.dart';

/// Adaptive app shell: bottom NavigationBar on compact screens,
/// NavigationRail on expanded (tablet/foldable) widths. The selected
/// destination's state is preserved with an IndexedStack. A floating
/// Kitchen Toolbar (with the active-timer tray) stays available across
/// destinations so cook timers survive leaving Cook Mode.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;

  static const List<({String label, IconData icon, IconData selectedIcon})>
  _destinations = [
    (label: 'Recipes', icon: Icons.book_outlined, selectedIcon: Icons.book),
    (
      label: 'Meal Plan',
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month,
    ),
    (
      label: 'Grocery',
      icon: Icons.shopping_basket_outlined,
      selectedIcon: Icons.shopping_basket,
    ),
    (
      label: 'Pantry',
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2,
    ),
  ];

  static const List<Widget> _pages = [
    RecipeBoxScreen(),
    MealPlannerScreen(),
    GroceryScreen(),
    PantryScreen(),
  ];

  void _select(int index) => setState(() => _index = index);

  void _openTimerTray() {
    final timers = ref.read(cookTimersProvider);
    final active = timers.where((t) => !t.isExpired).toList();
    if (active.isEmpty) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _TimerTraySheet(timers: active),
    );
  }

  @override
  Widget build(BuildContext context) {
    final timers = ref.watch(cookTimersProvider);
    final activeTimers = timers.where((t) => !t.isExpired).toList();
    final body = IndexedStack(index: _index, children: _pages);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 840) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: _select,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final d in _destinations)
                      NavigationRailDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selectedIcon),
                        label: Text(d.label),
                      ),
                  ],
                ),
                const VerticalDivider(thickness: 1, width: 1),
                Expanded(child: _withFloatingToolbar(body, activeTimers)),
              ],
            ),
            floatingActionButton: activeTimers.isNotEmpty
                ? _kitchenFab(activeTimers.length)
                : null,
          );
        }
        return Scaffold(
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            destinations: [
              for (final d in _destinations)
                NavigationDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
                  label: d.label,
                ),
            ],
          ),
          floatingActionButton: activeTimers.isNotEmpty
              ? _kitchenFab(activeTimers.length)
              : null,
        );
      },
    );
  }

  Widget _withFloatingToolbar(Widget body, List<CookTimer> activeTimers) {
    return Stack(
      children: [
        body,
        if (activeTimers.isNotEmpty)
          Positioned(
            right: 24,
            bottom: 96,
            child: _kitchenFab(activeTimers.length),
          ),
      ],
    );
  }

  Widget _kitchenFab(int activeTimerCount) {
    return FloatingKitchenToolbar(
      activeTimerCount: activeTimerCount,
      onTimersTap: _openTimerTray,
    );
  }
}

/// Bottom sheet listing active cook timers with cancel / +1 minute quick
/// actions and a "repeat last" option.
class _TimerTraySheet extends ConsumerWidget {
  final List<CookTimer> timers;

  const _TimerTraySheet({required this.timers});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Active timers',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 16),
          ...timers.map((timer) => _TimerRow(timer: timer)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () {
              ref.read(cookTimersProvider.notifier).repeatLastTimer();
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.timer),
            label: const Text('Repeat last timer'),
            style: FilledButton.styleFrom(
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerRow extends ConsumerWidget {
  final CookTimer timer;

  const _TimerRow({required this.timer});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final expired = timer.isExpired;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  timer.label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  expired ? 'Done' : '${_format(timer.remaining)} remaining',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: expired ? scheme.onSurfaceVariant : scheme.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (!expired) ...[
            IconButton.filledTonal(
              onPressed: () {
                ref.read(cookTimersProvider.notifier).addMinute(timer.id);
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.add, size: 20),
              tooltip: '+1 minute',
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(6),
            ),
            IconButton(
              onPressed: () {
                ref.read(cookTimersProvider.notifier).cancelTimer(timer.id);
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.close, size: 20),
              tooltip: 'Cancel',
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(6),
            ),
          ],
        ],
      ),
    );
  }

  String _format(Duration d) {
    final totalSeconds = d.inSeconds;
    if (totalSeconds <= 0) return '0s';
    if (totalSeconds >= 3600) {
      final hours = totalSeconds ~/ 3600;
      final minutes = (totalSeconds % 3600) ~/ 60;
      return minutes > 0 ? '${hours}h ${minutes}m' : '${hours}h';
    }
    if (totalSeconds >= 60) {
      final minutes = totalSeconds ~/ 60;
      final seconds = totalSeconds % 60;
      return seconds > 0 ? '${minutes}m ${seconds}s' : '${minutes}m';
    }
    return '${totalSeconds}s';
  }
}
