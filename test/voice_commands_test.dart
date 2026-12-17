import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/recipe_box/voice_commands.dart';
import 'package:castiron/features/recipe_box/whisper_pack_service.dart';

void main() {
  group('parseVoiceCommand', () {
    test('navigation macros', () {
      expect(parseVoiceCommand('next step').type, VoiceCommandType.nextStep);
      expect(
        parseVoiceCommand('previous step').type,
        VoiceCommandType.previousStep,
      );
      expect(parseVoiceCommand('go back').type, VoiceCommandType.previousStep);
    });

    test('read ingredients macro', () {
      expect(
        parseVoiceCommand('read ingredients').type,
        VoiceCommandType.readIngredients,
      );
    });

    test('timer macro carries the parsed duration', () {
      final command = parseVoiceCommand('set timer for 5 minutes');
      expect(command.type, VoiceCommandType.setTimer);
      expect(command.duration, const Duration(minutes: 5));

      final hourCommand = parseVoiceCommand('set a timer for 1 hour');
      expect(hourCommand.type, VoiceCommandType.setTimer);
      expect(hourCommand.duration, const Duration(hours: 1));
    });

    test('unrelated speech is unknown', () {
      expect(parseVoiceCommand('hello there').type, VoiceCommandType.unknown);
      expect(parseVoiceCommand('').type, VoiceCommandType.unknown);
      expect(parseVoiceCommand('set timer').type, VoiceCommandType.unknown);
    });

    test('time remaining macro', () {
      expect(
        parseVoiceCommand('how much longer').type,
        VoiceCommandType.timeRemaining,
      );
      expect(
        parseVoiceCommand('time remaining').type,
        VoiceCommandType.timeRemaining,
      );
      expect(
        parseVoiceCommand('how long left').type,
        VoiceCommandType.timeRemaining,
      );
    });

    test('temperature macro', () {
      expect(
        parseVoiceCommand('what temperature').type,
        VoiceCommandType.temperature,
      );
      expect(parseVoiceCommand('how hot').type, VoiceCommandType.temperature);
      expect(
        parseVoiceCommand('temperature').type,
        VoiceCommandType.temperature,
      );
    });

    test('scale servings macro carries the target count', () {
      final command = parseVoiceCommand('scale to 6 servings');
      expect(command.type, VoiceCommandType.scaleServings);
      expect(command.servings, 6);

      final people = parseVoiceCommand('scale to 4 people');
      expect(people.type, VoiceCommandType.scaleServings);
      expect(people.servings, 4);

      final setServings = parseVoiceCommand('set servings to 8');
      expect(setServings.type, VoiceCommandType.scaleServings);
      expect(setServings.servings, 8);
    });
  });

  group('pcm16leToFloat32', () {
    test('converts little-endian PCM16 to normalized floats', () {
      final bytes = Uint8List.fromList([
        0x00, 0x40, // 16384 -> 0.5
        0x00, 0xC0, // -16384 -> -0.5
        0xFF, 0x7F, // 32767 -> ~1.0
        0x00, 0x80, // -32768 -> -1.0
      ]);
      final samples = pcm16leToFloat32(bytes);
      expect(samples.length, 4);
      expect(samples[0], closeTo(0.5, 0.001));
      expect(samples[1], closeTo(-0.5, 0.001));
      expect(samples[2], closeTo(1.0, 0.001));
      expect(samples[3], -1.0);
    });
  });
}
