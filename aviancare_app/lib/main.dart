import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/models.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'services/background_monitor.dart';
import 'services/factories.dart';
import 'services/notifier.dart';
import 'services/settings_store.dart';
import 'state/advisor_controller.dart';
import 'state/auth_controller.dart';
import 'state/coop_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BackgroundMonitor.takeOver();
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final auth = AuthController(createAuth(prefs));
  await auth.restore();
  final notifier = kIsWeb ? null : Notifier();
  await notifier?.init();
  runApp(
    AvianCareApp(
      auth: auth,
      settings: SettingsStore(prefs),
      notifier: notifier,
    ),
  );
}

class AvianCareApp extends StatelessWidget {
  const AvianCareApp({
    super.key,
    required this.auth,
    required this.settings,
    this.createSource,
    this.notifier,
  });

  final AuthController auth;
  final SettingsStore settings;
  final SourceFactory? createSource;

  /// Null where phone notifications are not available.
  final Notifier? notifier;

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
                notifier: notifier,
                createSource:
                    createSource ??
                    (mode) => createCoopSource(mode, settings, auth.service),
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
    required this.notifier,
  });
  final AuthController auth;
  final UserProfile user;
  final SettingsStore settings;
  final SourceFactory createSource;
  final Notifier? notifier;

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
  void initState() {
    super.initState();
    if (widget.notifier == null) return;
    _coop.addListener(_syncMonitor);
    _askPermission();
  }

  Future<void> _askPermission() async {
    await widget.notifier!.requestPermission();
    if (mounted) _syncMonitor();
  }

  void _syncMonitor() => BackgroundMonitor.sync(
    enabled: _coop.mode == SourceMode.firebase && widget.settings.popupsEnabled,
  );

  @override
  void dispose() {
    if (widget.notifier != null) BackgroundMonitor.sync(enabled: false);
    _coop.dispose();
    _advisor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MainShell(
    auth: widget.auth,
    coop: _coop,
    advisor: _advisor,
    notifier: widget.notifier,
  );
}
