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
}
