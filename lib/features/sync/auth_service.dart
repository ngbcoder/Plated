import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// A signed-in Neon Auth (Managed Better Auth) user.
class AuthUser {
  const AuthUser({required this.id, required this.email, this.name});

  final String id;
  final String email;
  final String? name;
}

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Talks to Neon Managed Better Auth over its REST endpoints.
///
/// Sign-in/sign-up return a session cookie; the JWT plugin's `/token`
/// endpoint (falling back to the `set-auth-jwt` header from `/get-session`)
/// exchanges that session for a short-lived (15 min) EdDSA access token
/// that the sync edge API verifies against the Neon Auth JWKS.
class AuthService {
  AuthService({http.Client? httpClient, String? baseUrl})
    : _client = httpClient ?? http.Client(),
      baseUrl = (baseUrl ?? defaultBaseUrl).replaceAll(RegExp(r'/+$'), '');

  static const String defaultBaseUrl =
      'https://ep-ancient-darkness-aqmgruiy.neonauth.c-8.us-east-1.aws.neon.tech/neondb/auth';

  static const String _keyCookie = 'castiron_auth_session_cookie';
  static const String _keyUserId = 'castiron_auth_user_id';
  static const String _keyEmail = 'castiron_auth_email';
  static const String _keyName = 'castiron_auth_name';

  /// Cookie names Better Auth / Neon Auth have used for the session cookie.
  static const List<String> _sessionCookieNames = [
    '__Secure-neon-auth.session_token',
    'neon-auth.session_token',
    'better-auth.session_token',
  ];

  final http.Client _client;
  final String baseUrl;

  String? _cookie;
  AuthUser? _currentUser;
  String? _cachedJwt;
  DateTime? _cachedJwtExpiry;

  AuthUser? get currentUser => _currentUser;
  bool get isSignedIn => _currentUser != null && _cookie != null;

  String get _origin => Uri.parse(baseUrl).origin;

