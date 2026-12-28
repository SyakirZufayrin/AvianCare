import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// An error whose [message] can be shown to the user.
class AuthException implements Exception {
  final String message;
  const AuthException(this.message);
  @override
  String toString() => message;
}

abstract class AuthService {
  AuthService(this.prefs);
  final SharedPreferences prefs;

  /// True: a reset link is emailed. False: the phone number is verified.
  bool get resetsByEmail;

  Future<UserProfile?> restore();
  Future<UserProfile> signIn(String email, String password);
  Future<UserProfile> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  });
  Future<void> changePassword(
    UserProfile user,
    String current,
    String replacement,
  );
  Future<void> sendResetEmail(String email);
  Future<void> resetWithPhone(String email, String phone, String replacement);
  Future<void> signOut();

  /// Token for reading a protected Realtime Database, if there is one.
  Future<String?> idToken();

  Future<void> saveProfile(UserProfile p) =>
      prefs.setString('profile.${p.id}', jsonEncode(p.toJson()));

  UserProfile? loadProfile(String id) {
    final raw = prefs.getString('profile.$id');
    return raw == null
        ? null
        : UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
}

/// Accounts kept on this device. Passwords are stored as salted PBKDF2 hashes.
class LocalAuthService extends AuthService {
  LocalAuthService(super.prefs, {this.iterations = 10000});
  final int iterations;

  static const _session = 'auth.local.session';
  String _key(String email) => 'auth.local.${email.trim().toLowerCase()}';

  static String normalisePhone(String p) {
    final digits = p.replaceAll(RegExp(r'\D'), '');
    return digits.startsWith('60') ? digits.substring(1) : digits;
  }

  @override
  bool get resetsByEmail => false;

  Map<String, dynamic>? _account(String email) {
    final raw = prefs.getString(_key(email));
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> _store(String email, String id, String password) {
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    return prefs.setString(
      _key(email),
      jsonEncode({
        'id': id,
        'salt': base64Encode(salt),
        'iterations': iterations,
        'hash': base64Encode(_pbkdf2(password, salt, iterations)),
      }),
    );
  }

  static Uint8List _pbkdf2(String password, List<int> salt, int iterations) {
    final mac = Hmac(sha256, utf8.encode(password));
    var u = mac.convert([...salt, 0, 0, 0, 1]).bytes;
    final out = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i++) {
      u = mac.convert(u).bytes;
      for (var k = 0; k < out.length; k++) {
        out[k] ^= u[k];
      }
    }
    return out;
  }

  bool _matches(Map<String, dynamic> account, String password) {
    final expected = base64Decode(account['hash'] as String);
    final actual = _pbkdf2(
      password,
      base64Decode(account['salt'] as String),
      account['iterations'] as int,
    );
    var diff = 0;
    for (var i = 0; i < expected.length; i++) {
      diff |= expected[i] ^ actual[i];
    }
    return diff == 0;
  }

  @override
  Future<UserProfile?> restore() async {
    final id = prefs.getString(_session);
    return id == null ? null : loadProfile(id);
  }

  @override
  Future<UserProfile> signIn(String email, String password) async {
    final account = _account(email);
    final profile = account == null
        ? null
        : loadProfile(account['id'] as String);
    if (account == null || profile == null || !_matches(account, password)) {
      throw const AuthException('Incorrect email or password.');
    }
    await prefs.setString(_session, profile.id);
    return profile;
  }

  @override
  Future<UserProfile> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    if (_account(email) != null) {
      throw const AuthException('An account with this email already exists.');
    }
    final profile = UserProfile(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      fullName: fullName.trim(),
      email: email.trim().toLowerCase(),
      phone: phone.trim(),
    );
    await saveProfile(profile);
    await _store(email, profile.id, password);
    await prefs.setString(_session, profile.id);
    return profile;
  }

  @override
  Future<void> changePassword(
    UserProfile user,
    String current,
    String replacement,
  ) async {
    final account = _account(user.email);
    if (account == null || !_matches(account, current)) {
      throw const AuthException('Your current password is incorrect.');
    }
    await _store(user.email, user.id, replacement);
  }

  @override
  Future<void> resetWithPhone(
    String email,
    String phone,
    String replacement,
  ) async {
    final id = _account(email)?['id'] as String?;
    final stored = id == null ? null : loadProfile(id)?.phone;
    if (id == null ||
        stored == null ||
        stored.isEmpty ||
        normalisePhone(stored) != normalisePhone(phone)) {
      throw const AuthException('The email and phone number do not match.');
    }
    await _store(email, id, replacement);
  }

  @override
  Future<void> sendResetEmail(String email) =>
      throw const AuthException('Email reset needs Firebase accounts.');

  @override
  Future<void> signOut() => prefs.remove(_session);

  @override
  Future<String?> idToken() async => null;
}

/// Firebase Authentication (email/password) over its REST API.
class FirebaseAuthService extends AuthService {
  FirebaseAuthService(super.prefs, this.apiKey, {http.Client? client})
    : _client = client ?? http.Client();

  final String apiKey;
  final http.Client _client;
  String? _token;
  DateTime _expires = DateTime(0);

