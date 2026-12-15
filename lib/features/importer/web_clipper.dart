// ignore_for_file: avoid_dynamic_calls
import 'dart:convert';

import 'paprika_importer.dart';

/// Pure Dart Web Clipper for extracting Schema.org / JSON-LD Recipe data
/// and fallback microdata from HTML webpage strings.
class WebClipper {
  /// Parses HTML string content, extracts JSON-LD Recipe schema or fallback microdata,
  /// and converts it into a [PaprikaRecipe] ready for database import.
  static PaprikaRecipe? parseHtml(String htmlContent, {String? sourceUrl}) {
    // 1. Try extracting JSON-LD <script type="application/ld+json"> blocks
    final jsonLdRecipes = _extractJsonLdRecipes(
      htmlContent,
      sourceUrl: sourceUrl,
    );
    if (jsonLdRecipes.isNotEmpty) {
      return jsonLdRecipes.first;
    }

    // 2. Fallback: Microdata / OpenGraph / DOM heuristic parsing
    return _parseFallbackMicrodata(htmlContent, sourceUrl: sourceUrl);
  }

  static List<PaprikaRecipe> _extractJsonLdRecipes(
    String html, {
    String? sourceUrl,
  }) {
    final recipes = <PaprikaRecipe>[];

    // Regex to capture <script type="application/ld+json">...</script>
    final scriptRegex = RegExp(
      r'<script[^>]*type\s*=\s*["\x27]application/ld\+json["\x27][^>]*>([\s\S]*?)</script>',
      caseSensitive: false,
    );

    for (final match in scriptRegex.allMatches(html)) {
      final jsonText = match.group(1);
      if (jsonText == null || jsonText.trim().isEmpty) continue;

      try {
        final decoded = json.decode(jsonText);
        _inspectJsonLdNode(decoded, sourceUrl, recipes);
      } catch (_) {
        // Ignore malformed JSON-LD blocks
      }
    }

    return recipes;
  }

  static void _inspectJsonLdNode(
    dynamic node,
    String? sourceUrl,
    List<PaprikaRecipe> recipes,
  ) {
    if (node is Map<String, dynamic>) {
      final type = node['@type'];
      bool isRecipe = false;
      if (type is String) {
        isRecipe = type.toLowerCase() == 'recipe';
      } else if (type is List) {
        isRecipe = type.any((t) => t.toString().toLowerCase() == 'recipe');
      }

      if (isRecipe) {
        final recipe = _recipeFromJsonLdMap(node, sourceUrl);
        if (recipe != null) {
          recipes.add(recipe);
        }
      }

      // Check @graph or nested items
      if (node.containsKey('@graph') && node['@graph'] is List) {
        for (final item in node['@graph']) {
          _inspectJsonLdNode(item, sourceUrl, recipes);
        }
      }
    } else if (node is List) {
      for (final item in node) {
        _inspectJsonLdNode(item, sourceUrl, recipes);
      }
    }
  }

