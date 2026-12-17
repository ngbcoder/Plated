import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/recipe_box/tts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('flutter_tts');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late String? selectedLanguage;
  late int speakResult;

  void sendPlatformCall(String method) {
    messenger.handlePlatformMessage(
      'flutter_tts',
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, true)),
      (_) {},
    );
  }

  setUp(() {
    calls = [];
    selectedLanguage = null;
    speakResult = 1;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getLanguages':
          return <String>['es-ES', 'en-GB'];
        case 'isLanguageAvailable':
          return call.arguments == 'en-GB';
        case 'setLanguage':
          selectedLanguage = call.arguments as String?;
          return 0;
        case 'speak':
          if (speakResult == 1) {
            Future<void>.delayed(const Duration(milliseconds: 10), () {
              sendPlatformCall('speak.onComplete');
            });
          }
          return speakResult;
        default:
          return 1;
      }
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('empty text speaks nothing', () async {
    final service = TtsService();
    expect(await service.speak('   '), isFalse);
    expect(calls.where((c) => c.method == 'speak'), isEmpty);
  });

  test('falls back to an available English voice and completes', () async {
    final service = TtsService();
    expect(await service.speak('Step one: stir the sauce.'), isTrue);
    expect(selectedLanguage, 'en-GB');
    expect(calls.where((c) => c.method == 'speak'), hasLength(1));
  });

  test('returns false when the engine discards the utterance', () async {
    speakResult = 0;
    final service = TtsService();
    expect(await service.speak('Step one: stir the sauce.'), isFalse);
  });
}
