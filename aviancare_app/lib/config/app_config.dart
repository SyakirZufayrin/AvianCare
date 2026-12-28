/// Build-time configuration. No secrets belong in this file: pass them with
/// `--dart-define=NAME=value`, or enter them inside the app.
class AppConfig {
  /// Firebase Realtime Database used by the ESP32E firmware.
  static const firebaseDbUrl = String.fromEnvironment('FIREBASE_DB_URL');

  /// Must match the path in the ESP32E firmware (`sendToFirebase`).
  static const coopPath = 'coops/coop1/current';

  /// Firebase console > Project settings > Web API key. When set, accounts use
  /// Firebase Authentication; when empty, they are stored on this device.
  static const firebaseWebApiKey = String.fromEnvironment(
    'FIREBASE_WEB_API_KEY',
  );

  static const geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const geminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );
}
