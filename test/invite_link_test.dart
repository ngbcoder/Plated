import 'package:flutter_test/flutter_test.dart';
import 'package:castiron/features/sync/invite_link.dart';

void main() {
  group('extractInviteCode', () {
    test('accepts the https App Link and normalizes to uppercase', () {
      final uri = Uri.parse('https://castironapp.vercel.app/join?code=t7e2et');
      expect(extractInviteCode(uri), 'T7E2ET');
    });

    test('accepts the castiron://join fallback deep link', () {
      final uri = Uri.parse('castiron://join?code=AB12CD');
      expect(extractInviteCode(uri), 'AB12CD');
    });

    test('rejects other hosts and paths', () {
      expect(
        extractInviteCode(Uri.parse('https://example.com/join?code=AB12CD')),
        isNull,
      );
      expect(
        extractInviteCode(
          Uri.parse('https://castironapp.vercel.app/api/sync?code=AB12CD'),
        ),
        isNull,
      );
      expect(
        extractInviteCode(Uri.parse('castiron://recipes?code=AB12CD')),
        isNull,
      );
    });

    test('extracts the OAuth session cookie from castiron://auth', () {
      final uri = Uri(
        scheme: 'castiron',
        host: 'auth',
        path: '/callback',
        queryParameters: {
          'cookie': '__Secure-neon-auth.session_token=abc; HttpOnly',
        },
      );
      expect(isOAuthCallback(uri), isTrue);
      expect(
        extractOAuthSessionCookie(uri),
        '__Secure-neon-auth.session_token=abc; HttpOnly',
      );
      expect(
        extractOAuthSessionCookie(Uri.parse('castiron://auth/callback')),
        isNull,
      );
      expect(
        extractOAuthSessionCookie(Uri.parse('castiron://join?code=AB12CD')),
        isNull,
      );
    });

    test('extractFirstUrl pulls links out of shared prose', () {
      expect(
        extractFirstUrl('try this https://example.com/r?a=1 please'),
        'https://example.com/r?a=1',
      );
      expect(
        extractFirstUrl('look: (https://example.com/x).'),
        'https://example.com/x',
      );
      expect(extractFirstUrl('no link here'), isNull);
    });

    test('rejects missing, short, or non-alphanumeric codes', () {
      expect(
        extractInviteCode(Uri.parse('https://castironapp.vercel.app/join')),
        isNull,
      );
      expect(
        extractInviteCode(
          Uri.parse('https://castironapp.vercel.app/join?code=AB1'),
        ),
        isNull,
      );
      expect(
        extractInviteCode(
          Uri.parse('https://castironapp.vercel.app/join?code=<script>'),
        ),
        isNull,
      );
    });
  });
}
