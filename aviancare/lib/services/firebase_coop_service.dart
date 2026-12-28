import 'dart:async';
import 'dart:convert';
import 'dart:io';

class FirebaseCoopSnapshot {
  final double temperature;
  final double humidity;
  final bool tempOk;
  final double feedLevel;
  final bool feedOk;
  final double waterLevel;
  final bool waterOk;
  final double ammoniaLevel;
  final bool ammoniaOk;
  final bool fanOn;
  final bool pumpOn;
  final int uptimeSec;

  const FirebaseCoopSnapshot({
    required this.temperature,
    required this.humidity,
    required this.tempOk,
    required this.feedLevel,
    required this.feedOk,
    required this.waterLevel,
    required this.waterOk,
    required this.ammoniaLevel,
    required this.ammoniaOk,
    required this.fanOn,
    required this.pumpOn,
    required this.uptimeSec,
  });

  factory FirebaseCoopSnapshot.fromJson(Map<String, dynamic> json) {
    return FirebaseCoopSnapshot(
      temperature: (json['temperature'] as num?)?.toDouble() ?? 0.0,
      humidity: (json['humidity'] as num?)?.toDouble() ?? 0.0,
      tempOk: (json['tempOk'] as bool?) ?? true,
      feedLevel: (json['feedLevel'] as num?)?.toDouble() ?? 0.0,
      feedOk: (json['feedOk'] as bool?) ?? true,
      waterLevel: (json['waterLevel'] as num?)?.toDouble() ?? 0.0,
      waterOk: (json['waterOk'] as bool?) ?? true,
      ammoniaLevel: (json['ammoniaLevel'] as num?)?.toDouble() ?? 0.0,
      ammoniaOk: (json['ammoniaOk'] as bool?) ?? false,
      fanOn: (json['fanOn'] as bool?) ?? false,
      pumpOn: (json['pumpOn'] as bool?) ?? false,
      uptimeSec: (json['uptimeSec'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Connects directly to Firebase Realtime Database over HTTPS REST/Polling
/// using Dart's built-in HttpClient (no google-services.json setup needed).
class FirebaseCoopService {
  HttpClient? _client;
  Timer? _pollTimer;
  bool _active = false;

  Uri _buildEndpoint(String baseUrl, String authToken) {
    var clean = baseUrl.trim();
    while (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    final path = '$clean/coops/coop1/current.json';
    if (authToken.trim().isNotEmpty) {
      return Uri.parse('$path?auth=${Uri.encodeQueryComponent(authToken.trim())}');
    }
    return Uri.parse(path);
  }

  Future<FirebaseCoopSnapshot?> fetchOnce({
    required String databaseUrl,
    String authToken = '',
  }) async {
    final client = _client ??= HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    final uri = _buildEndpoint(databaseUrl, authToken);
    final req = await client.getUrl(uri);
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('Firebase HTTP ${res.statusCode}: $body', uri: uri);
    }
    final decoded = jsonDecode(body);
    if (decoded == null) return null;
    if (decoded is Map<String, dynamic>) {
      return FirebaseCoopSnapshot.fromJson(decoded);
    }
    if (decoded is Map) {
      return FirebaseCoopSnapshot.fromJson(Map<String, dynamic>.from(decoded));
    }
    return null;
  }

  void startPolling({
    required String databaseUrl,
    String authToken = '',
    Duration interval = const Duration(seconds: 3),
    required void Function(FirebaseCoopSnapshot? snapshot) onData,
    required void Function(Object error) onError,
  }) {
    stop();
    _active = true;

    Future<void> poll() async {
      if (!_active) return;
      try {
        final snap = await fetchOnce(
          databaseUrl: databaseUrl,
          authToken: authToken,
        );
        if (_active) onData(snap);
      } catch (e) {
        if (_active) onError(e);
      }
    }

    poll();
    _pollTimer = Timer.periodic(interval, (_) => poll());
  }

  void stop() {
    _active = false;
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void dispose() {
    stop();
    _client?.close(force: true);
    _client = null;
  }
}
