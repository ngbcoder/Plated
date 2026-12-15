// ignore_for_file: deprecated_member_use
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database_provider.dart';
import '../../theme/app_motion.dart';
import 'paprika_importer.dart';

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
                'Import Recipes',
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
            'Select a Paprika export file (.paprikarecipes or .paprikarecipe) to import into your Recipe Box.',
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
                    _statusMessage ?? 'Importing…',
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
              subtitle: const Text(
                'Pick .paprikarecipes or .paprikarecipe file',
              ),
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
