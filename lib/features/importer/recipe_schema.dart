import 'paprika_importer.dart';

/// Strict validation for recipe payloads produced by external extractors
/// (the Gemini edge endpoint, the on-device OCR local parser).
///
/// The shape mirrors the design-doc schema:
///
/// ```json
/// {
///   "name": "string",
///   "prepTimeMinutes": number,
///   "cookTimeMinutes": number,
///   "servings": number,
///   "ingredients": [
///     {"raw": "string", "quantity": number, "unit": "string",
///      "name": "string", "notes": "string"}
///   ],
///   "instructions": [
///     {"stepNumber": number, "text": "string",
///      "detectedTimerSeconds": number}
///   ]
/// }
/// ```
///
/// Validation is strict: required fields must be present and correctly
/// typed, unknown keys are rejected, and every value must fall within
/// sane bounds. The edge endpoint applies the mirror implementation in
/// `edge/api/_recipe_schema.js` to the model output before returning it,
/// and the client re-validates here before anything reaches the database.
class RecipeSchemaException implements Exception {
  const RecipeSchemaException(this.errors);

  final List<String> errors;

  @override
  String toString() => 'Invalid recipe payload: ${errors.join('; ')}';
}

/// Outcome of [RecipeSchema.validate]: every problem found, or empty.
class RecipeValidation {
  const RecipeValidation(this.errors);

  final List<String> errors;

  bool get isValid => errors.isEmpty;
}

class RecipeIngredientDraft {
  const RecipeIngredientDraft({
    required this.raw,
    required this.name,
    this.quantity,
    this.unit,
    this.notes,
  });

  /// The ingredient line as written, e.g. "1 1/2 cups all-purpose flour".
  final String raw;
  final double? quantity;
  final String? unit;
  final String name;
  final String? notes;

  String get displayLine => raw.isNotEmpty ? raw : name;
}

class RecipeInstructionDraft {
  const RecipeInstructionDraft({
    required this.stepNumber,
    required this.text,
    this.detectedTimerSeconds = 0,
  });

  final int stepNumber;
  final String text;
  final int detectedTimerSeconds;
}

/// A validated recipe ready for import.
class RecipeDraft {
  const RecipeDraft({
    required this.name,
    this.description,
    required this.prepTimeMinutes,
    required this.cookTimeMinutes,
    required this.servings,
    required this.ingredients,
    required this.instructions,
  });

  final String name;
  final String? description;
  final int prepTimeMinutes;
  final int cookTimeMinutes;
  final int servings;
  final List<RecipeIngredientDraft> ingredients;
  final List<RecipeInstructionDraft> instructions;

  /// Parses and strictly validates an external payload, throwing
  /// [RecipeSchemaException] listing every problem when invalid.
  factory RecipeDraft.fromJson(Map<String, dynamic> json) {
    final errors = RecipeSchema.validate(json);
    if (!errors.isValid) throw RecipeSchemaException(errors.errors);
    return RecipeSchema.parse(json);
  }

  /// Converts to the importer's model. Instructions are ordered by
  /// step number; ingredient lines keep their raw text.
  PaprikaRecipe toPaprikaRecipe({String? uid, String? sourceUrl}) {
    final sorted = [...instructions]
      ..sort((a, b) => a.stepNumber.compareTo(b.stepNumber));
    return PaprikaRecipe(
      uid: uid,
      name: name,
      description: description,
      ingredients: [for (final i in ingredients) i.displayLine],
      directions: [for (final s in sorted) s.text],
      prepMinutes: prepTimeMinutes,
      cookMinutes: cookTimeMinutes,
      servings: servings,
      sourceUrl: sourceUrl,
    );
  }
}

/// Bounds and field rules for the recipe payload schema.
abstract final class RecipeSchema {
  static const int maxNameLength = 200;
  static const int maxDescriptionLength = 2000;
  static const int maxRawIngredientLength = 500;
  static const int maxIngredientNameLength = 200;
  static const int maxUnitLength = 50;
  static const int maxIngredientNotesLength = 500;
  static const int maxStepTextLength = 2000;
  static const int maxIngredients = 100;
  static const int maxInstructions = 200;
  static const int maxMinutes = 10080; // one week, generous upper bound
  static const int maxServings = 100;
  static const int maxTimerSeconds = 86400;

  static const Set<String> _topLevelKeys = {
    'name',
    'description',
    'prepTimeMinutes',
    'cookTimeMinutes',
    'servings',
    'ingredients',
    'instructions',
  };

  static const Set<String> _ingredientKeys = {
    'raw',
    'quantity',
    'unit',
    'name',
    'notes',
  };

  static const Set<String> _instructionKeys = {
    'stepNumber',
    'text',
    'detectedTimerSeconds',
  };

  /// Collects every schema violation in [json] (empty when valid).
  static RecipeValidation validate(Map<String, dynamic> json) {
    final errors = <String>[];

    for (final key in json.keys) {
      if (!_topLevelKeys.contains(key)) {
        errors.add('unknown field: $key');
      }
    }

    final name = json['name'];
    if (name is! String || name.trim().isEmpty) {
      errors.add('name is required and must be a non-empty string');
    } else if (name.trim().length > maxNameLength) {
      errors.add('name exceeds $maxNameLength characters');
    }

    final description = json['description'];
    if (description != null) {
      if (description is! String) {
        errors.add('description must be a string');
      } else if (description.trim().length > maxDescriptionLength) {
        errors.add('description exceeds $maxDescriptionLength characters');
      }
    }

    _validateMinutes(json['prepTimeMinutes'], 'prepTimeMinutes', errors);
    _validateMinutes(json['cookTimeMinutes'], 'cookTimeMinutes', errors);

    final servings = json['servings'];
    if (servings is! num || !servings.isFinite) {
      errors.add('servings is required and must be a number');
    } else if (servings < 1 || servings > maxServings) {
      errors.add('servings must be between 1 and $maxServings');
    }

    _validateIngredients(json['ingredients'], errors);
    _validateInstructions(json['instructions'], errors);

    return RecipeValidation(errors);
  }

