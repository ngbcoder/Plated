import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Platform text-to-speech step narration for Cook Mode.
///
/// Hardened against the failure modes that made this silently produce
/// no audio on some phones:
/// - picks an actually-available language (en-US preferred, then any
///   en-* voice, then the engine default) instead of blindly setting
///   en-US, which some Samsung/Google engine installs don't provide;
/// - serializes utterances (latest call wins, in-flight speech is
///   interrupted) instead of letting overlapping speak() calls race;
/// - tracks completion via the plugin's completion/cancel/error
///   handlers with a timeout, because the plugin's own speak() future
///   never completes when an utterance is stopped or errors out;
/// - reports failure (returns false + debugPrint) instead of silently
///   dropping the utterance.
class TtsService {
  TtsService([FlutterTts? tts]) : _tts = tts ?? FlutterTts() {
    _tts.setCompletionHandler(() => _finishUtterance(true));
    _tts.setCancelHandler(() => _finishUtterance(false));
    _tts.setErrorHandler((message) {
      debugPrint('TTS utterance error: $message');
      _finishUtterance(false);
    });
  }

  final FlutterTts _tts;

  Future<bool>? _initFuture;
  Future<void> _tail = Future<void>.value();
  Completer<bool>? _utterance;
  int _generation = 0;

  /// Speaks [text], interrupting any utterance already in progress.
  /// Completes when speech finishes, is cancelled, or times out;
  /// false means nothing was (or will be) spoken.
  Future<bool> speak(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return Future<bool>.value(false);
    final generation = ++_generation;
    // Unblock the serialized runner (and any in-flight utterance) so
    // the newest request starts promptly instead of queueing behind
    // speech the user has already moved on from.
    unawaited(_stopEngine());
    final result = Completer<bool>();
    _tail = _tail.then((_) async {
      try {
        result.complete(
          generation == _generation ? await _speakNow(trimmed) : false,
        );
      } catch (e) {
        debugPrint('TTS speak failed: $e');
        if (!result.isCompleted) result.complete(false);
      }
    });
    return result.future;
  }

  /// Stops any current speech; queued utterances are dropped.
  Future<void> stop() async {
    _generation++;
    _finishUtterance(false);
    await _stopEngine();
  }

  Future<bool> _speakNow(String text) async {
    if (!await _ensureReady()) return false;
    try {
      await _tts.stop();
    } catch (_) {
      // Nothing playing; stop() on an idle engine is best-effort.
    }
    final completer = Completer<bool>();
    _utterance = completer;
    dynamic dispatched;
    try {
      dispatched = await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS speak dispatch failed: $e');
      if (identical(_utterance, completer)) _utterance = null;
      return false;
    }
    // The Android plugin returns 0 when it discards an utterance
    // because another is already speaking; treat that as failure
    // rather than waiting for a completion that will never correspond
    // to this text.
    if (dispatched == 0) {
      if (identical(_utterance, completer)) _utterance = null;
      return false;
    }
    // Roughly 180 ms per character at rate 0.5, clamped to [10 s, 2 min].
    final timeoutMs = (4000 + text.length * 180).clamp(10000, 120000);
    try {
      return await completer.future.timeout(
        Duration(milliseconds: timeoutMs),
        onTimeout: () {
          debugPrint('TTS utterance timed out');
          unawaited(_stopEngine());
          return false;
        },
      );
    } finally {
      if (identical(_utterance, completer)) _utterance = null;
    }
  }

  void _finishUtterance(bool success) {
    final completer = _utterance;
    if (completer != null && !completer.isCompleted) {
      completer.complete(success);
    }
  }

  Future<void> _stopEngine() async {
    try {
      await _tts.stop();
    } catch (_) {
      // Engine may not be initialized yet; nothing to stop.
    }
  }

  Future<bool> _ensureReady() => _initFuture ??= _init();

  Future<bool> _init() async {
    try {
      // We track completion ourselves via the handlers above; the
      // plugin's awaitSpeakCompletion future hangs on stop/error.
      await _tts.awaitSpeakCompletion(false);
      final languages = await _tts.getLanguages;
      final candidates = <String>['en-US'];
      if (languages is List) {
        for (final language in languages) {
          if (language is String && language.isNotEmpty) {
            candidates.add(language);
          }
        }
      }
      // en-US first, then other English voices, then anything else.
      candidates.sort((a, b) {
        int rank(String value) {
          if (value == 'en-US') return 0;
          if (value.toLowerCase().startsWith('en')) return 1;
          return 2;
        }

        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : a.compareTo(b);
      });
      for (final language in candidates.toSet()) {
        try {
          if (await _tts.isLanguageAvailable(language) != true) continue;
          final result = await _tts.setLanguage(language);
          if (result == false || (result is num && result < 0)) continue;
          await _tts.setSpeechRate(0.5);
          await _tts.setPitch(1.0);
          await _tts.setVolume(1.0);
          return true;
        } catch (_) {
          continue;
        }
      }
      debugPrint('TTS: no available language (candidates: $candidates)');
    } catch (e) {
      debugPrint('TTS init failed: $e');
    }
    // Allow the next speak() to retry initialization from scratch.
    _initFuture = null;
    return false;
  }
}

final ttsServiceProvider = Provider<TtsService>((ref) {
  final service = TtsService();
  ref.onDispose(() => service.stop());
  return service;
});
