import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_service.dart';

/// Obtains a Google ID token via native Google Sign-In, for exchange with
/// Neon Auth's `/sign-in/social` idToken endpoint.
///
/// Requires the Google **Web** OAuth client ID (the same client configured
/// in the Neon Auth Google provider), supplied at build/run time:
///
///   flutter run --dart-define=GOOGLE_WEB_CLIENT_ID=your-client-id.apps.googleusercontent.com
class GoogleIdTokenService {
  const GoogleIdTokenService();

  static const String _webClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  Future<String> getIdToken() async {
    if (_webClientId.isEmpty) {
      throw const AuthException(
        'Google sign-in is not configured in this build. '
        'Pass --dart-define=GOOGLE_WEB_CLIENT_ID=<your Google web client ID>.',
      );
    }
    final googleSignIn = GoogleSignIn.instance;
    await googleSignIn.initialize(serverClientId: _webClientId);
    try {
      final account = await googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException(
          'Google did not return an ID token. Please try again.',
        );
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthException('Google sign-in cancelled.');
      }
      throw AuthException('Google sign-in failed (${e.code.name}).');
    }
  }
}

final googleIdTokenServiceProvider = Provider<GoogleIdTokenService>((ref) {
  return const GoogleIdTokenService();
});
