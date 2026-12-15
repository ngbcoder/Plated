// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../features/placeholder_screen.dart';
import '../features/recipe_box/recipe_box_screen.dart';

/// Adaptive app shell: bottom NavigationBar on compact screens,
/// NavigationRail on expanded (tablet/foldable) widths. The selected
/// destination's state is preserved with an IndexedStack.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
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
    PlaceholderScreen(
      title: 'Meal Plan',
      icon: Icons.calendar_month_outlined,
      message: 'Plan the week ahead. Arriving with the meal planner.',
    ),
    PlaceholderScreen(
      title: 'Grocery',
      icon: Icons.shopping_basket_outlined,
      message: 'A shared smart list grouped by aisle. Coming soon.',
    ),
    PlaceholderScreen(
      title: 'Pantry',
      icon: Icons.inventory_2_outlined,
      message: 'Track zones, expirations, and stock. Coming soon.',
    ),
  ];

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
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
                Expanded(child: body),
              ],
            ),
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
        );
      },
    );
  }
}
