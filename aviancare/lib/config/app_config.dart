/// Central configuration for AvianCare cloud & AI services.
/// Update these constants directly in code — no in-app setup required.
class AppConfig {
  /// Firebase Realtime Database URL (matches ESP32E firmware)
  static const String firebaseDbUrl = String.fromEnvironment('FIREBASE_DB_URL');

  /// Optional Firebase database auth/secret (leave empty in test mode)
  static const String firebaseAuth = '';

  /// Paste your Gemini API key from Google AI Studio (https://aistudio.google.com/apikey)
  /// or pass it via `--dart-define=GEMINI_API_KEY=...`
  static const String geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );
}
