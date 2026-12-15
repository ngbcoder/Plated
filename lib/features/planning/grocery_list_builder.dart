import '../recipe_box/recipe_scaler.dart';
import 'ingredient_parser.dart';

/// Formats a canonical quantity (g/ml/count unit) for humans:
/// 29.57 ml → "2 tbsp", 473.18 ml → "2 cups", 453.59 g → "1 lb",
/// falling back to rounded canonical units (500 g, 250 ml).
String formatGroceryQuantity(double quantity, String unit) {
  String? nice(double value) {
    final nearest = (value * 4).round() / 4;
    if (nearest <= 0) return null;
    return (value - nearest).abs() < 0.03
        ? ParsedIngredient.formatFraction(nearest)
        : null;
  }

  String rounded(double value) {
    if (value >= 100) return value.round().toString();
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(1);
  }

  switch (unit) {
    case 'ml':
      if (quantity >= 1000) {
        return '${ParsedIngredient.formatFraction(quantity / 1000)} l';
      }
      final cups = nice(quantity / 236.588236);
      if (cups != null && quantity >= 118) {
        return '$cups ${cups == '1' ? 'cup' : 'cups'}';
      }
      final tbspValue = quantity / 14.7867648;
      final tbsp = tbspValue <= 16 ? nice(tbspValue) : null;
      if (tbsp != null) return '$tbsp tbsp';
      final tspValue = quantity / 4.92892159;
      final tsp = tspValue <= 24 ? nice(tspValue) : null;
      if (tsp != null) return '$tsp tsp';
      return '${rounded(quantity)} ml';
    case 'g':
      if (quantity >= 1000) {
        return '${ParsedIngredient.formatFraction(quantity / 1000)} kg';
      }
      final lbValue = quantity / 453.59237;
      final lb = lbValue <= 10 ? nice(lbValue) : null;
      if (lb != null) return '$lb lb';
      final ozValue = quantity / 28.349523125;
      final oz = ozValue <= 32 ? nice(ozValue) : null;
      if (oz != null) return '$oz oz';
      return '${rounded(quantity)} g';
    case 'piece':
    case '':
      return ParsedIngredient.formatFraction(quantity);
    default:
      return '${ParsedIngredient.formatFraction(quantity)} $unit';
  }
}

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
    final qty = quantity;
    final unit = this.unit;
    if (qty == null || unit == null) return name;
    return '${formatGroceryQuantity(qty, unit)} $name';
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
