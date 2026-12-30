import 'dart:convert';

import 'package:aviancare/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Matcher failsWith(String text) => throwsA(
  isA<AuthException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  group('local accounts', () {
    late LocalAuthService auth;
    setUp(() async {
      auth = LocalAuthService(prefs, iterations: 10);
      await auth.register(
        fullName: 'Aina',
        email: 'Aina@Mail.com',
        phone: '+60 12-345 6789',
        password: 'password1',
      );
    });

    test('only the right password signs in, and it is never stored', () async {
      await auth.signOut();
      expect(await auth.restore(), isNull);
      await expectLater(
        auth.signIn('aina@mail.com', 'password2'),
        failsWith('Incorrect'),
      );
      await expectLater(
        auth.signIn('other@mail.com', 'password1'),
        failsWith('Incorrect'),
      );
      expect(
        (await auth.signIn('AINA@mail.com', 'password1')).fullName,
        'Aina',
      );
      expect((await auth.restore())!.email, 'aina@mail.com');
      for (final k in prefs.getKeys()) {
        expect('${prefs.get(k)}', isNot(contains('password1')));
      }
    });

    test(
      'an email can only be registered once',
      () => expectLater(
        auth.register(
          fullName: 'B',
          email: 'aina@mail.com',
          phone: '0123456789',
          password: 'password3',
        ),
        failsWith('already exists'),
      ),
    );

    test('change password', () async {
      final user = (await auth.restore())!;
      await expectLater(
        auth.changePassword(user, 'wrong', 'newpassword'),
        failsWith('current password'),
      );
      await auth.changePassword(user, 'password1', 'newpassword');
      await expectLater(
        auth.signIn(user.email, 'password1'),
        failsWith('Incorrect'),
      );
      await auth.signIn(user.email, 'newpassword');
    });

    test('reset needs the registered phone, in any format', () async {
      await expectLater(
        auth.resetWithPhone('aina@mail.com', '0199999999', 'newpassword'),
        failsWith('do not match'),
      );
      await auth.resetWithPhone('aina@mail.com', '0123456789', 'newpassword');
      await auth.signIn('aina@mail.com', 'newpassword');
    });
  });

  group('Firebase accounts', () {
    final calls = <String>[];
    http.Response ok(Map<String, Object> j) =>
        http.Response(jsonEncode(j), 200);
    late FirebaseAuthService auth;
    setUp(() {
      calls.clear();
      auth = FirebaseAuthService(
        prefs,
        'key',
        client: MockClient((req) async {
          final op = req.url.path.split(':').last;
          calls.add(op);
          final body = jsonDecode(req.body) as Map;
          if (op == '/v1/token') {
            return ok({
              'id_token': 'fresh',
              'refresh_token': 'r2',
              'expires_in': '3600',
            });
          }
          if (body['password'] == 'bad') {
            return http.Response(
              '{"error":{"message":"INVALID_LOGIN_CREDENTIALS"}}',
              400,
            );
          }
          return ok({
            'localId': 'u1',
            'idToken': 'first',
            'refreshToken': 'r1',
            'expiresIn': '3600',
            'displayName': 'Aina',
          });
        }),
      );
    });

    test('sign in, session restore and token refresh', () async {
      await expectLater(auth.signIn('a@b.co', 'bad'), failsWith('Incorrect'));
      expect((await auth.signIn('a@b.co', 'good')).fullName, 'Aina');
      expect(await auth.idToken(), 'first');

      final reopened = FirebaseAuthService(
        prefs,
        'key',
        client: MockClient(
          (_) async => ok({
            'id_token': 'fresh',
            'refresh_token': 'r2',
            'expires_in': '3600',
          }),
        ),
      );
      expect((await reopened.restore())!.id, 'u1');
      expect(await reopened.idToken(), 'fresh');
      await reopened.signOut();
      expect(await reopened.restore(), isNull);
      expect(await reopened.idToken(), isNull);
    });

    test('reset email and password change use the right calls', () async {
      final user = await auth.signIn('a@b.co', 'good');
      calls.clear();
      await auth.sendResetEmail('a@b.co');
      await auth.changePassword(user, 'good', 'better-password');
      expect(calls, ['sendOobCode', 'signInWithPassword', 'update']);
      await expectLater(
        auth.changePassword(user, 'bad', 'x'),
        failsWith('current password'),
      );
    });
  });

  group('FR-11: profile in Firebase', () {
    final db = <String, String>{};
    var online = true;
    FirebaseAuthService phone(SharedPreferences p) => FirebaseAuthService(
      p,
      'key',
      databaseUrl: () => 'https://db.test/',
      client: MockClient((req) async {
        if (req.url.host == 'db.test') {
          if (!online) throw http.ClientException('offline');
          if (req.url.queryParameters['auth'] != 'token') {
            return http.Response('{"error":"Permission denied"}', 401);
          }
          if (req.method == 'PUT') db[req.url.path] = req.body;
          return http.Response(db[req.url.path] ?? 'null', 200);
        }
        return http.Response(
          jsonEncode({
            'localId': 'u1',
            'idToken': 'token',
            'refreshToken': 'r',
            'expiresIn': '3600',
          }),
          200,
        );
      }),
    );
    Map<String, dynamic> stored() =>
        jsonDecode(db['/users/u1/profile.json']!) as Map<String, dynamic>;
    setUp(() {
      db.clear();
      online = true;
    });

    test('is sent on every change and read on another phone', () async {
      final auth = phone(prefs);
      final user = await auth.register(
        fullName: 'Aina',
        email: 'a@b.co',
        phone: '0123456789',
        password: 'password1',
      );
      expect(stored()['fullName'], 'Aina');
      await auth.saveProfile(user.copyWith(coopName: 'Reban Aina'));
      expect(stored()['coopName'], 'Reban Aina');
      expect(auth.isUnsynced('u1'), isFalse);
      expect('$db', isNot(contains('password1')));

      SharedPreferences.setMockInitialValues({});
      final other = phone(await SharedPreferences.getInstance());
      final there = await other.signIn('a@b.co', 'password1');
      expect(there.coopName, 'Reban Aina');
      expect(there.phone, '0123456789');
    });

    test('a change made offline is kept and sent later', () async {
      final auth = phone(prefs);
      final user = await auth.signIn('a@b.co', 'password1');
      online = false;
      final changed = user.copyWith(coopName: 'Reban Baru');
      await auth.saveProfile(changed);
      expect(auth.isUnsynced('u1'), isTrue);
      expect(auth.loadProfile('u1')!.coopName, 'Reban Baru');
      expect(stored()['coopName'], isNot('Reban Baru'));
      online = true;
      await auth.syncProfile(changed);
      expect(stored()['coopName'], 'Reban Baru');
      expect(auth.isUnsynced('u1'), isFalse);
    });

    test('signing in offline never replaces the profile in Firebase', () async {
      await phone(prefs).saveProfile(
        await phone(prefs)
            .signIn('a@b.co', 'password1')
            .then((u) => u.copyWith(coopName: 'Reban Aina')),
      );
      SharedPreferences.setMockInitialValues({});
      online = false;
      final other = phone(await SharedPreferences.getInstance());
      final user = await other.signIn('a@b.co', 'password1');
      online = true;
      expect((await other.syncProfile(user))!.coopName, 'Reban Aina');
      expect(stored()['coopName'], 'Reban Aina');
    });
  });
}
