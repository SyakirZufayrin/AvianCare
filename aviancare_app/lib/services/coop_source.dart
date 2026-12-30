import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../logic/coop_rules.dart';
import '../models/models.dart';

class DeviceUpdate {
  final DeviceStatus status;

  /// Null when nothing new was received.
  final CoopReading? reading;

  /// Why the database cannot be reached, for display.
  final String? problem;

  const DeviceUpdate(this.status, {this.reading, this.problem});
}

/// Where coop readings come from. The rest of the app does not know whether
/// they are simulated or sent by the real ESP32.
abstract class CoopSource {
  void Function(DeviceUpdate update)? onUpdate;
  void start();
  Future<void> refresh();
  void coopCleaned() {}
  void dispose();
}

enum DemoScenario {
  normal('Normal day', 'All readings in the safe range'),
  hotWeather('Hot weather', '33.6°C, fan turns on'),
  poorHygiene('Poor hygiene', 'Ammonia at 27 ppm, fan turns on'),
  lowResources('Low feed and water', 'Pump refills the tank'),
  noAmmoniaSensor('No ammonia sensor', 'MQ-137 not installed yet'),
  deviceOffline('Device offline', 'ESP32 stops sending readings');

  const DemoScenario(this.label, this.detail);
  final String label;
  final String detail;
}

/// Imitates the ESP32E, including its automatic fan and pump control.
class SimulatedCoopSource extends CoopSource {
  SimulatedCoopSource({
    this.interval = const Duration(seconds: 3),
    Random? random,
  }) : _random = random ?? Random();

  final Duration interval;
  final Random _random;
  final _started = DateTime.now();
  Timer? _timer;

  DemoScenario _scenario = DemoScenario.normal;
  DemoScenario get scenario => _scenario;

  double _temp = 28.4, _hum = 66, _nh3 = 8.5, _feed = 78, _water = 84;
  double _tempBase = 28.4, _humBase = 66, _nh3Base = 8.5;
  bool _fan = false, _pump = false, _ammoniaHigh = false;

  void setScenario(DemoScenario s) {
    _scenario = s;
    final (temp, hum, nh3, feed, water) = switch (s) {
      DemoScenario.hotWeather => (33.6, 58.0, 11.0, 72.0, 65.0),
      DemoScenario.poorHygiene => (29.0, 76.0, 27.4, 64.0, 70.0),
      DemoScenario.lowResources => (28.8, 64.0, 10.2, 14.0, 18.0),
      _ => (28.4, 66.0, 8.5, 78.0, 84.0),
    };
    _temp = _tempBase = temp;
    _hum = _humBase = hum;
    _nh3 = _nh3Base = nh3;
    _feed = feed;
    _water = water;
    _emit();
  }

  @override
  void coopCleaned() {
    if (_scenario == DemoScenario.poorHygiene) {
      _scenario = DemoScenario.normal;
    }
    _nh3 = _nh3Base = 7.2;
    _emit();
  }

  double _drift(double value, double base, double noise) =>
      value + (base - value) * 0.2 + (_random.nextDouble() - 0.5) * noise;

  void _tick() {
    _temp = _drift(_temp, _tempBase, 0.3);
    _hum = _drift(_hum, _humBase, 1.2);
    _nh3 = _drift(_nh3, _nh3Base, 0.4);
    _feed = max(0, _feed - 0.02);
    _water = (_water + (_pump ? 4 : -0.05)).clamp(0, 100).toDouble();
    _emit();
  }

  void _emit() {
    if (_scenario == DemoScenario.deviceOffline) {
      onUpdate?.call(const DeviceUpdate(DeviceStatus.offline));
      return;
    }
    if (_scenario == DemoScenario.noAmmoniaSensor ||
        _nh3 < CoopRules.ammoniaFanOffBelow) {
      _ammoniaHigh = false;
    } else if (_nh3 >= CoopRules.ammoniaWarning) {
      _ammoniaHigh = true;
    }
    _fan = _temp > CoopRules.fanOnAbove || _ammoniaHigh;
    if (_water <= CoopRules.pumpOnAt) _pump = true;
    if (_water >= CoopRules.pumpOffAt) _pump = false;
    onUpdate?.call(
      DeviceUpdate(
        DeviceStatus.live,
        reading: CoopReading(
          temperature: _temp,
          humidity: _hum,
          ammonia: _scenario == DemoScenario.noAmmoniaSensor ? null : _nh3,
          feed: _feed,
          water: _water,
          fanOn: _fan,
          pumpOn: _pump,
          uptimeSec: DateTime.now().difference(_started).inSeconds,
        ),
      ),
    );
  }

