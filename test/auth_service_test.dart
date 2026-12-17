import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:castiron/features/sync/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

String makeJwt(int expiresAtSeconds) {
  String seg(Object value) =>
      base64Url.encode(utf8.encode(json.encode(value))).replaceAll('=', '');
  return '${seg({'alg': 'EdDSA', 'typ': 'JWT'})}.'
      '${seg({'sub': 'user-1', 'exp': expiresAtSeconds})}.signature';
}

const testBaseUrl = 'https://auth.example.com/neondb/auth';
const sessionCookie =
    '__Secure-neon-auth.session_token=session-abc; HttpOnly; Path=/';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int nowSeconds;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  });

  AuthService serviceWith(MockClient client) =>
      AuthService(httpClient: client, baseUrl: testBaseUrl);

  test('signIn captures the session cookie and persists the user', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/neondb/auth/sign-in/email');
      final body = json.decode(request.body) as Map<String, dynamic>;
      expect(body['email'], 'cook@example.com');
      expect(body['password'], 'secret-password');
      return http.Response(
        json.encode({
          'token': 'session-abc',
          'user': {'id': 'user-1', 'email': 'cook@example.com', 'name': 'Cook'},
        }),
        200,
        headers: {'set-cookie': sessionCookie},
      );
    });

    final service = serviceWith(client);
    final user = await service.signIn('cook@example.com', 'secret-password');

    expect(user.id, 'user-1');
    expect(user.email, 'cook@example.com');
    expect(service.isSignedIn, isTrue);

    final restored = serviceWith(client);
    final restoredUser = await restored.restore();
    expect(restoredUser?.email, 'cook@example.com');
    expect(restored.isSignedIn, isTrue);
  });

  test('getAccessToken fetches and caches the JWT until near expiry', () async {
    var tokenCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/sign-in/email')) {
        return http.Response(
          json.encode({
            'user': {'id': 'user-1', 'email': 'cook@example.com'},
          }),
          200,
          headers: {'set-cookie': sessionCookie},
        );
      }
      if (request.url.path.endsWith('/token')) {
        tokenCalls++;
        expect(request.headers['cookie'], contains('session_token='));
        return http.Response(
          json.encode({'token': makeJwt(nowSeconds + 900)}),
          200,
        );
      }
      return http.Response('not found', 404);
    });

    final service = serviceWith(client);
    await service.signIn('cook@example.com', 'secret-password');

    final first = await service.getAccessToken();
    final second = await service.getAccessToken();

    expect(first, second);
    expect(tokenCalls, 1);
  });

  test('getAccessToken refetches a JWT that is about to expire', () async {
    var tokenCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/sign-in/email')) {
        return http.Response(
          json.encode({
            'user': {'id': 'user-1', 'email': 'cook@example.com'},
          }),
          200,
          headers: {'set-cookie': sessionCookie},
        );
      }
      tokenCalls++;
      // Expires in 10s, inside the 30s refresh buffer.
      return http.Response(
        json.encode({'token': makeJwt(nowSeconds + 10)}),
        200,
      );
    });

    final service = serviceWith(client);
    await service.signIn('cook@example.com', 'secret-password');
    await service.getAccessToken();
    await service.getAccessToken();

    expect(tokenCalls, 2);
  });

  test('signUp sends name and an Origin header', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/neondb/auth/sign-up/email');
      expect(request.headers.values, contains('https://auth.example.com'));
      final body = json.decode(request.body) as Map<String, dynamic>;
      expect(body['name'], 'Cook');
      expect(body['email'], 'cook@example.com');
      return http.Response(
        json.encode({
          'user': {'id': 'user-2', 'email': 'cook@example.com', 'name': 'Cook'},
        }),
        200,
        headers: {'set-cookie': sessionCookie},
      );
    });

    final user = await serviceWith(client)
        .signUp('Cook', 'cook@example.com', 'secret-password');
    expect(user.id, 'user-2');
  });

  test('signUp without a session cookie reports email verification', () async {
    final client = MockClient((request) async {
      return http.Response(
        json.encode({
          'user': {'id': 'user-3', 'email': 'cook@example.com'},
        }),
        200,
      );
    });

    await expectLater(
      serviceWith(client).signUp('Cook', 'cook@example.com', 'secret-password'),
      throwsA(
        isA<AuthException>().having(
          (e) => e.message,
          'message',
          contains('verify'),
        ),
      ),
    );
  });

  test('signInWithIdToken posts the provider ID token', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/neondb/auth/sign-in/social');
      final body = json.decode(request.body) as Map<String, dynamic>;
      expect(body['provider'], 'google');
      expect(body['idToken'], {'token': 'google-id-token'});
      return http.Response(
        json.encode({
          'user': {'id': 'user-9', 'email': 'cook@gmail.com'},
        }),
        200,
        headers: {'set-cookie': sessionCookie},
      );
    });

    final user = await serviceWith(client)
        .signInWithIdToken('google', 'google-id-token');
    expect(user.id, 'user-9');
    expect(user.email, 'cook@gmail.com');
  });

  test('getSocialAuthorizationUrl returns the provider URL', () async {
    final client = MockClient((request) async {
      final body = json.decode(request.body) as Map<String, dynamic>;
      expect(body['provider'], 'discord');
      expect(body['callbackURL'], 'castiron://auth/callback');
      return http.Response(
        json.encode({'url': 'https://discord.com/oauth2/authorize?...'}),
        200,
      );
    });

    final url = await serviceWith(client).getSocialAuthorizationUrl('discord');
    expect(url, startsWith('https://discord.com/'));
  });

  test('getSocialAuthorizationUrl surfaces server errors', () async {
    final client = MockClient((request) async {
      return http.Response(json.encode({'error': 'Invalid callbackURL'}), 403);
    });

    await expectLater(
      serviceWith(client).getSocialAuthorizationUrl('discord'),
      throwsA(
        isA<AuthException>().having(
          (e) => e.message,
          'message',
          contains('Invalid callbackURL'),
        ),
      ),
    );
  });

  test('completeOAuthWithCookie loads the user and persists', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/neondb/auth/get-session');
      expect(request.headers['cookie'], contains('session_token=abc'));
      return http.Response(
        json.encode({
          'session': {'id': 'sess-1'},
          'user': {'id': 'user-7', 'email': 'cook@discord.gg', 'name': 'Cook'},
        }),
        200,
      );
    });

    final service = serviceWith(client);
    final user = await service.completeOAuthWithCookie(
      '__Secure-neon-auth.session_token=abc; HttpOnly; Path=/',
    );

    expect(user.email, 'cook@discord.gg');
    expect(service.isSignedIn, isTrue);

    final restored = serviceWith(client);
    expect((await restored.restore())?.id, 'user-7');
  });

  test('signIn surfaces the server error message', () async {
    final client = MockClient((request) async {
      return http.Response(
        json.encode({'message': 'Invalid email or password'}),
        401,
      );
    });

    await expectLater(
      serviceWith(client).signIn('cook@example.com', 'wrong-password'),
      throwsA(
        isA<AuthException>().having(
          (e) => e.message,
          'message',
          'Invalid email or password',
        ),
      ),
    );
  });
}