  Map<String, String> _jsonHeaders({String? cookie}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      // Better Auth rejects sign-up/sign-in without an Origin header.
      'Origin': _origin,
    };
    if (cookie != null) headers['Cookie'] = cookie;
    return headers;
  }

  /// Restores a persisted session (if any) without hitting the network.
  /// A stale session is detected later when a token request fails.
  Future<AuthUser?> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final cookie = prefs.getString(_keyCookie);
    final id = prefs.getString(_keyUserId);
    final email = prefs.getString(_keyEmail);
    if (cookie == null || id == null || email == null) return null;
    _cookie = cookie;
    _currentUser = AuthUser(
      id: id,
      email: email,
      name: prefs.getString(_keyName),
    );
    return _currentUser;
  }

  Future<AuthUser> signIn(String email, String password) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/sign-in/email'),
      headers: _jsonHeaders(),
      body: json.encode({'email': email.trim(), 'password': password}),
    );
    return _handleAuthResponse(response, isSignUp: false);
  }

  Future<AuthUser> signUp(String name, String email, String password) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/sign-up/email'),
      headers: _jsonHeaders(),
      body: json.encode({
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
      }),
    );
    return _handleAuthResponse(response, isSignUp: true);
  }

  /// Signs in with a provider ID token obtained natively on-device
  /// (Google Sign-In). Better Auth verifies the token with the provider
  /// and returns the same session cookie + user shape as email sign-in.
  Future<AuthUser> signInWithIdToken(String provider, String idToken) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/sign-in/social'),
      headers: _jsonHeaders(),
      body: json.encode({
        'provider': provider,
        'idToken': {'token': idToken},
      }),
    );
    return _handleAuthResponse(response, isSignUp: false);
  }

  /// Asks Neon Auth for the browser authorization URL for [provider]
  /// (used for Discord). The browser flow lands back in the app via the
  /// `castiron://auth/callback` deep link, which must be a trusted
  /// callback in Neon Auth (see InviteLinkGate / completeOAuthWithCookie).
  Future<String> getSocialAuthorizationUrl(String provider) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/sign-in/social'),
      headers: _jsonHeaders(),
      body: json.encode({
        'provider': provider,
        'callbackURL': 'castiron://auth/callback',
      }),
    );
    final body = _decodeJson(response.body);
    if (response.statusCode == 200) {
      final url = body?['url'] as String?;
      if (url != null && url.isNotEmpty) return url;
    }
    throw AuthException(
      body?['error'] as String? ??
          body?['message'] as String? ??
          'Social sign-in is unavailable (HTTP ${response.statusCode}).',
    );
  }

  /// Completes a browser OAuth flow handed back via deep link. The
  /// session cookie arrives in the redirect's `cookie` query parameter
  /// (appended by Better Auth's mobile/Expo callback handling); we store
  /// it and load the user from `/get-session`.
  Future<AuthUser> completeOAuthWithCookie(String rawCookie) async {
    final cookie =
        _extractSessionCookie(rawCookie) ?? rawCookie.split(';').first.trim();
    if (!cookie.contains('=')) {
      throw const AuthException(
        'The sign-in redirect did not include a session. '
        'Please try email sign-in.',
      );
    }
    _cookie = cookie;
    _cachedJwt = null;
    _cachedJwtExpiry = null;

    final response = await _client.get(
      Uri.parse('$baseUrl/get-session'),
      headers: _jsonHeaders(cookie: cookie),
    );
    final body = response.statusCode == 200 ? _decodeJson(response.body) : null;
    final userJson =
        (body?['user'] as Map<String, dynamic>?) ??
        (body != null && body.containsKey('email') ? body : null);
    if (userJson == null) {
      await _clearSession();
      throw const AuthException(
        'Browser sign-in finished, but no session could be established. '
        'Please try email sign-in.',
      );
    }
    _currentUser = AuthUser(
      id: userJson['id'] as String? ?? '',
      email: userJson['email'] as String? ?? '',
      name: userJson['name'] as String?,
    );
    await _persistSession();
    return _currentUser!;
  }

  Future<void> signOut() async {
    final cookie = _cookie;
    if (cookie != null) {
      try {
        await _client.post(
          Uri.parse('$baseUrl/sign-out'),
          headers: _jsonHeaders(cookie: cookie),
        );
      } catch (_) {
        // Clear locally either way; the session will expire server-side.
      }
    }
    await _clearSession();
  }

  /// Returns a JWT access token for the sync API, refreshing it when the
  /// cached one is expired (or within 30 seconds of expiring).
  Future<String> getAccessToken() async {
    final cookie = _cookie;
    if (cookie == null) {
      throw const AuthException('Not signed in.');
    }
    final cached = _cachedJwt;
    final expiry = _cachedJwtExpiry;
    if (cached != null &&
        expiry != null &&
        expiry.isAfter(DateTime.now().add(const Duration(seconds: 30)))) {
      return cached;
    }

    final response = await _client.get(
      Uri.parse('$baseUrl/token'),
      headers: {
        ..._jsonHeaders(cookie: cookie),
        'Content-Type': 'application/json',
      },
    );
    if (response.statusCode == 200) {
      final body = _decodeJson(response.body);
      final token = body?['token'] as String?;
      if (token != null && token.isNotEmpty) {
        return _cacheJwt(token);
      }
    }

    // Fallback: /get-session carries a fresh JWT in the set-auth-jwt header.
    final sessionResponse = await _client.get(
      Uri.parse('$baseUrl/get-session'),
      headers: {
        ..._jsonHeaders(cookie: cookie),
        'Content-Type': 'application/json',
      },
    );
    final headerJwt = sessionResponse.headers['set-auth-jwt'];
    if (sessionResponse.statusCode == 200 &&
        headerJwt != null &&
        headerJwt.isNotEmpty) {
      return _cacheJwt(headerJwt);
    }
    if (sessionResponse.statusCode == 200 &&
        sessionResponse.body.trim() == 'null') {
      await _clearSession();
      throw const AuthException('Session expired. Please sign in again.');
    }
    throw AuthException(
      'Could not get an access token (HTTP ${response.statusCode}). '
      'Please sign in again.',
    );
  }

  Future<AuthUser> _handleAuthResponse(
    http.Response response, {
    required bool isSignUp,
  }) async {
    final body = _decodeJson(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = body?['message'] as String?;
      throw AuthException(
        message ??
            (isSignUp
                ? 'Sign-up failed (HTTP ${response.statusCode}).'
                : 'Sign-in failed (HTTP ${response.statusCode}).'),
      );
    }

    final userJson = (body?['user'] as Map<String, dynamic>?) ?? body;
    final user = AuthUser(
      id: userJson?['id'] as String? ?? '',
      email: userJson?['email'] as String? ?? '',
      name: userJson?['name'] as String?,
    );

    final cookie =
        _extractSessionCookie(response.headers['set-cookie']) ??
        _cookieFromBodyToken(body);
    if (cookie == null) {
      // e.g. email verification is required before a session is created.
      throw AuthException(
        isSignUp
            ? 'Account created. Check your email to verify, then sign in.'
            : 'Signed in, but no session was returned. Try again.',
      );
    }

    _cookie = cookie;
    _currentUser = user;
    _cachedJwt = null;
    _cachedJwtExpiry = null;
    await _persistSession();
    return user;
  }

  String _cacheJwt(String token) {
    _cachedJwt = token;
    _cachedJwtExpiry = _jwtExpiry(token);
    return token;
  }

  DateTime? _jwtExpiry(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      var segment = parts[1].replaceAll('-', '+').replaceAll('_', '/');
      while (segment.length % 4 != 0) {
        segment += '=';
      }
      final payload = json.decode(utf8.decode(base64.decode(segment)));
      final exp = (payload as Map<String, dynamic>)['exp'];
      if (exp is int) return DateTime.fromMillisecondsSinceEpoch(exp * 1000);
      if (exp is num) {
        return DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
      }
    } catch (_) {
      // Unparseable token: treat as non-cacheable.
    }
    return null;
  }

  String? _extractSessionCookie(String? setCookie) {
    if (setCookie == null || setCookie.isEmpty) return null;
    for (final name in _sessionCookieNames) {
      final match = RegExp('${RegExp.escape(name)}=([^;]+)')
          .firstMatch(setCookie);
      if (match != null) return '$name=${match.group(1)}';
    }
    // Generic fallback: first name=value pair before the first ';'.
    final pair = setCookie.split(';').first.trim().split(', ').last.trim();
    if (pair.contains('=')) return pair;
    return null;
  }

  String? _cookieFromBodyToken(Map<String, dynamic>? body) {
    final token = body?['token'] as String?;
    if (token == null || token.isEmpty) return null;
    return '__Secure-neon-auth.session_token=$token';
  }

  Map<String, dynamic>? _decodeJson(String body) {
    try {
      final decoded = json.decode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // Non-JSON body.
    }
    return null;
  }

  Future<void> _persistSession() async {
    final prefs = await SharedPreferences.getInstance();
    final user = _currentUser;
    await prefs.setString(_keyCookie, _cookie ?? '');
    if (user != null) {
      await prefs.setString(_keyUserId, user.id);
      await prefs.setString(_keyEmail, user.email);
      if (user.name != null) {
        await prefs.setString(_keyName, user.name!);
      }
    }
  }

  Future<void> _clearSession() async {
    _cookie = null;
    _currentUser = null;
    _cachedJwt = null;
    _cachedJwtExpiry = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyCookie);
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyEmail);
    await prefs.remove(_keyName);
  }
}

