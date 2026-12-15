import 'ingredient_parser.dart';

/// One deduplicated grocery entry, ready to persist as a grocery item.
class GroceryDraftItem {
  const GroceryDraftItem({
    required this.name,
    required this.aisle,
    required this.recipeIds,
    this.quantity,
    this.unit,
    this.dimension,
  });

  final String name;
  final GroceryAisle aisle;
  final Set<String> recipeIds;

  /// Summed quantity in canonical [unit], or null when no contributing
  /// ingredient line carried a quantity ("salt to taste").
  final double? quantity;
  final String? unit;
  final QuantityDimension? dimension;

  /// Human-friendly quantity, promoting g→kg and ml→l at ≥1000.
  ({double value, String unit})? get displayQuantity {
    final qty = quantity;
    final unit = this.unit;
    if (qty == null || unit == null) return null;
    if (unit == 'g' && qty >= 1000) return (value: qty / 1000, unit: 'kg');
    if (unit == 'ml' && qty >= 1000) return (value: qty / 1000, unit: 'l');
    return (value: qty, unit: unit);
  }

  String get displayLine {
    final display = displayQuantity;
    if (display == null) return name;
    final qtyText = display.value == display.value.roundToDouble()
        ? display.value.toInt().toString()
        : display.value.toStringAsFixed(1);
    if (display.unit == 'piece') return '$qtyText $name';
    return '$qtyText ${display.unit} $name';
  }
}

/// Mathematical deduplication of ingredients across recipes: parses
/// every line (see [IngredientParser]), groups by canonical name +
/// dimension (+ count unit), and sums quantities in canonical units.
class GroceryListBuilder {
  static List<GroceryDraftItem> build(
    Iterable<({String recipeId, Iterable<String> ingredientLines})>
    recipeIngredients,
  ) {
    final groups = <String, _Group>{};

    void add(String recipeId, String line) {
      final parsed = IngredientParser.parse(line);
      if (parsed.name.isEmpty) return;
      final key =
          '${parsed.name.toLowerCase()}|'
          '${parsed.dimension?.name ?? 'none'}|${parsed.unit ?? ''}';
      final group = groups[key] ??= _Group(parsed);
      group.recipeIds.add(recipeId);
      if (parsed.quantity != null) {
        group.quantity = (group.quantity ?? 0) + parsed.quantity!;
      }
    }

    for (final entry in recipeIngredients) {
      for (final line in entry.ingredientLines) {
        add(entry.recipeId, line);
      }
    }

    final items = groups.values
        .map(
          (g) => GroceryDraftItem(
            name: g.first.name,
            aisle: g.first.aisle,
            recipeIds: g.recipeIds,
            quantity: g.quantity,
            unit: g.first.unit,
            dimension: g.first.dimension,
          ),
        )
        .toList();
    items.sort((a, b) {
      final byAisle = a.aisle.index.compareTo(b.aisle.index);
      if (byAisle != 0) return byAisle;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return items;
  }
}

class _Group {
  _Group(this.first);

  final ParsedIngredientLine first;
  final Set<String> recipeIds = {};
  double? quantity;
}
