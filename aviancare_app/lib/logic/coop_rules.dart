import '../models/models.dart';

/// Thresholds shared by the app and the demo simulator. The fan and pump
/// values mirror the ESP32E firmware: change them in both places.
class CoopRules {
  static const fanOnAbove = 30.0;
  static const tempCritical = 33.0;
  static const pumpOnAt = 25.0;
  static const pumpOffAt = 80.0;
  static const ammoniaWarning = 15.0;
  static const ammoniaFanOffBelow = 14.0;
  static const ammoniaCritical = 25.0;
  static const resourceLow = 25.0;
  static const resourceCritical = 15.0;
  static const cleaningIntervalDays = 3;

  static StatusLevel temperature(double? v) => v == null || v <= fanOnAbove
      ? StatusLevel.normal
      : v >= tempCritical
      ? StatusLevel.critical
      : StatusLevel.warning;

  static StatusLevel ammonia(double? v) => v == null || v < ammoniaWarning
      ? StatusLevel.normal
      : v >= ammoniaCritical
      ? StatusLevel.critical
      : StatusLevel.warning;

  static StatusLevel resource(double? v) => v == null || v > resourceLow
      ? StatusLevel.normal
      : v <= resourceCritical
      ? StatusLevel.critical
      : StatusLevel.warning;

  static HygieneStatus hygiene(double? ammoniaPpm) => ammoniaPpm == null
      ? HygieneStatus.unknown
      : switch (ammonia(ammoniaPpm)) {
          StatusLevel.normal => HygieneStatus.good,
          StatusLevel.warning => HygieneStatus.moderate,
          StatusLevel.critical => HygieneStatus.poor,
        };
}

/// Turns readings into alerts. Each problem alerts once when it starts and
/// again if it becomes critical, then stays quiet until it has cleared.
class AlertEngine {
  static const _faultAfter = 3; // consecutive failed readings

  // Short internet interruptions are common and not worth an alert.
  static const _unreachableAfter = Duration(minutes: 5);

  AlertEngine([Map<String, dynamic> active = const {}])
    : _active = {
        for (final e in active.entries)
          e.key: StatusLevel.values.byName(e.value as String),
      };

  final Map<String, StatusLevel> _active;

  /// Problems already alerted, to restore after the app restarts.
  Map<String, String> get active => {
    for (final e in _active.entries) e.key: e.value.name,
  };

  final Map<String, int> _missing = {};
  bool _ammoniaSeen = false;
  DateTime? _unreachableSince;
  int _seq = 0;

  List<CoopAlert> evaluate(CoopReading? r, DeviceStatus status, DateTime now) {
    final out = <CoopAlert>[];

    void check(
      String key,
      AlertType type,
      StatusLevel level,
      bool cleared,
      String title,
      String message,
      String action,
    ) {
      final previous = _active[key] ?? StatusLevel.normal;
      if (level.index > previous.index) {
        _active[key] = level;
        out.add(
          CoopAlert(
            id: '${now.microsecondsSinceEpoch}-${_seq++}',
            type: type,
            severity: level,
            title: title,
            message: message,
            action: action,
            time: now,
          ),
        );
      } else if (cleared) {
        _active.remove(key);
      }
    }

    check(
      'offline',
      AlertType.deviceOffline,
      status == DeviceStatus.offline
          ? StatusLevel.critical
          : StatusLevel.normal,
      status == DeviceStatus.live,
      'Coop device offline',
      'The ESP32 has stopped sending readings.',
      'Check the ESP32 power supply and its Wi-Fi connection.',
    );
    if (status == DeviceStatus.unreachable) {
      _unreachableSince ??= now;
    } else {
      _unreachableSince = null;
    }
    final since = _unreachableSince;
    check(
      'connection',
      AlertType.deviceOffline,
      since != null && now.difference(since) >= _unreachableAfter
          ? StatusLevel.warning
          : StatusLevel.normal,
      status == DeviceStatus.live,
      'No connection to the coop',
      'The app cannot read the coop data, so new problems would be missed.',
      'Check the internet connection of this phone and the database URL.',
    );
    if (status != DeviceStatus.live || r == null) return out;

    final t = r.temperature;
    if (t != null) {
      check(
        'temp',
        AlertType.highTemperature,
        CoopRules.temperature(t),
        t < CoopRules.fanOnAbove - 0.5,
        'High temperature',
        'The coop is at ${t.toStringAsFixed(1)}°C (limit ${CoopRules.fanOnAbove.toStringAsFixed(0)}°C).',
        r.fanOn
            ? 'The cooling fan is running. Make sure the hens have shade and cool water.'
            : 'The fan is not running. Check the fan and its relay.',
      );
    }
    final a = r.ammonia;
    if (a != null) {
      check(
        'ammonia',
        AlertType.highAmmonia,
        CoopRules.ammonia(a),
        a < CoopRules.ammoniaFanOffBelow,
        'High ammonia',
        'Ammonia is at ${a.toStringAsFixed(1)} ppm (safe below ${CoopRules.ammoniaWarning.toStringAsFixed(0)} ppm).',
        r.fanOn
            ? 'The fan is running to clear the air. Clean the droppings tray.'
            : 'Clean the droppings tray and improve ventilation. The fan is not running.',
      );
    }
    final f = r.feed;
    if (f != null) {
      check(
        'feed',
        AlertType.lowFeed,
        CoopRules.resource(f),
        f > CoopRules.resourceLow + 5,
        'Low feed',
        'Feed is down to ${f.round()}%.',
        'Refill the feed container.',
      );
    }
    final w = r.water;
    if (w != null) {
      check(
        'water',
        AlertType.lowWater,
        CoopRules.resource(w),
        w > CoopRules.resourceLow + 5,
        'Low water',
        'The water tank is down to ${w.round()}%.',
        r.pumpOn
            ? 'The pump is refilling the tank automatically.'
            : 'The pump is not running. Check the pump and water supply.',
      );
    }

    void sensor(String key, String name, double? value) {
      final misses = value == null ? (_missing[key] ?? 0) + 1 : 0;
      _missing[key] = misses;
      check(
        'fault-$key',
        AlertType.sensorFault,
        misses >= _faultAfter ? StatusLevel.warning : StatusLevel.normal,
        misses == 0,
        '$name not responding',
        'The device is online but this sensor is not sending readings.',
        'Check the sensor wiring and power.',
      );
    }

    sensor('temp', 'Temperature sensor', t);
    sensor('feed', 'Feed sensor', f);
    sensor('water', 'Water sensor', w);
    // The MQ-137 is optional hardware: it is only a fault once it has worked.
    if (a != null) _ammoniaSeen = true;
    if (_ammoniaSeen) sensor('ammonia', 'Ammonia sensor', a);
    return out;
  }
}
