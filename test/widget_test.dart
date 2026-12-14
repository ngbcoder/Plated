import 'package:flutter_test/flutter_test.dart';
import 'package:plated/main.dart';

void main() {
  testWidgets('renders the greeting', (tester) async {
    await tester.pumpWidget(const App());

    expect(find.text('Hello, Plated!'), findsOneWidget);
  });
}
