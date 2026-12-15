// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/sync/auth_service.dart';
import 'features/sync/invite_link.dart';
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
      themeMode: ref.watch(themeModeProvider),
      home: const InviteLinkGate(child: SyncOnboardingScreen()),
    );
  }
}

/// Watches for household invite links (App Link / `plated://join`) and
/// surfaces the invite code: stores it in [pendingInviteCodeProvider],
/// copies it to the clipboard, and tells the user.
class InviteLinkGate extends ConsumerStatefulWidget {
  const InviteLinkGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<InviteLinkGate> createState() => _InviteLinkGateState();
}

class _InviteLinkGateState extends ConsumerState<InviteLinkGate> {
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _subscription;

  @override
  void initState() {
    super.initState();
    _appLinks.getInitialLink().then(_handleLink).catchError((_) {});
    _subscription = _appLinks.uriLinkStream.listen(
      _handleLink,
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _showDialog(String title, String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleLink(Uri? uri) async {
    if (uri == null || !mounted) return;

    // OAuth browser-flow callback (Discord/Google): complete sign-in
    // from the session cookie carried by the redirect.
    if (isOAuthCallback(uri)) {
      final cookie = extractOAuthSessionCookie(uri);
      if (cookie == null) {
        await _showDialog(
          'Sign-in incomplete',
          'The browser sign-in returned without a session. '
              'Please try email sign-in.',
        );
        return;
      }
      try {
        final user = await ref
            .read(authUserProvider.notifier)
            .completeOAuthWithCookie(cookie);
        await _showDialog(
          'Signed in',
          'Welcome${user.name != null ? ', ${user.name}' : ''}! '
              'You are signed in as ${user.email}.',
        );
      } on AuthException catch (e) {
        await _showDialog('Sign-in failed', e.message);
      } catch (e) {
        await _showDialog('Sign-in failed', 'Could not complete sign-in. $e');
      }
      return;
    }

    final code = extractInviteCode(uri);
    if (code == null) return;

    ref.read(pendingInviteCodeProvider.notifier).setCode(code);
    await Clipboard.setData(ClipboardData(text: code));
    await _showDialog(
      'Household invite',
      'Invite code $code copied to clipboard. Keep it safe — '
          'you\'ll use it to join the household.',
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
