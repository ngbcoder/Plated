import '../recipe_box/recipe_scaler.dart';

/// Supermarket aisles used to group the grocery list.
enum GroceryAisle {
  produce('Produce'),
  dairy('Dairy'),
  baking('Baking'),
  meat('Meat'),
  cannedGoods('Canned Goods'),
  other('Other');

  const GroceryAisle(this.label);

  final String label;
}

enum QuantityDimension { mass, volume, count }

/// A quantity converted to its canonical unit (grams / milliliters /
/// a count unit such as clove or can).
class NormalizedQuantity {
  const NormalizedQuantity({
    required this.value,
    required this.unit,
    required this.dimension,
  });

  final double value;
  final String unit;
  final QuantityDimension dimension;
}

/// One parsed ingredient line: quantity + normalized unit + name + aisle.
class ParsedIngredientLine {
  const ParsedIngredientLine({
    required this.rawText,
    required this.name,
    required this.aisle,
    this.quantity,
    this.unit,
    this.dimension,
  });

  final String rawText;
  final String name;
  final GroceryAisle aisle;

  /// Quantity in [unit] (canonical), or null when the line has none
  /// ("salt to taste").
  final double? quantity;
  final String? unit;
  final QuantityDimension? dimension;

  bool get hasQuantity => quantity != null && unit != null;

  /// Display form with the normalized quantity, e.g. "238 ml flour".
  String get displayLine {
    if (!hasQuantity) return name;
    final qty = ParsedIngredient.formatFraction(quantity!);
    if (unit == 'piece') return '$qty $name';
    return '$qty $unit $name';
  }
}

/// Natural-language ingredient tokenizer with unit normalization to
/// canonical metric units (mass → grams, volume → milliliters) and
/// supermarket aisle classification. Built on [RecipeScaler.parse] for
/// the quantity/unit/name split.
class IngredientParser {
  static final RegExp _articlePattern = RegExp(
    r'^(?:a|an)\s+'
    r'(cups?|tablespoons?|tbsp\.?|teaspoons?|tsp\.?|ounces?|oz\.?|pounds?|lbs?\.?|grams?|g\.?|kilograms?|kg\.?|milliliters?|ml\.?|liters?|litres?|l\.?|pinch(?:es)?|cloves?|slices?|cans?|packages?|pkgs?\.?|bunch(?:es)?)\s+(?:of\s+)?(.+)$',
    caseSensitive: false,
  );

  /// raw unit (lowercase, no trailing period) →
  /// (canonical unit, dimension, factor to canonical).
  static const Map<String, (String, QuantityDimension, double)> _unitTable = {
    'g': ('g', QuantityDimension.mass, 1),
    'gram': ('g', QuantityDimension.mass, 1),
    'grams': ('g', QuantityDimension.mass, 1),
    'kg': ('g', QuantityDimension.mass, 1000),
    'kilogram': ('g', QuantityDimension.mass, 1000),
    'kilograms': ('g', QuantityDimension.mass, 1000),
    'mg': ('g', QuantityDimension.mass, 0.001),
    'oz': ('g', QuantityDimension.mass, 28.349523125),
    'ounce': ('g', QuantityDimension.mass, 28.349523125),
    'ounces': ('g', QuantityDimension.mass, 28.349523125),
    'lb': ('g', QuantityDimension.mass, 453.59237),
    'lbs': ('g', QuantityDimension.mass, 453.59237),
    'pound': ('g', QuantityDimension.mass, 453.59237),
    'pounds': ('g', QuantityDimension.mass, 453.59237),
    'ml': ('ml', QuantityDimension.volume, 1),
    'milliliter': ('ml', QuantityDimension.volume, 1),
    'milliliters': ('ml', QuantityDimension.volume, 1),
    'millilitre': ('ml', QuantityDimension.volume, 1),
    'millilitres': ('ml', QuantityDimension.volume, 1),
    'l': ('ml', QuantityDimension.volume, 1000),
    'liter': ('ml', QuantityDimension.volume, 1000),
    'liters': ('ml', QuantityDimension.volume, 1000),
    'litre': ('ml', QuantityDimension.volume, 1000),
    'litres': ('ml', QuantityDimension.volume, 1000),
    'tsp': ('ml', QuantityDimension.volume, 4.92892159),
    'teaspoon': ('ml', QuantityDimension.volume, 4.92892159),
    'teaspoons': ('ml', QuantityDimension.volume, 4.92892159),
    'tbsp': ('ml', QuantityDimension.volume, 14.7867648),
    'tbs': ('ml', QuantityDimension.volume, 14.7867648),
    'tablespoon': ('ml', QuantityDimension.volume, 14.7867648),
    'tablespoons': ('ml', QuantityDimension.volume, 14.7867648),
    'cup': ('ml', QuantityDimension.volume, 236.588236),
    'cups': ('ml', QuantityDimension.volume, 236.588236),
    'c': ('ml', QuantityDimension.volume, 236.588236),
    'clove': ('clove', QuantityDimension.count, 1),
    'cloves': ('clove', QuantityDimension.count, 1),
    'slice': ('slice', QuantityDimension.count, 1),
    'slices': ('slice', QuantityDimension.count, 1),
    'can': ('can', QuantityDimension.count, 1),
    'cans': ('can', QuantityDimension.count, 1),
    'package': ('package', QuantityDimension.count, 1),
    'packages': ('package', QuantityDimension.count, 1),
    'pkg': ('package', QuantityDimension.count, 1),
    'pkgs': ('package', QuantityDimension.count, 1),
    'bunch': ('bunch', QuantityDimension.count, 1),
    'bunches': ('bunch', QuantityDimension.count, 1),
    'pinch': ('pinch', QuantityDimension.count, 1),
    'pinches': ('pinch', QuantityDimension.count, 1),
    'piece': ('piece', QuantityDimension.count, 1),
    'pieces': ('piece', QuantityDimension.count, 1),
  };

