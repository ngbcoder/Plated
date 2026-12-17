import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The most recent household invite code received via an invite link
/// (`https://castironapp.vercel.app/join?code=XXXXXX` or `castiron://join?code=…`),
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

/// Extracts the first http(s) URL from shared [text] (share-sheet
/// payloads often wrap the link in extra prose), trimming trailing
/// punctuation that is rarely part of the URL.
String? extractFirstUrl(String text) {
  final match = RegExp(r'https?://[^\s<>"]+').firstMatch(text);
  if (match == null) return null;
  var url = match.group(0)!;
  while (url.isNotEmpty && '),.!?;:'.contains(url[url.length - 1])) {
    url = url.substring(0, url.length - 1);
  }
  return url.isEmpty ? null : url;
}

/// Whether [uri] is the OAuth browser-flow callback (`castiron://auth/…`)
/// that Neon Auth redirects to after Discord/Google sign-in.
bool isOAuthCallback(Uri uri) => uri.scheme == 'castiron' && uri.host == 'auth';

/// Extracts the session cookie Better Auth appends to the OAuth callback
/// redirect (`?cookie=…`), or null if absent.
String? extractOAuthSessionCookie(Uri uri) {
  if (!isOAuthCallback(uri)) return null;
  final cookie = uri.queryParameters['cookie']?.trim();
  if (cookie == null || cookie.isEmpty) return null;
  return cookie;
}

/// Extracts a validated invite code from an invite-link [uri], or returns
/// null if the URI is not a Castiron join link or carries no valid code.
String? extractInviteCode(Uri uri) {
  final isHttpsJoin =
      uri.scheme == 'https' &&
      uri.host == 'castironapp.vercel.app' &&
      uri.path == '/join';
  final isAppJoin =
      (uri.scheme == 'castiron' || uri.scheme == 'plated') &&
      uri.host == 'join';
  if (!isHttpsJoin && !isAppJoin) return null;

  final raw = uri.queryParameters['code']?.trim().toUpperCase();
  if (raw == null || !RegExp(r'^[A-Z0-9]{4,12}$').hasMatch(raw)) {
    return null;
  }
  return raw;
}