  @override
  void start() {
    _emit();
    _timer = Timer.periodic(interval, (_) => _tick());
  }

  @override
  Future<void> refresh() async => _tick();

  @override
  void dispose() {
    _timer?.cancel();
    onUpdate = null;
  }
}

/// Reads what the ESP32E writes to Firebase Realtime Database.
///
/// Firebase keeps the last value forever, so receiving data does not prove the
/// device is running. The firmware's `uptimeSec` counter does: the device is
/// live while that number keeps changing.
class FirebaseCoopSource extends CoopSource {
  FirebaseCoopSource({
    required String url,
    this.databaseSecret = '',
    this.idToken,
    http.Client? client,
    this.interval = const Duration(seconds: 3),
    this.offlineAfter = const Duration(seconds: 20),
    DateTime Function()? now,
  }) : _url = url.trim().replaceAll(RegExp(r'/+$'), ''),
       _client = client ?? http.Client(),
       _now = now ?? DateTime.now;

  final String _url;
  final String databaseSecret;
  final Future<String?> Function()? idToken;
  final http.Client _client;
  final Duration interval;
  final Duration offlineAfter;
  final DateTime Function() _now;

  Timer? _timer;
  Future<void>? _inFlight;
  int? _lastUptime;
  bool _seenMoving = false;
  bool _disposed = false;
  late DateTime _lastChange = _now();
  late DateTime _lastSuccess = _now();

  /// Null when [url] is usable, otherwise the reason it is not.
  static String? validateUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.host.isEmpty) return 'Enter a full database URL.';
    final local = uri.host == 'localhost' || uri.host == '127.0.0.1';
    if (uri.scheme != 'https' && !local) {
      return 'The URL must start with https://';
    }
    return null;
  }

  @override
  void start() {
    refresh();
    _timer = Timer.periodic(interval, (_) => refresh());
  }

  @override
  Future<void> refresh() =>
      _inFlight ??= _poll().whenComplete(() => _inFlight = null);

  void _send(DeviceUpdate u) {
    if (!_disposed) onUpdate?.call(u);
  }

  Future<void> _poll() async {
    try {
      final auth = databaseSecret.isNotEmpty
          ? databaseSecret
          : await idToken?.call();
      final base = Uri.parse('$_url/${AppConfig.coopPath}.json');
      final uri = auth == null
          ? base
          : base.replace(queryParameters: {'auth': auth});
      final res = await _client.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode == 401 || res.statusCode == 403) {
        _send(
          const DeviceUpdate(
            DeviceStatus.unreachable,
            problem: 'Firebase denied access. Check the database rules.',
          ),
        );
        return;
      }
      if (res.statusCode != 200) throw http.ClientException('status');
      final json = jsonDecode(res.body);
      _lastSuccess = _now();
      if (json is! Map<String, dynamic>) {
        _send(
          const DeviceUpdate(
            DeviceStatus.offline,
            problem: 'Connected, but the device has not sent any data yet.',
          ),
        );
        return;
      }
      _handle(CoopReading.fromDevice(json));
    } catch (_) {
      // Ride out short interruptions before telling the user.
      if (_lastUptime == null ||
          _now().difference(_lastSuccess) >= offlineAfter) {
        _send(
          const DeviceUpdate(
            DeviceStatus.unreachable,
            problem: 'Cannot reach Firebase. Check your internet and the URL.',
          ),
        );
      }
    }
  }

  void _handle(CoopReading reading) {
    final now = _now();
    if (_lastUptime == null) {
      _lastChange = now;
    } else if (reading.uptimeSec != _lastUptime) {
      _seenMoving = true;
      _lastChange = now;
    }
    final changed = reading.uptimeSec != _lastUptime;
    _lastUptime = reading.uptimeSec;

    if (now.difference(_lastChange) >= offlineAfter) {
      _seenMoving = false;
      _send(const DeviceUpdate(DeviceStatus.offline));
    } else if (!_seenMoving) {
      _send(const DeviceUpdate(DeviceStatus.checking));
    } else {
      _send(DeviceUpdate(DeviceStatus.live, reading: changed ? reading : null));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _client.close();
    onUpdate = null;
  }
}
