// ignore_for_file: avoid_dynamic_calls
import 'dart:convert';

import '../recipe_box/recipe_sections.dart';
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

  static const _namedEntities = {
    'amp': '&',
    'lt': '<',
    'gt': '>',
    'quot': '"',
    'apos': "'",
    'nbsp': ' ',
    'lsquo': '‘',
    'rsquo': '’',
    'ldquo': '“',
    'rdquo': '”',
    'hellip': '…',
    'mdash': '—',
    'ndash': '–',
    'deg': '°',
    'frac12': '½',
    'frac14': '¼',
    'frac34': '¾',
    'frac13': '⅓',
    'frac23': '⅔',
    'times': '×',
    'divide': '÷',
    'plusmn': '±',
    'middot': '·',
    'bull': '•',
    'micro': 'µ',
    'copy': '©',
    'reg': '®',
    'trade': '™',
  };

  /// Strips HTML tags, decodes HTML entities (numeric, hex, and common
  /// named ones — `&amp;` last so `&amp;lt;` stays literal), and
  /// collapses whitespace to single spaces.
  static String _cleanText(String text) {
    var cleaned = text
        .replaceAll(RegExp(r'<\s*br\s*/?\s*>', caseSensitive: false), ' ')
        .replaceAll(
          RegExp(r'</\s*(?:p|li|div|h[1-6])\s*>', caseSensitive: false),
          ' ',
        )
        .replaceAll(RegExp(r'<[^>]+>'), '');

    String charFor(int? code, String fallback) =>
        (code != null && code >= 0 && code <= 0x10FFFF)
        ? String.fromCharCode(code)
        : fallback;
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'&#(\d+);'),
      (match) => charFor(int.tryParse(match.group(1)!), match.group(0)!),
    );
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'&#x([0-9a-fA-F]+);'),
      (match) =>
          charFor(int.tryParse(match.group(1)!, radix: 16), match.group(0)!),
    );
    _namedEntities.forEach((name, value) {
      if (name != 'amp') {
        cleaned = cleaned.replaceAll('&$name;', value);
      }
    });
    cleaned = cleaned.replaceAll('&amp;', '&');

    return cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Cleans one instruction line, canonicalising any embedded section
  /// heading (`## …` or legacy `--- … ---`). Returns null for bare
  /// separator lines and empty results.
  static String? _cleanInstructionLine(String line) {
    final cleaned = _cleanText(line);
    if (cleaned.isEmpty) return null;
    return canonicalInstructionLine(cleaned);
  }

  static PaprikaRecipe? _recipeFromJsonLdMap(
    Map<String, dynamic> map,
    String? sourceUrl,
  ) {
    final rawName = (map['name'] as String?)?.trim();
    if (rawName == null || rawName.isEmpty) return null;
    final name = _cleanText(rawName);

    final rawDesc = (map['description'] as String?)?.trim();
    final description = rawDesc != null ? _cleanText(rawDesc) : null;

    // Ingredients
    final ingredientsList = <String>[];
    final ingRaw = map['recipeIngredient'] ?? map['ingredients'];
    if (ingRaw is List) {
      for (final ing in ingRaw) {
        if (ing is String && ing.trim().isNotEmpty) {
          ingredientsList.add(_cleanText(ing));
        }
      }
    } else if (ingRaw is String) {
      ingredientsList.addAll(
        ingRaw
            .split(RegExp(r'\r?\n'))
            .map((s) => _cleanText(s))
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

    // Image URL (string, list, or ImageObject), resolved against the
    // page URL so relative and protocol-relative URLs download too.
    final imageUrl = resolveImageUrl(
      imageUrlFromNode(map['image']),
      sourceUrl ?? map['url'] as String?,
    );

    // Categories
    final categories = <String>[];
    final catRaw = map['recipeCategory'] ?? map['category'];
    if (catRaw is String) {
      categories.addAll(
        catRaw.split(',').map((c) => _cleanText(c)).where((c) => c.isNotEmpty),
      );
    } else if (catRaw is List) {
      for (final c in catRaw) {
        if (c is String) categories.add(_cleanText(c));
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
      photoData: imageUrl,
    );
  }

  static void _parseInstructionsNode(dynamic node, List<String> out) {
    if (node is String) {
      // Block-level breaks become line breaks before per-line cleaning,
      // so `<p>`/`<br>`-separated steps stay separate lines.
      final withBreaks = node
          .replaceAll(RegExp(r'<\s*br\s*/?\s*>', caseSensitive: false), '\n')
          .replaceAll(
            RegExp(r'</\s*(?:p|li|div|h[1-6])\s*>', caseSensitive: false),
            '\n',
          );
      out.addAll(
        withBreaks
            .split(RegExp(r'\r?\n'))
            .map(_cleanInstructionLine)
            .whereType<String>(),
      );
    } else if (node is List) {
      for (final item in node) {
        _parseInstructionsNode(item, out);
      }
    } else if (node is Map<String, dynamic>) {
      final types = _typeNames(node['@type']);
      if (types.contains('howtosection')) {
        // Section headings are context for the steps that follow, not
        // steps themselves: store them as `## Heading` lines, which the
        // detail view renders as headings and Cook Mode attaches to
        // its steps instead of narrating them as actions.
        final name = (node['name'] ?? node['text']) as String?;
        if (name != null && name.trim().isNotEmpty) {
          final cleaned = _cleanText(name);
          if (cleaned.isNotEmpty) {
            out.add(formatSectionHeading(cleaned));
          }
        }
        _parseInstructionsNode(node['itemListElement'], out);
      } else if (types.contains('howtostep') ||
          types.contains('howtodirection')) {
        final text = (node['text'] ?? node['name']) as String?;
        if (text != null && text.trim().isNotEmpty) {
          final cleaned = _cleanInstructionLine(text);
          if (cleaned != null) out.add(cleaned);
        }
        // Steps that nest their sub-steps instead of carrying text.
        if (node['itemListElement'] != null) {
          _parseInstructionsNode(node['itemListElement'], out);
        }
      } else {
        final text = (node['text'] ?? node['name']) as String?;
        if (text != null && text.trim().isNotEmpty) {
          final cleaned = _cleanInstructionLine(text);
          if (cleaned != null) out.add(cleaned);
        } else if (node['itemListElement'] != null) {
          _parseInstructionsNode(node['itemListElement'], out);
        }
      }
    }
  }

  /// First usable URL from a schema.org `image` node: a string, a list
  /// of strings/ImageObjects, or an ImageObject map (`url`/`contentUrl`).
  static String? imageUrlFromNode(dynamic node) {
    if (node is String) {
      final trimmed = node.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    if (node is List) {
      for (final item in node) {
        final url = imageUrlFromNode(item);
        if (url != null) return url;
      }
      return null;
    }
    if (node is Map) {
      final url = node['url'] ?? node['contentUrl'] ?? node['href'];
      return url is String ? imageUrlFromNode(url) : null;
    }
    return null;
  }

  /// Resolves [image] against [baseUrl] (the recipe page URL). Absolute
  /// URLs pass through; relative and protocol-relative (`//cdn/…`) URLs
  /// are resolved; unresolvable values pass through unchanged.
  static String? resolveImageUrl(String? image, String? baseUrl) {
    if (image == null || image.trim().isEmpty) return null;
    final trimmed = image.trim();
    final parsed = Uri.tryParse(trimmed);
    if (parsed != null && parsed.hasScheme) return trimmed;
    final base = baseUrl != null ? Uri.tryParse(baseUrl) : null;
    if (base != null && base.hasScheme && base.hasAuthority) {
      return base.resolve(trimmed).toString();
    }
    return trimmed;
  }

  /// Lower-cased `@type` names: schema.org allows a string or a list.
  static Set<String> _typeNames(dynamic type) {
    if (type is String) return {type.toLowerCase()};
    if (type is List) {
      return type.map((t) => t.toString().toLowerCase()).toSet();
    }
    return const {};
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
    final title = _cleanText(titleMatch.group(1)!);

    final descMatch = RegExp(
      r'<meta[^>]*property\s*=\s*["\x27]og:description["\x27][^>]*content\s*=\s*["\x27]([^"\x27]+)["\x27]',
      caseSensitive: false,
    ).firstMatch(html);
    final description = descMatch?.group(1) != null
        ? _cleanText(descMatch!.group(1)!)
        : null;

    final imageMatch = RegExp(
      r'<meta[^>]*property\s*=\s*["\x27]og:image["\x27][^>]*content\s*=\s*["\x27]([^"\x27]+)["\x27]',
      caseSensitive: false,
    ).firstMatch(html);
    final imageUrl = resolveImageUrl(imageMatch?.group(1)?.trim(), sourceUrl);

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