  static PaprikaRecipe? _recipeFromJsonLdMap(
    Map<String, dynamic> map,
    String? sourceUrl,
  ) {
    final name = (map['name'] as String?)?.trim();
    if (name == null || name.isEmpty) return null;

    final description = (map['description'] as String?)?.trim();

    // Ingredients
    final ingredientsList = <String>[];
    final ingRaw = map['recipeIngredient'] ?? map['ingredients'];
    if (ingRaw is List) {
      for (final ing in ingRaw) {
        if (ing is String && ing.trim().isNotEmpty) {
          ingredientsList.add(ing.trim());
        }
      }
    } else if (ingRaw is String) {
      ingredientsList.addAll(
        ingRaw
            .split(RegExp(r'\r?\n'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty),
      );
    }

    // Instructions
    final directionsList = <String>[];
    final instRaw = map['recipeInstructions'] ?? map['instructions'];
    _parseInstructionsNode(instRaw, directionsList);

    // Times
    final prepMinutes = parseIsoDuration(map['prepTime'] as String?);
    final cookMinutes = parseIsoDuration(map['cookTime'] as String?);
    final totalMinutes = parseIsoDuration(map['totalTime'] as String?);
    final effectiveCook = (cookMinutes > 0)
        ? cookMinutes
        : (totalMinutes > prepMinutes ? totalMinutes - prepMinutes : 0);

    // Servings (recipeYield can be int, String like "4 servings", or List)
    final servings = _parseYield(map['recipeYield'] ?? map['yield']);

    // Rating
    int rating = 0;
    final ratingNode = map['aggregateRating'];
    if (ratingNode is Map<String, dynamic>) {
      final val = ratingNode['ratingValue'];
      if (val is num) {
        rating = val.round();
      } else if (val is String) {
        rating = double.tryParse(val)?.round() ?? 0;
      }
    }

    // Image URL
    String? imageUrl;
    final imgNode = map['image'];
    if (imgNode is String) {
      imageUrl = imgNode.trim();
    } else if (imgNode is List && imgNode.isNotEmpty) {
      imageUrl = imgNode.first.toString().trim();
    } else if (imgNode is Map<String, dynamic>) {
      imageUrl = (imgNode['url'] as String?)?.trim();
    }

    // Categories
    final categories = <String>[];
    final catRaw = map['recipeCategory'] ?? map['category'];
    if (catRaw is String) {
      categories.addAll(
        catRaw.split(',').map((c) => c.trim()).where((c) => c.isNotEmpty),
      );
    } else if (catRaw is List) {
      for (final c in catRaw) {
        if (c is String) categories.add(c.trim());
      }
    }

    return PaprikaRecipe(
      name: name,
      description: description,
      ingredients: ingredientsList,
      directions: directionsList,
      prepMinutes: prepMinutes,
      cookMinutes: effectiveCook > 0 ? effectiveCook : prepMinutes,
      servings: servings,
      rating: rating,
      sourceUrl: sourceUrl ?? (map['url'] as String?),
      categories: categories,
      photoData: imageUrl, // Stored as url or photo data reference
    );
  }

  static void _parseInstructionsNode(dynamic node, List<String> out) {
    if (node is String) {
      out.addAll(
        node
            .split(RegExp(r'\r?\n'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty),
      );
    } else if (node is List) {
      for (final item in node) {
        _parseInstructionsNode(item, out);
      }
    } else if (node is Map<String, dynamic>) {
      final type = node['@type']?.toString().toLowerCase();
      if (type == 'howtostep') {
        final text = (node['text'] ?? node['name']) as String?;
        if (text != null && text.trim().isNotEmpty) {
          out.add(text.trim());
        }
      } else if (type == 'howtosection') {
        final name = node['name'] as String?;
        if (name != null && name.trim().isNotEmpty) {
          out.add('--- $name ---');
        }
        _parseInstructionsNode(node['itemListElement'], out);
      } else {
        final text = (node['text'] ?? node['name']) as String?;
        if (text != null && text.trim().isNotEmpty) {
          out.add(text.trim());
        }
      }
    }
  }

  static int parseIsoDuration(String? iso) {
    if (iso == null || iso.trim().isEmpty) return 0;
    final upper = iso.toUpperCase().trim();
    int hours = 0;
    int minutes = 0;

    final hMatch = RegExp(r'(\d+)\s*H').firstMatch(upper);
    if (hMatch != null) {
      hours = int.tryParse(hMatch.group(1)!) ?? 0;
    }

    final mMatch = RegExp(r'(\d+)\s*M').firstMatch(upper);
    if (mMatch != null) {
      minutes = int.tryParse(mMatch.group(1)!) ?? 0;
    }

    return (hours * 60) + minutes;
  }

  static int _parseYield(dynamic yieldVal) {
    if (yieldVal is int && yieldVal > 0) return yieldVal;
    if (yieldVal is num) return yieldVal.toInt();
    if (yieldVal is String) {
      final match = RegExp(r'\d+').firstMatch(yieldVal);
      if (match != null) {
        return int.tryParse(match.group(0)!) ?? 4;
      }
    } else if (yieldVal is List && yieldVal.isNotEmpty) {
      return _parseYield(yieldVal.first);
    }
    return 4;
  }

  static PaprikaRecipe? _parseFallbackMicrodata(
    String html, {
    String? sourceUrl,
  }) {
    // Basic OpenGraph / Meta fallback heuristic for pages without JSON-LD
    final titleMatch =
        RegExp(
          r'<meta[^>]*property\s*=\s*["\x27]og:title["\x27][^>]*content\s*=\s*["\x27]([^"\x27]+)["\x27]',
          caseSensitive: false,
        ).firstMatch(html) ??
        RegExp(
          r'<title[^>]*>([^<]+)</title>',
          caseSensitive: false,
        ).firstMatch(html);

    if (titleMatch == null) return null;
    final title = titleMatch.group(1)!.trim();

    final descMatch = RegExp(
      r'<meta[^>]*property\s*=\s*["\x27]og:description["\x27][^>]*content\s*=\s*["\x27]([^"\x27]+)["\x27]',
      caseSensitive: false,
    ).firstMatch(html);
    final description = descMatch?.group(1)?.trim();

    final imageMatch = RegExp(
      r'<meta[^>]*property\s*=\s*["\x27]og:image["\x27][^>]*content\s*=\s*["\x27]([^"\x27]+)["\x27]',
      caseSensitive: false,
    ).firstMatch(html);
    final imageUrl = imageMatch?.group(1)?.trim();

    return PaprikaRecipe(
      name: title,
      description: description,
      ingredients: const ['See website instructions for ingredient list.'],
      directions: const [
        'Please view the original recipe webpage for full step-by-step instructions.',
      ],
      sourceUrl: sourceUrl,
      photoData: imageUrl,
    );
  }
}
