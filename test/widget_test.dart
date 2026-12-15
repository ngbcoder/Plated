// ignore_for_file: deprecated_member_use
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plated/main.dart';

void main() {
  testWidgets('shows the Recipe Box empty state on a fresh install', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: App()));
    await tester.pumpAndSettle();

    expect(find.text('Recipe Box'), findsOneWidget);
    expect(find.text('No recipes yet'), findsOneWidget);
    expect(find.text('Add recipe'), findsOneWidget);
  });
}