  static ParsedIngredientLine parse(String rawText) {
    final raw = rawText.trim();
    if (raw.isEmpty) {
      return ParsedIngredientLine(
        rawText: raw,
        name: '',
        aisle: GroceryAisle.other,
      );
    }

    double? quantity;
    String? rawUnit;
    String name;

    final parsed = RecipeScaler.parse(raw);
    if (parsed.quantity != null) {
      quantity = parsed.quantity;
      rawUnit = parsed.unit;
      name = parsed.name;
    } else {
      final article = _articlePattern.firstMatch(raw);
      if (article != null) {
        quantity = 1;
        rawUnit = article.group(1);
        name = article.group(2)!;
      } else {
        name = parsed.name.isNotEmpty ? parsed.name : raw;
      }
    }

    name = _cleanName(name);
    final normalized = quantity == null
        ? null
        : normalizeQuantity(quantity, rawUnit);

    return ParsedIngredientLine(
      rawText: raw,
      name: name,
      // A consumed "can" unit was removed from the name; it still
      // signals the canned-goods aisle (e.g. "1 can diced tomatoes").
      aisle: normalized?.unit == 'can'
          ? GroceryAisle.cannedGoods
          : classifyAisle(name),
      quantity: normalized?.value,
      unit: normalized?.unit,
      dimension: normalized?.dimension,
    );
  }

  /// Converts [quantity] in [rawUnit] (any common synonym) to its
  /// canonical unit. A missing unit is a count of pieces.
  static NormalizedQuantity normalizeQuantity(
    double quantity,
    String? rawUnit,
  ) {
    if (rawUnit == null || rawUnit.trim().isEmpty) {
      return NormalizedQuantity(
        value: quantity,
        unit: 'piece',
        dimension: QuantityDimension.count,
      );
    }
    final key = rawUnit.trim().toLowerCase().replaceAll('.', '');
    final entry = _unitTable[key];
    if (entry == null) {
      return NormalizedQuantity(
        value: quantity,
        unit: key,
        dimension: QuantityDimension.count,
      );
    }
    final (canonicalUnit, dimension, factor) = entry;
    return NormalizedQuantity(
      value: quantity * factor,
      unit: canonicalUnit,
      dimension: dimension,
    );
  }

  static const Set<String> _leadingDescriptors = {
    'grated',
    'shredded',
    'chopped',
    'fresh',
    'minced',
    'diced',
    'sliced',
    'finely',
    'roughly',
    'crushed',
    'melted',
    'softened',
    'packed',
  };

