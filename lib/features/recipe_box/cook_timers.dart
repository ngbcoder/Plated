import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// A named cooking timer bound to a recipe step.
class CookTimer {
  const CookTimer({
    required this.id,
    required this.label,
    required this.recipeId,
    required this.stepIndex,
    required this.endsAtMs,
    required this.durationMs,
  });

  final String id;
  final String label;
  final String recipeId;
  final int stepIndex;
  final int endsAtMs;
  final int durationMs;

  Duration get remaining =>
      Duration(milliseconds: endsAtMs - DateTime.now().millisecondsSinceEpoch);

  bool get isExpired => remaining <= Duration.zero;

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'recipeId': recipeId,
    'stepIndex': stepIndex,
    'endsAtMs': endsAtMs,
    'durationMs': durationMs,
  };

  factory CookTimer.fromJson(Map<String, dynamic> json) => CookTimer(
    id: json['id'] as String,
    label: json['label'] as String,
    recipeId: json['recipeId'] as String? ?? '',
    stepIndex: json['stepIndex'] as int? ?? 0,
    endsAtMs: json['endsAtMs'] as int,
    durationMs: json['durationMs'] as int,
  );
}

/// Platform scheduling backend for cook timers. The MethodChannel
/// implementation drives Android AlarmManager + a foreground service;
/// tests use [InMemoryTimerScheduler].
abstract class TimerScheduler {
  Future<void> schedule(CookTimer timer);
  Future<void> cancel(String id);
}

class MethodChannelTimerScheduler implements TimerScheduler {
  static const MethodChannel _channel = MethodChannel('castiron/timers');

  @override
  Future<void> schedule(CookTimer timer) async {
    try {
      await _channel.invokeMethod<void>('schedule', {
        'id': timer.id,
        'label': timer.label,
        'triggerAtMs': timer.endsAtMs,
      });
    } on MissingPluginException {
      // Non-Android platform (e.g. tests/desktop): timer stays in-app only.
    }
  }

  @override
  Future<void> cancel(String id) async {
    try {
      await _channel.invokeMethod<void>('cancel', {'id': id});
    } on MissingPluginException {
      // Non-Android platform.
    }
  }

  /// Asks for POST_NOTIFICATIONS (Android 13+). Best-effort.
  Future<void> requestNotificationPermission() async {
    try {
      await _channel.invokeMethod<bool>('requestNotificationPermission');
    } on MissingPluginException {
      // Non-Android platform.
    }
  }
}

class InMemoryTimerScheduler implements TimerScheduler {
  final List<CookTimer> scheduled = [];

  @override
  Future<void> schedule(CookTimer timer) async {
    scheduled.removeWhere((t) => t.id == timer.id);
    scheduled.add(timer);
  }

  @override
  Future<void> cancel(String id) async {
    scheduled.removeWhere((t) => t.id == id);
  }
}

final timerSchedulerProvider = Provider<TimerScheduler>((ref) {
  return MethodChannelTimerScheduler();
});

final cookTimersProvider = NotifierProvider<CookTimerNotifier, List<CookTimer>>(
  () {
    return CookTimerNotifier();
  },
);

/// Active cook timers. Persisted to SharedPreferences so the list
/// survives restarts; the native alarms survive independently.
class CookTimerNotifier extends Notifier<List<CookTimer>> {
  static const String _key = 'castiron_cook_timers';

  TimerScheduler get _scheduler => ref.read(timerSchedulerProvider);

  /// Id of the most recently started timer, used by [repeatLastTimer].
  String? _lastStartedId;

  @override
  List<CookTimer> build() {
    _restore();
    return const [];
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? const [];
    final restored = <CookTimer>[];
    for (final entry in raw) {
      try {
        final decoded = json.decode(entry);
        if (decoded is Map<String, dynamic>) {
          final timer = CookTimer.fromJson(decoded);
          if (!timer.isExpired) restored.add(timer);
        }
      } catch (_) {
        // Skip malformed entries.
      }
    }
    restored.sort((a, b) => a.endsAtMs.compareTo(b.endsAtMs));
    if (restored.isNotEmpty) state = restored;
  }

  CookTimer? _findTimer(String id) {
    for (final t in state) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<CookTimer> startTimer({
    required String label,
    required Duration duration,
    required String recipeId,
    required int stepIndex,
    String? id,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final timer = CookTimer(
      id: id ?? const Uuid().v4(),
      label: label,
      recipeId: recipeId,
      stepIndex: stepIndex,
      endsAtMs: now + duration.inMilliseconds,
      durationMs: duration.inMilliseconds,
    );
    final scheduler = _scheduler;
    if (scheduler is MethodChannelTimerScheduler) {
      await scheduler.requestNotificationPermission();
    }
    await scheduler.schedule(timer);
    state = [...state, timer]..sort((a, b) => a.endsAtMs.compareTo(b.endsAtMs));
    _lastStartedId = timer.id;
    await _persist();
    return timer;
  }

  /// Restarts the most recently started timer with the same label, duration,
  /// recipe, and step. No-op if no timer has been started yet.
  Future<void> repeatLastTimer() async {
    final id = _lastStartedId;
    if (id == null) return;
    final original = _findTimer(id);
    if (original == null) return;
    await startTimer(
      label: original.label,
      duration: Duration(milliseconds: original.durationMs),
      recipeId: original.recipeId,
      stepIndex: original.stepIndex,
    );
  }

  /// Adds one minute to an existing timer and reschedules it natively.
  Future<void> addMinute(String id) async {
    final original = _findTimer(id);
    if (original == null) return;
    final extended = CookTimer(
      id: original.id,
      label: original.label,
      recipeId: original.recipeId,
      stepIndex: original.stepIndex,
      endsAtMs: original.endsAtMs + const Duration(minutes: 1).inMilliseconds,
      durationMs:
          original.durationMs + const Duration(minutes: 1).inMilliseconds,
    );
    await _scheduler.schedule(extended);
    state = [
      for (final t in state)
        if (t.id == id) extended else t,
    ]..sort((a, b) => a.endsAtMs.compareTo(b.endsAtMs));
    _lastStartedId = id;
    await _persist();
  }

  Future<void> cancelTimer(String id) async {
    await _scheduler.cancel(id);
    state = state.where((t) => t.id != id).toList();
    await _persist();
  }

  /// Drops timers whose alarm time has passed (e.g. while app was closed;
  /// the native notification has already fired in that case).
  Future<void> pruneExpired() async {
    final active = state.where((t) => !t.isExpired).toList();
    if (active.length != state.length) {
      state = active;
      await _persist();
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _key,
      state.map((t) => json.encode(t.toJson())).toList(),
    );
  }
}
