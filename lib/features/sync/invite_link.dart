import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The most recent household invite code received via an invite link
/// (`https://platedapp.vercel.app/join?code=XXXXXX` or `plated://join?code=…`),
/// or null if none has been received.
final pendingInviteCodeProvider =
    NotifierProvider<PendingInviteCodeNotifier, String?>(() {
      return PendingInviteCodeNotifier();
    });

class PendingInviteCodeNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setCode(String code) => state = code;

  void clear() => state = null;
}

/// Whether [uri] is the OAuth browser-flow callback (`plated://auth/…`)
/// that Neon Auth redirects to after Discord/Google sign-in.
bool isOAuthCallback(Uri uri) => uri.scheme == 'plated' && uri.host == 'auth';

/// Extracts the session cookie Better Auth appends to the OAuth callback
/// redirect (`?cookie=…`), or null if absent.
String? extractOAuthSessionCookie(Uri uri) {
  if (!isOAuthCallback(uri)) return null;
  final cookie = uri.queryParameters['cookie']?.trim();
  if (cookie == null || cookie.isEmpty) return null;
  return cookie;
}

/// Extracts a validated invite code from an invite-link [uri], or returns
/// null if the URI is not a Plated join link or carries no valid code.
String? extractInviteCode(Uri uri) {
  final isHttpsJoin =
      uri.scheme == 'https' &&
      uri.host == 'platedapp.vercel.app' &&
      uri.path == '/join';
  final isAppJoin = uri.scheme == 'plated' && uri.host == 'join';
  if (!isHttpsJoin && !isAppJoin) return null;

  final raw = uri.queryParameters['code']?.trim().toUpperCase();
  if (raw == null || !RegExp(r'^[A-Z0-9]{4,12}$').hasMatch(raw)) {
    return null;
  }
  return raw;
}
