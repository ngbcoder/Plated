import 'dart:convert';
import 'dart:math' as math;

import '../../data/app_database.dart';
import 'recipe_scaler.dart';

/// A recipe reduced to the signals used for duplicate detection.
class RecipeDuplicateCandidate {
  const RecipeDuplicateCandidate({
    required this.id,
    required this.title,
    required this.ingredients,
  });

  final String id;
  final String title;
  final List<String> ingredients;

  factory RecipeDuplicateCandidate.fromRecipe(Recipe recipe) {
    return RecipeDuplicateCandidate(
      id: recipe.id,
      title: recipe.title,
      ingredients: parseIngredientLines(recipe.ingredientsJson),
    );
  }

  /// Parses a stored ingredients JSON blob. Entries are normally plain
  /// strings; maps (from richer importers) contribute their name/text.
  static List<String> parseIngredientLines(String ingredientsJson) {
    try {
      final decoded = json.decode(ingredientsJson);
      if (decoded is! List) return const [];
      return decoded.map((item) {
        if (item is String) return item;
        if (item is Map) {
          final name =
              item['name'] ??
              item['item'] ??
              item['text'] ??
              item['ingredient'];
          if (name != null) return name.toString();
        }
        return item.toString();
      }).toList();
    } catch (_) {
      return const [];
    }
  }
}

/// A pair of recipes whose combined similarity meets the duplicate
/// threshold, with the signals broken out for display in review UI.
class DuplicatePair {
  const DuplicatePair({
    required this.first,
    required this.second,
    required this.score,
    required this.titleSimilarity,
    required this.ingredientSimilarity,
  });

  final RecipeDuplicateCandidate first;
  final RecipeDuplicateCandidate second;

  /// Combined score in [0, 1]; see [FuzzyDuplicates.duplicateThreshold].
  final double score;
  final double titleSimilarity;
  final double ingredientSimilarity;

  /// Stable identity for dismissals, independent of pair orientation.
  String get key {
    final ids = [first.id, second.id]..sort();
    return ids.join('|');
  }
}

/// Fuzzy duplicate detection for recipes imported from different sources
/// (e.g. the same dish saved via Paprika import and via web clipper).
///
/// Similarity combines normalized-title Levenshtein similarity with
/// Jaccard similarity over canonical ingredient sets; pairs scoring at
/// or above [duplicateThreshold] (80%) are flagged for review. Nothing
/// is merged automatically — review is always user-driven.
class FuzzyDuplicates {
  static const double duplicateThreshold = 0.80;

  static const Map<String, String> _accentFolds = {
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'æ': 'ae',
    'ç': 'c',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ñ': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ø': 'o',
    'œ': 'oe',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'ß': 'ss',
  };

  static const Set<String> _articles = {'the', 'a', 'an'};

  static const Set<String> _ingredientStopWords = {
    'fresh',
    'finely',
    'chopped',
    'minced',
    'diced',
    'sliced',
    'grated',
    'melted',
    'softened',
    'divided',
    'optional',
    'about',
  };

  static const Set<String> _unitWords = {
    'cup',
    'cups',
    'c',
    'tbsp',
    'tablespoon',
    'tablespoons',
    'tbs',
    'tsp',
    'teaspoon',
    'teaspoons',
    'oz',
    'ounce',
    'ounces',
    'lb',
    'lbs',
    'pound',
    'pounds',
    'g',
    'gram',
    'grams',
    'kg',
    'kilogram',
    'kilograms',
    'ml',
    'l',
    'liter',
    'liters',
    'litre',
    'litres',
    'clove',
    'cloves',
    'slice',
    'slices',
    'can',
    'cans',
    'package',
    'packages',
    'pkg',
    'pkgs',
    'bunch',
    'bunches',
    'pinch',
    'pinches',
    'whole',
  };

  /// Lowercases, folds accents, strips punctuation and articles, and
  /// lightly singularizes tokens: "The Best Lemons!" -> "best lemon".
  static String normalizeTitle(String title) {
    final folded = _foldAccents(title.toLowerCase().replaceAll('&', ' and '));
    final tokens = folded
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .split(' ')
        .where((t) => t.isNotEmpty && !_articles.contains(t))
        .map(_singularize);
    return tokens.join(' ');
  }

  /// Classic Levenshtein edit distance (two-row DP).
  static int levenshteinDistance(String a, String b) {
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var previous = List<int>.generate(b.length + 1, (i) => i);
    var current = List<int>.filled(b.length + 1, 0);
    for (var i = 1; i <= a.length; i++) {
      current[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        current[j] = math.min(
          math.min(current[j - 1] + 1, previous[j] + 1),
          previous[j - 1] + cost,
        );
      }
      final swap = previous;
      previous = current;
      current = swap;
    }
    return previous[b.length];
  }

