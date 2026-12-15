// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import '../../data/database_provider.dart';
import '../../theme/app_motion.dart';
import 'grocery_service.dart';
import 'ingredient_parser.dart';

/// Smart grocery list grouped by supermarket aisle, with strike-through,
/// drag reorder within an aisle, and add-by-text (parsed ingredient
/// lines). All mutations sync via the outbox.
class GroceryScreen extends ConsumerStatefulWidget {
  const GroceryScreen({super.key});

  @override
  ConsumerState<GroceryScreen> createState() => _GroceryScreenState();
}

class _GroceryScreenState extends ConsumerState<GroceryScreen> {
  final TextEditingController _addController = TextEditingController();

  @override
  void dispose() {
    _addController.dispose();
    super.dispose();
  }

  Future<void> _addFromText(String householdId) async {
    final line = _addController.text.trim();
    if (line.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final added = await ref
        .read(groceryServiceProvider)
        .addLine(householdId: householdId, line: line);
    if (!mounted) return;
    if (added == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not parse that item.')),
      );
      return;
    }
    _addController.clear();
    PlatedHaptics.checkboxToggle();
  }

  String _qtyText(GroceryItem item) {
    final qty = item.quantity == item.quantity.roundToDouble()
        ? item.quantity.toInt().toString()
        : item.quantity.toStringAsFixed(1);
    return item.unit.isEmpty ? qty : '$qty ${item.unit}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final householdId = ref.watch(currentHouseholdIdProvider);
    final db = ref.watch(databaseProvider);
    final service = ref.read(groceryServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Grocery list')),
      body: StreamBuilder<List<GroceryItem>>(
        stream: db.groceryDao.watchGroceryItems(householdId),
        builder: (context, snapshot) {
          final items = snapshot.data ?? [];
          final byAisle = <String, List<GroceryItem>>{};
          for (final item in items) {
            byAisle.putIfAbsent(item.aisle, () => []).add(item);
          }
          final aisleOrder = [
            for (final aisle in GroceryAisle.values) aisle.label,
            ...byAisle.keys.where(
              (label) => !GroceryAisle.values.any((a) => a.label == label),
            ),
          ];

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _addController,
                      decoration: InputDecoration(
                        hintText: 'Add item, e.g. 2 cups flour',
                        filled: true,
                        fillColor: scheme.surfaceContainerLowest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addFromText(householdId),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: () => _addFromText(householdId),
                    icon: const Icon(Icons.add),
                    tooltip: 'Add item',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 64),
                  child: Column(
                    children: [
                      Icon(
                        Icons.shopping_basket_outlined,
                        size: 48,
                        color: scheme.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Your grocery list is empty.',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add items by hand above, or compile a week '
                        'from the Meal Planner — duplicates merge '
                        'mathematically by canonical quantity.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              for (final aisleLabel in aisleOrder)
                if (byAisle[aisleLabel]?.isNotEmpty ?? false) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 20, bottom: 8),
                    child: Text(
                      aisleLabel.toUpperCase(),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: byAisle[aisleLabel]!.length,
                    onReorderItem: (oldIndex, newIndex) {
                      final section = List<GroceryItem>.from(
                        byAisle[aisleLabel]!,
                      );
                      final moved = section.removeAt(oldIndex);
                      section.insert(newIndex, moved);
                      service.reorderAisle(section);
                    },
                    itemBuilder: (context, index) {
                      final item = byAisle[aisleLabel]![index];
                      return ListTile(
                        key: ValueKey(item.id),
                        leading: Checkbox(
                          value: item.isChecked,
                          onChanged: (checked) =>
                              service.setChecked(item, checked ?? false),
                        ),
                        title: Text(
                          item.name,
                          style: TextStyle(
                            decoration: item.isChecked
                                ? TextDecoration.lineThrough
                                : null,
                            color: item.isChecked
                                ? scheme.onSurfaceVariant
                                : null,
                          ),
                        ),
                        subtitle: Text(_qtyText(item)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Remove item',
                          onPressed: () => service.deleteItem(item),
                        ),
                      );
                    },
                  ),
                ],
            ],
          );
        },
      ),
    );
  }
}