  /// Builds a [RecipeDraft] from a payload [validate] already approved.
  /// Callers receiving untrusted input should use [RecipeDraft.fromJson].
  static RecipeDraft parse(Map<String, dynamic> json) {
    final ingredients = <RecipeIngredientDraft>[];
    for (final (item) in (json['ingredients'] as List).cast<Map>()) {
      final map = item.cast<String, dynamic>();
      ingredients.add(
        RecipeIngredientDraft(
          raw: (map['raw'] as String).trim(),
          name: (map['name'] as String).trim(),
          quantity: (map['quantity'] as num?)?.toDouble(),
          unit: (map['unit'] as String?)?.trim(),
          notes: (map['notes'] as String?)?.trim(),
        ),
      );
    }

    final instructions = <RecipeInstructionDraft>[];
    for (final (item) in (json['instructions'] as List).cast<Map>()) {
      final map = item.cast<String, dynamic>();
      instructions.add(
        RecipeInstructionDraft(
          stepNumber: (map['stepNumber'] as num).toInt(),
          text: (map['text'] as String).trim(),
          detectedTimerSeconds:
              (map['detectedTimerSeconds'] as num?)?.toInt() ?? 0,
        ),
      );
    }

    final description = (json['description'] as String?)?.trim();
    return RecipeDraft(
      name: (json['name'] as String).trim(),
      description: (description == null || description.isEmpty)
          ? null
          : description,
      prepTimeMinutes: (json['prepTimeMinutes'] as num).round(),
      cookTimeMinutes: (json['cookTimeMinutes'] as num).round(),
      servings: (json['servings'] as num).round(),
      ingredients: ingredients,
      instructions: instructions,
    );
  }

  static void _validateMinutes(
    Object? value,
    String field,
    List<String> errors,
  ) {
    if (value is! num || !value.isFinite) {
      errors.add('$field is required and must be a number');
    } else if (value < 0 || value > maxMinutes) {
      errors.add('$field must be between 0 and $maxMinutes');
    }
  }

  static void _validateIngredients(Object? value, List<String> errors) {
    if (value is! List) {
      errors.add('ingredients is required and must be an array');
      return;
    }
    if (value.isEmpty || value.length > maxIngredients) {
      errors.add('ingredients must contain 1 to $maxIngredients items');
      return;
    }
    for (var i = 0; i < value.length; i++) {
      final item = value[i];
      final where = 'ingredients[$i]';
      if (item is! Map) {
        errors.add('$where must be an object');
        continue;
      }
      final map = item.cast<String, dynamic>();
      for (final key in map.keys) {
        if (!_ingredientKeys.contains(key)) {
          errors.add('$where: unknown field: $key');
        }
      }
      final raw = map['raw'];
      if (raw is! String || raw.trim().isEmpty) {
        errors.add('$where.raw is required and must be a non-empty string');
      } else if (raw.trim().length > maxRawIngredientLength) {
        errors.add('$where.raw exceeds $maxRawIngredientLength characters');
      }
      final name = map['name'];
      if (name is! String || name.trim().isEmpty) {
        errors.add('$where.name is required and must be a non-empty string');
      } else if (name.trim().length > maxIngredientNameLength) {
        errors.add('$where.name exceeds $maxIngredientNameLength characters');
      }
      final quantity = map['quantity'];
      if (quantity != null &&
          (quantity is! num || !quantity.isFinite || quantity < 0)) {
        errors.add('$where.quantity must be a non-negative number');
      }
      final unit = map['unit'];
      if (unit != null &&
          (unit is! String || unit.trim().length > maxUnitLength)) {
        errors.add('$where.unit must be a string of at most $maxUnitLength');
      }
      final notes = map['notes'];
      if (notes != null &&
          (notes is! String ||
              notes.trim().length > maxIngredientNotesLength)) {
        errors.add(
          '$where.notes must be a string of at most '
          '$maxIngredientNotesLength characters',
        );
      }
    }
  }

  static void _validateInstructions(Object? value, List<String> errors) {
    if (value is! List) {
      errors.add('instructions is required and must be an array');
      return;
    }
    if (value.isEmpty || value.length > maxInstructions) {
      errors.add('instructions must contain 1 to $maxInstructions items');
      return;
    }
    for (var i = 0; i < value.length; i++) {
      final item = value[i];
      final where = 'instructions[$i]';
      if (item is! Map) {
        errors.add('$where must be an object');
        continue;
      }
      final map = item.cast<String, dynamic>();
      for (final key in map.keys) {
        if (!_instructionKeys.contains(key)) {
          errors.add('$where: unknown field: $key');
        }
      }
      final step = map['stepNumber'];
      if (step is! num || !step.isFinite || step < 1 || step != step.round()) {
        errors.add('$where.stepNumber must be a positive integer');
      }
      final text = map['text'];
      if (text is! String || text.trim().isEmpty) {
        errors.add('$where.text is required and must be a non-empty string');
      } else if (text.trim().length > maxStepTextLength) {
        errors.add('$where.text exceeds $maxStepTextLength characters');
      }
      final timer = map['detectedTimerSeconds'];
      if (timer != null &&
          (timer is! num ||
              !timer.isFinite ||
              timer < 0 ||
              timer > maxTimerSeconds)) {
        errors.add(
          '$where.detectedTimerSeconds must be between 0 and '
          '$maxTimerSeconds',
        );
      }
    }
  }
}