/// Singleton [AuthService].
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

/// Currently signed-in user, or null. Restores any persisted session on
/// startup.
final authUserProvider = NotifierProvider<AuthNotifier, AuthUser?>(() {
  return AuthNotifier();
});

class AuthNotifier extends Notifier<AuthUser?> {
  AuthService get _service => ref.read(authServiceProvider);

  @override
  AuthUser? build() {
    _restore();
    return null;
  }

  Future<void> _restore() async {
    final user = await _service.restore();
    if (user != null) state = user;
  }

  Future<AuthUser> signIn(String email, String password) async {
    final user = await _service.signIn(email, password);
    state = user;
    return user;
  }

  Future<AuthUser> signUp(String name, String email, String password) async {
    final user = await _service.signUp(name, email, password);
    state = user;
    return user;
  }

  Future<AuthUser> signInWithIdToken(String provider, String idToken) async {
    final user = await _service.signInWithIdToken(provider, idToken);
    state = user;
    return user;
  }

  Future<String> socialAuthorizationUrl(String provider) {
    return _service.getSocialAuthorizationUrl(provider);
  }

  Future<AuthUser> completeOAuthWithCookie(String cookie) async {
    final user = await _service.completeOAuthWithCookie(cookie);
    state = user;
    return user;
  }

  Future<void> signOut() async {
    await _service.signOut();
    state = null;
  }

  Future<String> accessToken() => _service.getAccessToken();
}
