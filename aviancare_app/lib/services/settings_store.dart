import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../models/models.dart';

/// Device-wide settings.
class SettingsStore {
  SettingsStore(this.prefs);
  final SharedPreferences prefs;

  SourceMode get mode => prefs.getString('source.mode') == 'firebase'
      ? SourceMode.firebase
      : SourceMode.demo;
  String get databaseUrl =>
      prefs.getString('source.url') ?? AppConfig.firebaseDbUrl;
  String get databaseSecret => prefs.getString('source.secret') ?? '';

  Future<void> saveSource(
    SourceMode mode, {
    String? url,
    String? secret,
  }) async {
    await prefs.setString('source.mode', mode.name);
    if (url != null) await prefs.setString('source.url', url.trim());
    if (secret != null) await prefs.setString('source.secret', secret.trim());
  }

  bool get popupsEnabled => prefs.getBool('alerts.popups') ?? true;
  Future<void> setPopups(bool v) => prefs.setBool('alerts.popups', v);

  String get geminiKey =>
      prefs.getString('gemini.key') ?? AppConfig.geminiApiKey;
  Future<void> setGeminiKey(String v) => v.trim().isEmpty
      ? prefs.remove('gemini.key')
      : prefs.setString('gemini.key', v.trim());
}
