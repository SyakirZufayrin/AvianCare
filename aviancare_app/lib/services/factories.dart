import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../models/models.dart';
import 'auth_service.dart';
import 'coop_source.dart';
import 'settings_store.dart';

// Shared by the app and the background monitor.

AuthService createAuth(SharedPreferences prefs) =>
    AppConfig.firebaseWebApiKey.isEmpty
    ? LocalAuthService(prefs)
    : FirebaseAuthService(
        prefs,
        AppConfig.firebaseWebApiKey,
        databaseUrl: () => SettingsStore(prefs).databaseUrl,
      );

CoopSource createCoopSource(
  SourceMode mode,
  SettingsStore settings,
  AuthService auth,
) => switch (mode) {
  SourceMode.demo => SimulatedCoopSource(),
  SourceMode.firebase => FirebaseCoopSource(
    url: settings.databaseUrl,
    databaseSecret: settings.databaseSecret,
    idToken: auth.idToken,
  ),
};
