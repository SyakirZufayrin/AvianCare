import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/app_config.dart';
import 'models/models.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'services/auth_service.dart';
import 'services/coop_source.dart';
import 'services/settings_store.dart';
import 'state/advisor_controller.dart';
import 'state/auth_controller.dart';
import 'state/coop_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final auth = AuthController(
    AppConfig.firebaseWebApiKey.isEmpty
        ? LocalAuthService(prefs)
        : FirebaseAuthService(prefs, AppConfig.firebaseWebApiKey),
  );
  await auth.restore();
  runApp(AvianCareApp(auth: auth, settings: SettingsStore(prefs)));
}

class AvianCareApp extends StatelessWidget {
  const AvianCareApp({
    super.key,
    required this.auth,
    required this.settings,
    this.createSource,
  });

  final AuthController auth;
  final SettingsStore settings;
  final SourceFactory? createSource;

  CoopSource _defaultSource(SourceMode mode) => switch (mode) {
    SourceMode.demo => SimulatedCoopSource(),
    SourceMode.firebase => FirebaseCoopSource(
      url: settings.databaseUrl,
      databaseSecret: settings.databaseSecret,
      idToken: auth.service.idToken,
    ),
  };

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AvianCare',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final user = auth.user;
        return user == null
            ? LoginScreen(auth: auth)
            : _Session(
                key: ValueKey(user.id),
                auth: auth,
                user: user,
                settings: settings,
                createSource: createSource ?? _defaultSource,
              );
      },
    ),
  );
}

/// Owns everything that belongs to one signed-in user.
class _Session extends StatefulWidget {
  const _Session({
    super.key,
    required this.auth,
    required this.user,
    required this.settings,
    required this.createSource,
  });
  final AuthController auth;
  final UserProfile user;
  final SettingsStore settings;
  final SourceFactory createSource;

  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> {
  late final _coop = CoopController(
    userId: widget.user.id,
    settings: widget.settings,
    createSource: widget.createSource,
  );
  late final _advisor = AdvisorController(
    userId: widget.user.id,
    settings: widget.settings,
  );

  @override
  void dispose() {
    _coop.dispose();
    _advisor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      MainShell(auth: widget.auth, coop: _coop, advisor: _advisor);
}
