// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/shell/castiron_wordmark.dart';

Widget _app(Brightness brightness) => MaterialApp(
  theme: ThemeData(brightness: brightness),
  home: const Scaffold(body: CastironWordmark(height: 26)),
);

void main() {
  testWidgets('light theme uses the charcoal wordmark', (tester) async {
    await tester.pumpWidget(_app(Brightness.light));
    await tester.pumpAndSettle();

    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, CastironWordmark.lightAsset);
    expect(tester.getSize(find.byType(Image)).height, 26);
  });

  testWidgets('dark theme uses the cream wordmark', (tester) async {
    await tester.pumpWidget(_app(Brightness.dark));
    await tester.pumpAndSettle();

    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, CastironWordmark.darkAsset);
  });
}
