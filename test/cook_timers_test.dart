import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/recipe_box/cook_timers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  ProviderContainer containerWith(InMemoryTimerScheduler fake) {
    return ProviderContainer(
      overrides: [timerSchedulerProvider.overrideWithValue(fake)],
    );
  }

  test('startTimer schedules natively and exposes named timer', () async {
    final fake = InMemoryTimerScheduler();
    final container = containerWith(fake);
    addTearDown(container.dispose);

    final timer = await container
        .read(cookTimersProvider.notifier)
        .startTimer(
          label: 'Pasta · Step 2',
          duration: const Duration(minutes: 12),
          recipeId: 'recipe-1',
          stepIndex: 1,
        );

    expect(timer.label, 'Pasta · Step 2');
    expect(timer.durationMs, const Duration(minutes: 12).inMilliseconds);
    expect(fake.scheduled.map((t) => t.id), [timer.id]);
    expect(container.read(cookTimersProvider), hasLength(1));
  });

  test('cancelTimer unschedules and clears state', () async {
    final fake = InMemoryTimerScheduler();
    final container = containerWith(fake);
    addTearDown(container.dispose);
    final notifier = container.read(cookTimersProvider.notifier);

    final timer = await notifier.startTimer(
      label: 'Sauce',
      duration: const Duration(minutes: 5),
      recipeId: 'recipe-1',
      stepIndex: 0,
    );
    await notifier.cancelTimer(timer.id);

    expect(fake.scheduled, isEmpty);
    expect(container.read(cookTimersProvider), isEmpty);
  });

  test('timers persist across containers via SharedPreferences', () async {
    final first = containerWith(InMemoryTimerScheduler());
    await first
        .read(cookTimersProvider.notifier)
        .startTimer(
          label: 'Rice · Step 1',
          duration: const Duration(minutes: 18),
          recipeId: 'recipe-2',
          stepIndex: 0,
        );
    first.dispose();

    final second = containerWith(InMemoryTimerScheduler());
    addTearDown(second.dispose);
    // Trigger build (which kicks off async _restore), then let it land.
    second.read(cookTimersProvider);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final restored = second.read(cookTimersProvider);
    expect(restored, hasLength(1));
    expect(restored.single.label, 'Rice · Step 1');
    expect(restored.single.recipeId, 'recipe-2');
  });

  test(
    'repeatLastTimer restarts the most recent timer with same params',
    () async {
      final fake = InMemoryTimerScheduler();
      final container = containerWith(fake);
      addTearDown(container.dispose);
      final notifier = container.read(cookTimersProvider.notifier);

      await notifier.startTimer(
        label: 'Pasta · Step 2',
        duration: const Duration(minutes: 12),
        recipeId: 'recipe-1',
        stepIndex: 1,
      );
      final sauce = await notifier.startTimer(
        label: 'Sauce',
        duration: const Duration(minutes: 5),
        recipeId: 'recipe-1',
        stepIndex: 0,
      );

      await notifier.repeatLastTimer();

      final state = container.read(cookTimersProvider);
      expect(state, hasLength(3));
      final repeated = state.where(
        (t) => t.label == 'Sauce' && t.id != sauce.id,
      );
      expect(repeated, hasLength(1));
      expect(
        repeated.single.durationMs,
        const Duration(minutes: 5).inMilliseconds,
      );
      expect(repeated.single.stepIndex, 0);
      expect(repeated.single.recipeId, 'recipe-1');
      expect(fake.scheduled.map((t) => t.id), contains(repeated.single.id));
    },
  );

  test('repeatLastTimer is a no-op when no timer has been started', () async {
    final fake = InMemoryTimerScheduler();
    final container = containerWith(fake);
    addTearDown(container.dispose);

    await container.read(cookTimersProvider.notifier).repeatLastTimer();

    expect(fake.scheduled, isEmpty);
    expect(container.read(cookTimersProvider), isEmpty);
  });

  test('addMinute extends an existing timer by one minute', () async {
    final fake = InMemoryTimerScheduler();
    final container = containerWith(fake);
    addTearDown(container.dispose);
    final notifier = container.read(cookTimersProvider.notifier);

    final timer = await notifier.startTimer(
      label: 'Rice',
      duration: const Duration(minutes: 10),
      recipeId: 'recipe-1',
      stepIndex: 0,
    );
    await notifier.addMinute(timer.id);

    final updated = container.read(cookTimersProvider).single;
    expect(updated.durationMs, const Duration(minutes: 11).inMilliseconds);
    expect(
      updated.endsAtMs,
      timer.endsAtMs + const Duration(minutes: 1).inMilliseconds,
    );
    expect(fake.scheduled.map((t) => t.id), contains(timer.id));
  });

  test('addMinute is a no-op for an unknown id', () async {
    final fake = InMemoryTimerScheduler();
    final container = containerWith(fake);
    addTearDown(container.dispose);

    await container.read(cookTimersProvider.notifier).addMinute('nope');

    expect(fake.scheduled, isEmpty);
    expect(container.read(cookTimersProvider), isEmpty);
  });
}
