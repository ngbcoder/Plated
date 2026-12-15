// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/sync/sync_onboarding_screen.dart';
import 'theme/theme_provider.dart';

void main() => runApp(const ProviderScope(child: App()));

/// Root widget: resolves light/dark M3 Expressive themes (system dynamic
/// color with culinary fallback) and hosts the onboarding/app shell.
class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themes = ref.watch(appThemesProvider);
    return MaterialApp(
      title: 'Plated',
      theme: themes.light,
      darkTheme: themes.dark,
      themeMode: ThemeMode.system,
      home: const SyncOnboardingScreen(),
    );
  }
}
