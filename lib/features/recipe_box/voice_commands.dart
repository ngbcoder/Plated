import 'timer_extraction.dart';

enum VoiceCommandType {
  nextStep,
  previousStep,
  readIngredients,
  setTimer,
  timeRemaining,
  temperature,
  scaleServings,
  unknown,
}

/// A hands-free voice macro recognized in Cook Mode.
class VoiceCommand {
  const VoiceCommand(this.type, {this.duration, this.servings});

  const VoiceCommand.unknown()
    : type = VoiceCommandType.unknown,
      duration = null,
      servings = null;

  static const nextStep = VoiceCommand(VoiceCommandType.nextStep);
  static const previousStep = VoiceCommand(VoiceCommandType.previousStep);
  static const readIngredients = VoiceCommand(VoiceCommandType.readIngredients);

  final VoiceCommandType type;

  /// Set only for [VoiceCommandType.setTimer].
  final Duration? duration;

  /// Set only for [VoiceCommandType.scaleServings]: target serving count.
  final int? servings;
}

/// Parses a recognized utterance into a Cook Mode voice macro:
/// "next step", "previous step", "read ingredients", and
/// "set timer for X minutes/hours/seconds".
VoiceCommand parseVoiceCommand(String utterance) {
  final text = utterance.toLowerCase().trim();
  if (text.isEmpty) return const VoiceCommand.unknown();

  if (text.contains('timer')) {
    final duration = TimerTextParser.parseDuration(text);
    if (duration != null) {
      return VoiceCommand(VoiceCommandType.setTimer, duration: duration);
    }
  }
  if (text.contains('next step') || text.contains('next')) {
    // Bare "next" only counts when it isn't part of another command
    // handled above (timer) — cooking context makes this unambiguous.
    if (text.contains('next step') || text == 'next') {
      return VoiceCommand.nextStep;
    }
  }
  if (text.contains('previous step') ||
      text.contains('last step') ||
      text.contains('go back') ||
      text == 'back' ||
      text == 'previous') {
    return VoiceCommand.previousStep;
  }
  if (text.contains('read ingredients') ||
      text.contains('ingredients list') ||
      text.contains('what ingredients')) {
    return VoiceCommand.readIngredients;
  }

  if (text.contains('how much longer') ||
      text.contains('time remaining') ||
      text.contains('time left') ||
      text.contains('how long left')) {
    return const VoiceCommand(VoiceCommandType.timeRemaining);
  }

  if (text.contains('temperature') ||
      text.contains('how hot') ||
      text.contains('what temperature') ||
      text.contains('at what')) {
    return const VoiceCommand(VoiceCommandType.temperature);
  }

  final scaleMatch = RegExp(
    r'scale\s+(?:to\s+)?(\d+)\s*(?:servings?|people)?\b',
    caseSensitive: false,
  ).firstMatch(text);
  if (scaleMatch != null) {
    final servings = int.tryParse(scaleMatch.group(1)!);
    if (servings != null && servings > 0) {
      return VoiceCommand(VoiceCommandType.scaleServings, servings: servings);
    }
  }
  if (text.contains('set servings') || text.contains('servings to')) {
    final digits = RegExp(r'(\d+)').firstMatch(text);
    if (digits != null) {
      final servings = int.tryParse(digits.group(1)!);
      if (servings != null && servings > 0) {
        return VoiceCommand(VoiceCommandType.scaleServings, servings: servings);
      }
    }
  }

  return const VoiceCommand.unknown();
}
