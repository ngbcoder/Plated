import 'package:flutter_test/flutter_test.dart';
import 'package:{{PROJECT_NAME}}/main.dart';

void main() {
  testWidgets('renders the greeting', (tester) async {
    await tester.pumpWidget(const App());

    expect(find.text('Hello, {{APP_NAME}}!'), findsOneWidget);
  });
}
