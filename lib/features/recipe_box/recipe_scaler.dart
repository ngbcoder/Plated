library;

/// Plain Dart utility for parsing ingredient quantities and dynamically
/// scaling ingredient amounts by serving count ratio.

class ParsedIngredient {
  final double? quantity;
  final String? unit;
  final String name;
  final String rawText;

  const ParsedIngredient({
    this.quantity,
    this.unit,
    required this.name,
    required this.rawText,
  });

  /// Formats the ingredient line for display scaled by ratio [scale].
  String formatScaled(double scale) {
    if (quantity == null || scale <= 0) return rawText;

    final scaledQty = quantity! * scale;
    final qtyStr = formatFraction(scaledQty);

    if (unit != null && unit!.isNotEmpty) {
      return '$qtyStr $unit $name';
    }
    return '$qtyStr $name';
  }

  /// Converts a decimal quantity into a human-readable fraction or mixed number string.
  static String formatFraction(double value) {
    if (value <= 0) return '0';

    final whole = value.floor();
    final remainder = value - whole;

    // Close to whole number
    if (remainder < 0.04) return whole > 0 ? '$whole' : '0';
    if (remainder > 0.96) return '${whole + 1}';

    String fraction;
    if ((remainder - 0.5).abs() < 0.04) {
      fraction = '½';
    } else if ((remainder - 0.25).abs() < 0.03) {
      fraction = '¼';
    } else if ((remainder - 0.75).abs() < 0.03) {
      fraction = '¾';
    } else if ((remainder - 0.125).abs() < 0.03) {
      fraction = '⅛';
    } else if ((remainder - 0.375).abs() < 0.03) {
      fraction = '⅜';
    } else if ((remainder - 0.625).abs() < 0.03) {
      fraction = '⅝';
    } else if ((remainder - 0.875).abs() < 0.03) {
      fraction = '⅞';
    } else if ((remainder - 0.333).abs() < 0.04) {
      fraction = '⅓';
    } else if ((remainder - 0.666).abs() < 0.04) {
      fraction = '⅔';
    } else {
      // Decimal fallback rounded to 1 decimal place
      final rounded = value.toStringAsFixed(1);
      return rounded.endsWith('.0')
          ? rounded.substring(0, rounded.length - 2)
          : rounded;
    }

    if (whole == 0) return fraction;
    return '$whole $fraction';
  }
}

class RecipeScaler {
  /// Parses an ingredient string into quantity, unit, and item name.
  static ParsedIngredient parse(String rawText) {
    final text = rawText.trim();
    if (text.isEmpty) {
      return const ParsedIngredient(name: '', rawText: '');
    }

    // Common unicode fractions map
    final unicodeFractions = {
      '½': 0.5,
      '¼': 0.25,
      '¾': 0.75,
      '⅓': 0.333,
      '⅔': 0.666,
      '⅛': 0.125,
      '⅜': 0.375,
      '⅝': 0.625,
      '⅞': 0.875,
    };

    String normalized = text;
    for (final entry in unicodeFractions.entries) {
      normalized = normalized.replaceAll(entry.key, ' ${entry.value} ');
    }

    // Match leading numbers/fractions e.g. "3 1/4", "3.25", "1/2", "3"
    final qtyMatch = RegExp(
      r'^\s*(?:(\d+)\s+)?(?:(\d+)/(\d+)|(\d+(?:\.\d+)?))\s*',
    ).firstMatch(normalized);

    if (qtyMatch == null) {
      return ParsedIngredient(name: text, rawText: text);
    }

    final wholeStr = qtyMatch.group(1);
    final numStr = qtyMatch.group(2);
    final denStr = qtyMatch.group(3);
    final decStr = qtyMatch.group(4);

    double qty = 0;
    if (wholeStr != null) {
      qty += double.tryParse(wholeStr) ?? 0;
    }

    if (numStr != null && denStr != null) {
      final num = double.tryParse(numStr) ?? 0;
      final den = double.tryParse(denStr) ?? 1;
      if (den != 0) qty += num / den;
    } else if (decStr != null) {
      qty += double.tryParse(decStr) ?? 0;
    }

    if (qty <= 0) {
      return ParsedIngredient(name: text, rawText: text);
    }

    final matchedLength = qtyMatch.group(0)!.length;
    final remainderText = normalized.substring(matchedLength).trim();

    // Known common culinary units
    final unitRegex = RegExp(
      r'^(cups?|c\.|tablespoons?|tbsp\.?|tbs\.?|teaspoons?|tsp\.?|ounces?|oz\.?|pounds?|lbs?\.?|grams?|g\.?|kilograms?|kg\.?|milliliters?|ml\.?|liters?|l\.?|pinch(?:es)?|cloves?|slices?|cans?|packages?|pkgs?\.?|bunches?)\b',
      caseSensitive: false,
    );

    final unitMatch = unitRegex.firstMatch(remainderText);
    String? unit;
    String name = remainderText;

    if (unitMatch != null) {
      unit = unitMatch.group(1);
      name = remainderText.substring(unitMatch.group(0)!.length).trim();
    }

    return ParsedIngredient(
      quantity: qty,
      unit: unit,
      name: name,
      rawText: text,
    );
  }
}
