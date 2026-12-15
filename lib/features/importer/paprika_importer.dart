import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../data/app_database.dart';
import '../../data/tables.dart';

/// Parsed recipe data extracted from Paprika format.
class PaprikaRecipe {
  final String? uid;
  final String? hash;
  final String name;
  final String? description;
  final List<String> ingredients;
  final List<String> directions;
  final String? notes;
  final String? nutritionalInfo;
  final int prepMinutes;
  final int cookMinutes;
  final int servings;
  final int rating;
  final bool isFavorite;
  final String? source;
  final String? sourceUrl;
  final List<String> categories;
  final String? photoData;

  const PaprikaRecipe({
    this.uid,
    this.hash,
    required this.name,
    this.description,
    required this.ingredients,
    required this.directions,
    this.notes,
    this.nutritionalInfo,
    this.prepMinutes = 0,
    this.cookMinutes = 0,
    this.servings = 4,
    this.rating = 0,
    this.isFavorite = false,
    this.source,
    this.sourceUrl,
    this.categories = const [],
    this.photoData,
  });
}

/// Result of an import run.
class ImportResult {
  final int total;
  final int imported;
  final int skipped;
  final List<String> errors;

  const ImportResult({
    required this.total,
    required this.imported,
    required this.skipped,
    required this.errors,
  });
}

class PaprikaImporter {
  static const _uuid = Uuid();

  /// Parse binary bytes of a `.paprikarecipes` (ZIP) or `.paprikarecipe` (GZip or raw JSON) file.
  List<PaprikaRecipe> parseFileBytes(List<int> bytes, String fileName) {
    final lowerName = fileName.toLowerCase();
    if (lowerName.endsWith('.paprikarecipes') || _isZip(bytes)) {
      return parseZipArchive(bytes);
    } else {
      final recipe = parseSingleRecipeBytes(bytes);
      return recipe != null ? [recipe] : [];
    }
  }

  bool _isZip(List<int> bytes) {
    if (bytes.length < 4) return false;
    // PK Zip header check (0x50, 0x4B, 0x03, 0x04)
    return bytes[0] == 0x50 && bytes[1] == 0x4B;
  }

  List<PaprikaRecipe> parseZipArchive(List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final recipes = <PaprikaRecipe>[];

    for (final file in archive.files) {
      if (file.isFile) {
        final content = file.content as List<int>;
        final recipe = parseSingleRecipeBytes(content);
        if (recipe != null) {
          recipes.add(recipe);
        }
      }
    }

    return recipes;
  }

  PaprikaRecipe? parseSingleRecipeBytes(List<int> bytes) {
    try {
      List<int> decompressed;
      if (bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
        // GZip magic bytes
        decompressed = GZipDecoder().decodeBytes(bytes);
      } else if (_isZip(bytes)) {
        final recipes = parseZipArchive(bytes);
        return recipes.isNotEmpty ? recipes.first : null;
      } else {
        decompressed = bytes;
      }

      final jsonString = utf8.decode(decompressed);
      final jsonMap = json.decode(jsonString) as Map<String, dynamic>;
      return parseSingleRecipeJson(jsonMap);
    } catch (_) {
      return null;
    }
  }