  /// Normalized Levenshtein similarity of two titles, in [0, 1].
  static double titleSimilarity(String a, String b) {
    final na = normalizeTitle(a);
    final nb = normalizeTitle(b);
    if (na.isEmpty || nb.isEmpty) return na == nb ? 1.0 : 0.0;
    if (na == nb) return 1.0;
    final maxLen = math.max(na.length, nb.length);
    return 1 - (levenshteinDistance(na, nb) / maxLen);
  }

  /// Canonical form of one ingredient line: quantity/unit stripped via
  /// [RecipeScaler.parse], accents folded, descriptor stop-words and
  /// units dropped, tokens singularized. "2 cups chopped fresh basil"
  /// -> "basil"; "1/2 tsp fine sea salt" -> "fine sea salt".
  static String canonicalIngredientName(String raw) {
    final parsed = RecipeScaler.parse(raw);
    final base = parsed.name.isNotEmpty ? parsed.name : raw;
    final folded = _foldAccents(base.toLowerCase());
    final tokens = folded
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .split(' ')
        .where((t) => t.isNotEmpty)
        .where((t) => !_unitWords.contains(t))
        .where((t) => !_ingredientStopWords.contains(t))
        .where((t) => double.tryParse(t) == null)
        .map(_singularize);
    final joined = tokens.join(' ');
    if (joined.isNotEmpty) return joined;
    // Everything was quantity/unit/descriptor: fall back to raw tokens.
    return folded.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }

  static Set<String> canonicalIngredientSet(Iterable<String> ingredients) {
    final result = <String>{};
    for (final ingredient in ingredients) {
      final canonical = canonicalIngredientName(ingredient);
      if (canonical.isNotEmpty) result.add(canonical);
    }
    return result;
  }

  /// Jaccard similarity |A∩B| / |A∪B|. Two empty sets are identical.
  static double jaccardSimilarity(Set<String> a, Set<String> b) {
    if (a.isEmpty && b.isEmpty) return 1.0;
    if (a.isEmpty || b.isEmpty) return 0.0;
    final intersection = a.intersection(b).length;
    final union = a.union(b).length;
    return union == 0 ? 1.0 : intersection / union;
  }

  /// Combined duplicate score: identical normalized titles are certain
  /// duplicates; otherwise 60% title + 40% ingredients. When either
  /// recipe has no usable ingredients, the title score alone decides.
  static double duplicateScore(
    RecipeDuplicateCandidate a,
    RecipeDuplicateCandidate b,
  ) {
    final titleSim = titleSimilarity(a.title, b.title);
    if (normalizeTitle(a.title) == normalizeTitle(b.title) &&
        normalizeTitle(a.title).isNotEmpty) {
      return 1.0;
    }
    final aSet = canonicalIngredientSet(a.ingredients);
    final bSet = canonicalIngredientSet(b.ingredients);
    if (aSet.isEmpty || bSet.isEmpty) return titleSim;
    return 0.6 * titleSim + 0.4 * jaccardSimilarity(aSet, bSet);
  }

  /// All pairs scoring at or above [duplicateThreshold], best first.
  static List<DuplicatePair> findProbableDuplicatePairs(
    Iterable<RecipeDuplicateCandidate> candidates,
  ) {
    final list = candidates.toList();
    final pairs = <DuplicatePair>[];
    for (var i = 0; i < list.length; i++) {
      for (var j = i + 1; j < list.length; j++) {
        final a = list[i];
        final b = list[j];
        if (a.id == b.id) continue;
        final score = duplicateScore(a, b);
        if (score >= duplicateThreshold) {
          pairs.add(
            DuplicatePair(
              first: a,
              second: b,
              score: score,
              titleSimilarity: titleSimilarity(a.title, b.title),
              ingredientSimilarity: jaccardSimilarity(
                canonicalIngredientSet(a.ingredients),
                canonicalIngredientSet(b.ingredients),
              ),
            ),
          );
        }
      }
    }
    pairs.sort((x, y) {
      final byScore = y.score.compareTo(x.score);
      if (byScore != 0) return byScore;
      return x.first.title.compareTo(y.first.title);
    });
    return pairs;
  }

  static String _foldAccents(String text) {
    final buffer = StringBuffer();
    for (final char in text.split('')) {
      buffer.write(_accentFolds[char] ?? char);
    }
    return buffer.toString();
  }

  static String _singularize(String token) {
    // Plain trailing-'s' strip only: an ies->y rule mangles words like
    // "cookies" (-> "cooky"), and Levenshtein absorbs the berry/berrie
    // difference where it actually applies.
    if (token.length > 3 &&
        token.endsWith('s') &&
        !token.endsWith('ss') &&
        !token.endsWith('us') &&
        !token.endsWith('is')) {
      return token.substring(0, token.length - 1);
    }
    return token;
  }
}
