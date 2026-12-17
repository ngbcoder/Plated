import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:castiron/features/sync/household_service.dart';

void main() {
  const baseUrl = 'https://castironapp.vercel.app';

  test('createInvite posts householdId with bearer token', () async {
    final client = MockClient((request) async {
      expect(request.url.toString(), '$baseUrl/api/household/invite');
      expect(request.headers['Authorization'], 'Bearer tok-1');
      final body = json.decode(request.body) as Map<String, dynamic>;
      expect(body['householdId'], 'hh-1');
      return http.Response(
        json.encode({
          'code': 'ABC123',
          'householdId': 'hh-1',
          'joinUrl': 'https://castironapp.vercel.app/join?code=ABC123',
        }),
        200,
      );
    });

    final invite = await HouseholdService(httpClient: client).createInvite(
      accessToken: 'tok-1',
      householdId: 'hh-1',
      syncBaseUrl: baseUrl,
    );

    expect(invite.code, 'ABC123');
    expect(invite.joinUrl, contains('/join?code=ABC123'));
  });

  test('createInvite surfaces server errors', () async {
    final client = MockClient((request) async {
      return http.Response(
        json.encode({'error': 'Not a member of this household'}),
        403,
      );
    });

    await expectLater(
      HouseholdService(httpClient: client).createInvite(
        accessToken: 'tok-1',
        householdId: 'hh-1',
        syncBaseUrl: baseUrl,
      ),
      throwsA(
        isA<HouseholdException>().having(
          (e) => e.message,
          'message',
          'Not a member of this household',
        ),
      ),
    );
  });

  test('joinHousehold returns the joined householdId', () async {
    final client = MockClient((request) async {
      expect(request.url.toString(), '$baseUrl/api/household/join');
      final body = json.decode(request.body) as Map<String, dynamic>;
      expect(body['code'], 'ABC123');
      return http.Response(
        json.encode({'householdId': 'hh-9', 'joined': true}),
        200,
      );
    });

    final householdId = await HouseholdService(
      httpClient: client,
    ).joinHousehold(accessToken: 'tok-2', code: 'ABC123', syncBaseUrl: baseUrl);

    expect(householdId, 'hh-9');
  });

  test('joinHousehold surfaces invalid-code errors', () async {
    final client = MockClient((request) async {
      return http.Response(
        json.encode({'error': 'Invalid or expired invite code'}),
        400,
      );
    });

    await expectLater(
      HouseholdService(httpClient: client).joinHousehold(
        accessToken: 'tok-2',
        code: 'ZZZZZZ',
        syncBaseUrl: baseUrl,
      ),
      throwsA(
        isA<HouseholdException>().having(
          (e) => e.message,
          'message',
          contains('Invalid or expired'),
        ),
      ),
    );
  });
}