  PaprikaRecipe parseSingleRecipeJson(Map<String, dynamic> jsonMap) {
    final name = (jsonMap['name'] as String?)?.trim() ?? 'Untitled Recipe';
    final description = (jsonMap['description'] as String?)?.trim();
    final notes = (jsonMap['notes'] as String?)?.trim();
    final nutritionalInfo = (jsonMap['nutritional_info'] as String?)?.trim();

    final ingredientsRaw = jsonMap['ingredients'] as String?;
    final ingredients = parseLines(ingredientsRaw);

    final directionsRaw = jsonMap['directions'] as String?;
    final directions = parseLines(directionsRaw);

    final prepMinutes = parseTimeMinutes(
      jsonMap['prep_minutes'],
      jsonMap['prep_time'] as String?,
    );
    final cookMinutes = parseTimeMinutes(
      jsonMap['cook_minutes'],
      jsonMap['cook_time'] as String?,
    );
    final servings = parseServings(
      jsonMap['servings'],
      jsonMap['servings_min'],
      jsonMap['servings_max'],
    );

    final ratingVal = jsonMap['rating'];
    final rating = (ratingVal is int)
        ? ratingVal
        : int.tryParse(ratingVal?.toString() ?? '') ?? 0;

    final onFavorites = jsonMap['on_favorites'];
    final isFavorite = onFavorites == 1 || onFavorites == true;

    final categoriesRaw = jsonMap['categories'];
    final categories = <String>[];
    if (categoriesRaw is List) {
      for (final cat in categoriesRaw) {
        if (cat is String && cat.trim().isNotEmpty) {
          categories.add(cat.trim());
        }
      }
    }

    // Check for primary base64 photo data
    final photoData =
        jsonMap['photo_data'] as String? ?? jsonMap['photo_large'] as String?;

    return PaprikaRecipe(
      uid: jsonMap['uid'] as String?,
      hash: jsonMap['hash'] as String?,
      name: name,
      description: description,
      ingredients: ingredients,
      directions: directions,
      notes: notes,
      nutritionalInfo: nutritionalInfo,
      prepMinutes: prepMinutes,
      cookMinutes: cookMinutes,
      servings: servings,
      rating: rating,
      isFavorite: isFavorite,
      source: (jsonMap['source'] as String?)?.trim(),
      sourceUrl: (jsonMap['source_url'] as String?)?.trim(),
      categories: categories,
      photoData: photoData,
    );
  }

  List<String> parseLines(String? text) {
    if (text == null || text.trim().isEmpty) return const [];
    return text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
  }

  int parseTimeMinutes(dynamic minutesVal, String? timeStr) {
    if (minutesVal is int && minutesVal > 0) {
      return minutesVal;
    }
    if (minutesVal is String) {
      final parsed = int.tryParse(minutesVal);
      if (parsed != null && parsed > 0) return parsed;
    }
    if (timeStr == null || timeStr.trim().isEmpty) return 0;

    return parseHumanDuration(timeStr);
  }

  int parseHumanDuration(String timeStr) {
    final str = timeStr.toLowerCase().trim();
    int totalMinutes = 0;

    // Match hours e.g. "1 hour", "2 hrs", "1h"
    final hourMatch = RegExp(r'(\d+)\s*(?:hours?|hrs?|h)').firstMatch(str);
    if (hourMatch != null) {
      totalMinutes += (int.tryParse(hourMatch.group(1)!) ?? 0) * 60;
    }

    // Match minutes e.g. "20 mins", "15 minutes", "30m"
    final minMatch = RegExp(r'(\d+)\s*(?:minutes?|mins?|m)').firstMatch(str);
    if (minMatch != null) {
      totalMinutes += int.tryParse(minMatch.group(1)!) ?? 0;
    }

    if (totalMinutes == 0) {
      // Direct number fallback
      final numOnly = RegExp(r'^\d+$').firstMatch(str);
      if (numOnly != null) {
        totalMinutes = int.tryParse(numOnly.group(0)!) ?? 0;
      }
    }

    return totalMinutes;
  }

  int parseServings(
    dynamic servingsVal,
    dynamic servingsMin,
    dynamic servingsMax,
  ) {
    if (servingsVal is int && servingsVal > 0) return servingsVal;
    if (servingsMin is int && servingsMin > 0) return servingsMin;
    if (servingsMax is int && servingsMax > 0) return servingsMax;

    if (servingsVal is String && servingsVal.trim().isNotEmpty) {
      final match = RegExp(r'\d+').firstMatch(servingsVal);
      if (match != null) {
        final parsed = int.tryParse(match.group(0)!);
        if (parsed != null && parsed > 0) return parsed;
      }
    }

    return 4;
  }