  /// Removes parentheticals, cuts trailing prep phrases after the first
  /// comma, strips a leading "of", and drops leading descriptor words
  /// ("grated cheese" -> "cheese") so grocery grouping merges variants.
  static String _cleanName(String name) {
    var result = name.replaceAll(RegExp(r'\([^)]*\)'), ' ');
    final comma = result.indexOf(',');
    if (comma >= 0) result = result.substring(0, comma);
    result = result.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (result.toLowerCase().startsWith('of ')) {
      result = result.substring(3).trim();
    }
    final tokens = result.split(' ');
    while (tokens.length > 1 &&
        _leadingDescriptors.contains(tokens.first.toLowerCase())) {
      tokens.removeAt(0);
    }
    return tokens.join(' ');
  }

  static const Set<String> _meatKeywords = {
    'chicken',
    'beef',
    'pork',
    'bacon',
    'sausage',
    'turkey',
    'ham',
    'lamb',
    'veal',
    'mince',
    'steak',
    'ribs',
    'rib',
    'brisket',
    'pepperoni',
    'salami',
    'prosciutto',
    'chorizo',
    'salmon',
    'tuna',
    'shrimp',
    'crab',
    'cod',
    'tilapia',
    'anchovy',
    'anchovies',
    'fish',
    'ground',
  };

  static const Set<String> _dairyKeywords = {
    'milk',
    'cheese',
    'butter',
    'yogurt',
    'yoghurt',
    'cream',
    'egg',
    'eggs',
    'buttermilk',
    'mozzarella',
    'cheddar',
    'parmesan',
    'feta',
    'ricotta',
    'ghee',
    'provolone',
    'brie',
    'sour',
    'custard',
  };

  static const Set<String> _bakingKeywords = {
    'flour',
    'sugar',
    'yeast',
    'vanilla',
    'cocoa',
    'chocolate',
    'oats',
    'oatmeal',
    'cinnamon',
    'nutmeg',
    'honey',
    'syrup',
    'cornmeal',
    'breadcrumb',
    'breadcrumbs',
    'sprinkle',
    'sprinkles',
    'baking',
    'soda',
    'powder',
    'almond',
    'walnut',
    'pecan',
    'peanut',
    'hazelnut',
  };

  static const Set<String> _produceKeywords = {
    'apple',
    'banana',
    'orange',
    'lemon',
    'lime',
    'tomato',
    'potato',
    'onion',
    'garlic',
    'carrot',
    'celery',
    'lettuce',
    'spinach',
    'kale',
    'cabbage',
    'broccoli',
    'cauliflower',
    'cucumber',
    'zucchini',
    'pepper',
    'peppers',
    'mushroom',
    'mushrooms',
    'berry',
    'berries',
    'strawberry',
    'strawberries',
    'blueberry',
    'blueberries',
    'raspberry',
    'raspberries',
    'grape',
    'grapes',
    'mango',
    'peach',
    'pear',
    'melon',
    'squash',
    'corn',
    'cilantro',
    'parsley',
    'basil',
    'mint',
    'rosemary',
    'thyme',
    'ginger',
    'avocado',
    'leek',
    'scallion',
    'shallot',
    'radish',
    'turnip',
    'beet',
    'artichoke',
    'asparagus',
    'eggplant',
    'arugula',
  };

  static const List<String> _cannedPhrases = [
    'canned',
    'tomato paste',
    'tomato sauce',
    'chicken broth',
    'chicken stock',
    'beef broth',
    'beef stock',
    'vegetable broth',
    'vegetable stock',
    'coconut milk',
    'evaporated milk',
    'condensed milk',
    'beans',
    'chickpeas',
    'lentils',
  ];

  /// Classifies an ingredient name into its supermarket aisle.
  /// Canned phrases win first (e.g. "coconut milk" is not dairy), then
  /// meat, dairy, baking, and produce keyword sets.
  static GroceryAisle classifyAisle(String name) {
    final lower = name.toLowerCase();
    for (final phrase in _cannedPhrases) {
      if (lower.contains(phrase)) return GroceryAisle.cannedGoods;
    }
    final tokens = lower
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .split(' ')
        .where((t) => t.isNotEmpty)
        .toSet();
    bool hits(Set<String> keywords) => tokens.any(keywords.contains);

    if (hits(_meatKeywords)) return GroceryAisle.meat;
    if (hits(_dairyKeywords)) return GroceryAisle.dairy;
    if (hits(_bakingKeywords)) return GroceryAisle.baking;
    if (hits(_produceKeywords)) return GroceryAisle.produce;
    return GroceryAisle.other;
  }
}
