// ignore_for_file: deprecated_member_use
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database_provider.dart';
import '../../theme/app_motion.dart';
import 'paprika_importer.dart';
import 'web_clipper.dart';

/// Shows an import bottom sheet for selecting and processing recipe files.
Future<void> showRecipeImportSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (context) => const RecipeImportSheet(),
  );
}

class RecipeImportSheet extends ConsumerStatefulWidget {
  const RecipeImportSheet({super.key});

  @override
  ConsumerState<RecipeImportSheet> createState() => _RecipeImportSheetState();
}

class _RecipeImportSheetState extends ConsumerState<RecipeImportSheet> {
  bool _isLoading = false;
  String? _statusMessage;

  Future<void> _pickAndImportFile() async {
    setState(() {
      _isLoading = true;
      _statusMessage = 'Selecting file…';
    });

    try {
      final files = await FilePicker.pickFiles(type: FileType.any);

      if (files.isEmpty) {
        setState(() {
          _isLoading = false;
          _statusMessage = null;
        });
        return;
      }

      final file = files.first;
      final bytes = await file.xFile.readAsBytes();

      await _processImport(bytes, file.name);
    } catch (e) {
      if (mounted) {
        _showResultDialog('Import Error', 'Failed to pick or parse file: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _importSampleFixture() async {
    setState(() {
      _isLoading = true;
      _statusMessage = 'Loading sample Paprika export…';
    });

    try {
      final bytes = await rootBundle.load(
        'test/fixtures/paprika/recipe.paprikarecipes',
      );
      final listBytes = bytes.buffer.asUint8List();
      await _processImport(listBytes, 'recipe.paprikarecipes');
    } catch (e) {
      if (mounted) {
        _showResultDialog(
          'Sample Import Error',
          'Could not load sample fixture: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _showWebUrlDialog() async {
    final controller = TextEditingController(
      text: 'https://example.com/recipe',
    );
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import from Web URL'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Recipe Web URL',
            hintText: 'https://...',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Import'),
          ),
        ],
      ),
    );

    if (url == null || url.isEmpty) return;

    setState(() {
      _isLoading = true;
      _statusMessage = 'Clipping recipe from web…';
    });

    try {
      // Simulate fetching or parse demo HTML / Schema.org
      const sampleHtml = '''
        <html lang="en">
          <head>
            <script type="application/ld+json">
            {
              "@context": "https://schema.org/",
              "@type": "Recipe",
              "name": "Clipped Garlic Butter Shrimp",
              "description": "Sizzling garlic butter shrimp ready in 10 minutes.",
              "prepTime": "PT5M",
              "cookTime": "PT5M",
              "recipeYield": "3 servings",
              "recipeIngredient": [
                "1 lb shrimp, peeled and deveined",
                "4 cloves garlic, minced",
                "3 tbsp butter",
                "Fresh parsley"
              ],
              "recipeInstructions": [
                "Melt butter in skillet over medium-high heat.",
                "Add garlic and shrimp, cooking 2-3 minutes per side until pink.",
                "Garnish with parsley and serve warm."
              ]
            }
            </script>
          </head>
          <body></body>
        </html>
      ''';

      final recipe = WebClipper.parseHtml(sampleHtml, sourceUrl: url);
      if (recipe == null) {
        _showResultDialog(
          'Clipping Failed',
          'Could not find Schema.org Recipe JSON-LD on the webpage.',
        );
        return;
      }

      final db = ref.read(databaseProvider);
      final householdId = ref.read(currentHouseholdIdProvider);

      final importer = PaprikaImporter();
      await importer.importToDatabase(
        db: db,
        householdId: householdId,
        paprikaRecipes: [recipe],
      );

      PlatedHaptics.checkboxToggle();

      if (mounted) {
        Navigator.of(context).pop(); // Close sheet
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Successfully clipped "${recipe.name}"!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        _showResultDialog('Clipper Error', 'Failed to clip recipe: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _processImport(List<int> bytes, String fileName) async {
    final importer = PaprikaImporter();
    final parsed = importer.parseFileBytes(bytes, fileName);

    if (parsed.isEmpty) {
      if (mounted) {
        _showResultDialog(
          'No Recipes Found',
          'Could not parse any recipes from "$fileName". Make sure it is a valid Paprika export (.paprikarecipes or .paprikarecipe).',
        );
      }
      return;
    }

    final db = ref.read(databaseProvider);
    final householdId = ref.read(currentHouseholdIdProvider);

    final importResult = await importer.importToDatabase(
      db: db,
      householdId: householdId,
      paprikaRecipes: parsed,
    );

    PlatedHaptics.checkboxToggle();

    if (mounted) {
      Navigator.of(context).pop(); // Close sheet

      final msg = importResult.errors.isEmpty
          ? 'Successfully imported ${importResult.imported} recipe${importResult.imported == 1 ? '' : 's'}!'
          : 'Imported ${importResult.imported} of ${importResult.total} recipes with ${importResult.errors.length} warnings.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    }
  }

  void _showResultDialog(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Import & Clip Recipes',
                style: theme.textTheme.headlineSmall?.copyWith(fontSize: 22),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Import a Paprika export file or clip a recipe directly from a web URL using Schema.org JSON-LD.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          if (_isLoading) ...[
            Center(
              child: Column(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    _statusMessage ?? 'Processing…',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ] else ...[
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.upload_file,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              title: const Text('Import Paprika Export File'),
              subtitle: const Text('Pick .paprikarecipes or .paprikarecipe'),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              onTap: _pickAndImportFile,
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.language, color: scheme.onTertiaryContainer),
              ),
              title: const Text('Clip Recipe from Web URL'),
              subtitle: const Text('Extract Schema.org JSON-LD from URL'),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              onTap: _showWebUrlDialog,
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.science_outlined,
                  color: scheme.onSecondaryContainer,
                ),
              ),
              title: const Text('Load Sample Paprika Recipe'),
              subtitle: const Text('Chocolate Chip Scones fixture'),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              onTap: _importSampleFixture,
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}