  /// Saves imported Paprika recipes into the SQLite database.
  Future<ImportResult> importToDatabase({
    required AppDatabase db,
    required String householdId,
    required List<PaprikaRecipe> paprikaRecipes,
  }) async {
    int imported = 0;
    int skipped = 0;
    final errors = <String>[];
    final timestamp = nowMs();

    // Map existing cookbooks for category matching
    final existingCookbooks = await db.cookbookDao
        .watchCookbooks(householdId)
        .first;
    final cookbookMap = <String, String>{
      for (final cb in existingCookbooks) cb.name.toLowerCase(): cb.id,
    };

    Directory? photosDir;
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      photosDir = Directory('${docsDir.path}/recipe_photos');
      if (!photosDir.existsSync()) {
        photosDir.createSync(recursive: true);
      }
    } catch (_) {
      // Fall back safely if documents directory is unavailable in tests
    }

    for (final pr in paprikaRecipes) {
      try {
        String? cookbookId;
        if (pr.categories.isNotEmpty) {
          final primaryCat = pr.categories.first;
          final catLower = primaryCat.toLowerCase();
          if (cookbookMap.containsKey(catLower)) {
            cookbookId = cookbookMap[catLower];
          } else {
            final newCbId = _uuid.v4();
            await db.cookbookDao.insertCookbook(
              CookbooksCompanion.insert(
                id: newCbId,
                householdId: householdId,
                name: primaryCat,
                updatedAt: timestamp,
              ),
            );
            cookbookMap[catLower] = newCbId;
            cookbookId = newCbId;
          }
        }

        // Deterministic UUID based on Paprika UID or generate new
        final recipeId = (pr.uid != null && pr.uid!.isNotEmpty)
            ? pr.uid!
            : _uuid.v4();

        // Save base64 photo if present
        String? photoPath;
        if (pr.photoData != null &&
            pr.photoData!.isNotEmpty &&
            photosDir != null) {
          try {
            final bytes = base64.decode(
              pr.photoData!.replaceAll(RegExp(r'\s+'), ''),
            );
            final file = File('${photosDir.path}/$recipeId.jpg');
            file.writeAsBytesSync(bytes);
            photoPath = file.path;
          } catch (_) {
            // Non-fatal if photo fails decoding
          }
        }

        // Aggregated description + notes + nutritional info (matching Tandoor pattern)
        final notesParts = <String>[];
        if (pr.description != null && pr.description!.isNotEmpty) {
          notesParts.add(pr.description!);
        }
        if (pr.notes != null && pr.notes!.isNotEmpty) {
          notesParts.add('### Notes\n${pr.notes}');
        }
        if (pr.nutritionalInfo != null && pr.nutritionalInfo!.isNotEmpty) {
          notesParts.add('### Nutritional Information\n${pr.nutritionalInfo}');
        }

        final combinedNotes = notesParts.isNotEmpty
            ? notesParts.join('\n\n')
            : null;

        final companion = RecipesCompanion(
          id: Value(recipeId),
          householdId: Value(householdId),
          title: Value(pr.name),
          cookbookId: Value(cookbookId),
          photoPath: Value(photoPath),
          servings: Value(pr.servings),
          prepTimeMinutes: Value(pr.prepMinutes),
          cookTimeMinutes: Value(pr.cookMinutes),
          ingredientsJson: Value(json.encode(pr.ingredients)),
          instructionsJson: Value(json.encode(pr.directions)),
          notes: Value(combinedNotes),
          sourceUrl: Value(pr.sourceUrl ?? pr.source),
          rating: Value(pr.rating),
          isFavorite: Value(pr.isFavorite),
          updatedAt: Value(timestamp),
          deletedAt: const Value(null),
        );

        // Upsert recipe on primary key conflict for idempotent re-imports
        await db.into(db.recipes).insertOnConflictUpdate(companion);
        imported++;
      } catch (e) {
        errors.add('Failed to import "${pr.name}": $e');
        skipped++;
      }
    }

    return ImportResult(
      total: paprikaRecipes.length,
      imported: imported,
      skipped: skipped,
      errors: errors,
    );
  }
}
