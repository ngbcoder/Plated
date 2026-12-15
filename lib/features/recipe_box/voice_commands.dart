import 'timer_extraction.dart';

enum VoiceCommandType {
  nextStep,
  previousStep,
  readIngredients,
  setTimer,
  unknown,
}

/// A hands-free voice macro recognized in Cook Mode.
class VoiceCommand {
  const VoiceCommand(this.type, {this.duration});

  const VoiceCommand.unknown()
    : type = VoiceCommandType.unknown,
      duration = null;

  static const nextStep = VoiceCommand(VoiceCommandType.nextStep);
  static const previousStep = VoiceCommand(VoiceCommandType.previousStep);
  static const readIngredients = VoiceCommand(VoiceCommandType.readIngredients);

  final VoiceCommandType type;

  /// Set only for [VoiceCommandType.setTimer].
  final Duration? duration;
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
  return const VoiceCommand.unknown();
}