  static const _session = 'auth.firebase.session';
  static const _timeout = Duration(seconds: 15);

  @override
  bool get resetsByEmail => true;

  Future<Map<String, dynamic>> _post(Uri uri, Object body) async {
    final http.Response res;
    try {
      res = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } catch (_) {
      throw const AuthException(
        'Cannot reach the sign-in server. Check your internet connection.',
      );
    }
    Object? json;
    try {
      json = jsonDecode(res.body);
    } catch (_) {}
    if (res.statusCode == 200 && json is Map<String, dynamic>) return json;
    final error = json is Map ? json['error'] : null;
    final code = error is Map ? '${error['message']}' : '';
    throw AuthException(_describe(code));
  }

  static String _describe(String code) => switch (code.split(' ').first) {
    'EMAIL_EXISTS' => 'An account with this email already exists.',
    'EMAIL_NOT_FOUND' ||
    'INVALID_PASSWORD' ||
    'INVALID_LOGIN_CREDENTIALS' => 'Incorrect email or password.',
    'INVALID_EMAIL' => 'That email address is not valid.',
    'WEAK_PASSWORD' => 'Please choose a stronger password.',
    'USER_DISABLED' => 'This account has been disabled.',
    'TOO_MANY_ATTEMPTS_TRY_LATER' =>
      'Too many attempts. Please try again later.',
    'OPERATION_NOT_ALLOWED' =>
      'Email/password sign-in is not enabled in Firebase.',
    _ => 'Sign-in service error. Please try again.',
  };

  Future<Map<String, dynamic>> _account(String method, Object body) => _post(
    Uri.https('identitytoolkit.googleapis.com', '/v1/accounts:$method', {
      'key': apiKey,
    }),
    body,
  );

  Future<void> _remember(Map<String, dynamic> j, String id) async {
    _token = (j['idToken'] ?? j['id_token']) as String;
    final seconds = int.parse('${j['expiresIn'] ?? j['expires_in']}');
    _expires = DateTime.now().add(Duration(seconds: seconds - 60));
    await prefs.setString(
      _session,
      jsonEncode({
        'id': id,
        'refresh': j['refreshToken'] ?? j['refresh_token'],
      }),
    );
  }

  Map<String, dynamic>? get _saved {
    final raw = prefs.getString(_session);
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  @override
  Future<UserProfile?> restore() async {
    final id = _saved?['id'] as String?;
    return id == null ? null : loadProfile(id);
  }

  @override
  Future<UserProfile> signIn(String email, String password) async {
    final j = await _account('signInWithPassword', {
      'email': email.trim(),
      'password': password,
      'returnSecureToken': true,
    });
    final id = j['localId'] as String;
    await _remember(j, id);
    final name = j['displayName'] as String? ?? '';
    final profile =
        loadProfile(id) ??
        UserProfile(
          id: id,
          email: email.trim().toLowerCase(),
          fullName: name.isEmpty ? email.split('@').first : name,
        );
    await saveProfile(profile);
    return profile;
  }

  @override
  Future<UserProfile> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final j = await _account('signUp', {
      'email': email.trim(),
      'password': password,
      'displayName': fullName.trim(),
      'returnSecureToken': true,
    });
    final profile = UserProfile(
      id: j['localId'] as String,
      fullName: fullName.trim(),
      email: email.trim().toLowerCase(),
      phone: phone.trim(),
    );
    await saveProfile(profile);
    await _remember(j, profile.id);
    return profile;
  }

  @override
  Future<void> changePassword(
    UserProfile user,
    String current,
    String replacement,
  ) async {
    final Map<String, dynamic> login;
    try {
      login = await _account('signInWithPassword', {
        'email': user.email,
        'password': current,
        'returnSecureToken': true,
      });
    } on AuthException catch (e) {
      throw e.message.startsWith('Incorrect')
          ? const AuthException('Your current password is incorrect.')
          : e;
    }
    final j = await _account('update', {
      'idToken': login['idToken'],
      'password': replacement,
      'returnSecureToken': true,
    });
    await _remember(j, user.id);
  }

  @override
  Future<void> sendResetEmail(String email) async {
    try {
      await _account('sendOobCode', {
        'requestType': 'PASSWORD_RESET',
        'email': email.trim(),
      });
    } on AuthException catch (e) {
      // Do not reveal whether an address has an account.
      if (!e.message.startsWith('Incorrect')) rethrow;
    }
  }

  @override
  Future<void> resetWithPhone(String email, String phone, String p) =>
      throw const AuthException('Use the emailed reset link.');

  @override
  Future<void> signOut() async {
    _token = null;
    _expires = DateTime(0);
    await prefs.remove(_session);
  }

  @override
  Future<String?> idToken() async {
    if (_token != null && DateTime.now().isBefore(_expires)) return _token;
    final saved = _saved;
    if (saved == null) return null;
    final j = await _post(
      Uri.https('securetoken.googleapis.com', '/v1/token', {'key': apiKey}),
      {'grant_type': 'refresh_token', 'refresh_token': saved['refresh']},
    );
    await _remember(j, saved['id'] as String);
    return _token;
  }
}
