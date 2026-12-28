import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/auth_service.dart';

class AuthController extends ChangeNotifier {
  AuthController(this.service);
  final AuthService service;

  UserProfile? _user;
  UserProfile? get user => _user;

  void _set(UserProfile? u) {
    _user = u;
    notifyListeners();
  }

  Future<void> restore() async => _set(await service.restore());

  Future<void> signIn(String email, String password) async =>
      _set(await service.signIn(email, password));

  Future<void> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async => _set(
    await service.register(
      fullName: fullName,
      email: email,
      phone: phone,
      password: password,
    ),
  );

  Future<void> updateProfile(UserProfile p) async {
    await service.saveProfile(p);
    _set(p);
  }

  Future<void> changePassword(String current, String replacement) =>
      service.changePassword(_user!, current, replacement);

  Future<void> signOut() async {
    await service.signOut();
    _set(null);
  }
}
