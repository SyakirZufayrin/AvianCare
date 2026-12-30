import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../logic/coop_rules.dart';
import '../models/models.dart';
import '../services/coop_source.dart';
import '../services/settings_store.dart';

/// Something in the coop that needs attention right now.
class CoopIssue {
  final StatusLevel level;
  final String text;
  const CoopIssue(this.level, this.text);
}

typedef SourceFactory = CoopSource Function(SourceMode mode);

/// Live coop state for one signed-in user, plus its saved history. Demo and
/// real data are stored separately so that they never mix.
class CoopController extends ChangeNotifier {
  CoopController({
    required this.userId,
    required this.settings,
    required this.createSource,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    _open();
  }

  final String userId;
  final SettingsStore settings;
  final SourceFactory createSource;
  final DateTime Function() _now;

  static const _maxRecords = 100;
  static const _maxSamples = 1500;

  late CoopSource _source;
  late SourceMode _mode;
  late AlertEngine _engine;
  Timer? _saveTimer;

  SourceMode get mode => _mode;
  DemoScenario? get scenario {
    final s = _source;
    return s is SimulatedCoopSource ? s.scenario : null;
  }

  DeviceStatus _status = DeviceStatus.checking;
  DeviceStatus get status => _status;
  String? _problem;
  String? get problem => _problem;

  CoopReading? _last;

  /// The current reading, or null unless the device is live.
  CoopReading? get reading => _status == DeviceStatus.live ? _last : null;

  /// What to display: the current reading, or the last one received while the
  /// device or the connection is lost. Check [isStale] before calling it live.
  CoopReading? get shown => _last;
  bool get isStale => _last != null && reading == null;
  HygieneStatus get shownHygiene => CoopRules.hygiene(_last?.ammonia);

  Map<String, DateTime> _updated = {};

  /// When a sensor, named as in [CoopReading.values], last sent a value.
  DateTime? updatedAt(String sensor) => _updated[sensor];
  DateTime? _lastSeen;
  DateTime? get lastSeen => _lastSeen;

  List<HistorySample> _samples = [];
  List<ActuatorEvent> _events = [];
  List<CleaningRecord> _cleanings = [];

  /// Last known switch states, kept apart so clearing the activity list does
  /// not make a running fan look newly switched on.
  bool? _fanWasOn, _pumpWasOn;
  List<CoopAlert> _alerts = [];
  late DateTime _since;
  DateTime? _remindedAt;

  List<HistorySample> get samples => List.unmodifiable(_samples);
  List<ActuatorEvent> get events => List.unmodifiable(_events);
  List<CleaningRecord> get cleanings => List.unmodifiable(_cleanings);
  List<CoopAlert> get alerts => List.unmodifiable(_alerts);
  int get unread => _alerts.where((a) => !a.isRead).length;

  DateTime? get lastCleaned => _cleanings.firstOrNull?.time;
  DateTime get nextCleaning => (lastCleaned ?? _since).add(
    const Duration(days: CoopRules.cleaningIntervalDays),
  );
  bool get cleaningDue => !_now().isBefore(nextCleaning);
  HygieneStatus get hygiene => CoopRules.hygiene(reading?.ammonia);

  /// Current problems, most serious first.
  List<CoopIssue> get issues {
    final out = <CoopIssue>[];
    // A problem hovering at its limit stays a warning until it has cleared.
    void add(String key, StatusLevel now, String text) {
      final level = now == StatusLevel.normal && _engine.active.containsKey(key)
          ? StatusLevel.warning
          : now;
      if (level != StatusLevel.normal) out.add(CoopIssue(level, text));
    }

    if (_status == DeviceStatus.offline) {
      out.add(const CoopIssue(StatusLevel.critical, 'Coop device offline'));
    } else if (_status == DeviceStatus.unreachable) {
      out.add(
        const CoopIssue(StatusLevel.warning, 'No connection to Firebase'),
      );
    }
    final r = reading;
    if (r != null) {
      final t = r.temperature, a = r.ammonia, f = r.feed, w = r.water;
      if (t != null) {
        add(
          'temp',
          CoopRules.temperature(t),
          'Temperature ${t.toStringAsFixed(1)}°C',
        );
      }
      if (a != null) {
        add(
          'ammonia',
          CoopRules.ammonia(a),
          'Ammonia ${a.toStringAsFixed(1)} ppm',
        );
      }
      if (f != null) add('feed', CoopRules.resource(f), 'Feed ${f.round()}%');
      if (w != null) add('water', CoopRules.resource(w), 'Water ${w.round()}%');
      for (final key in _engine.active.keys) {
        if (key.startsWith('fault-')) {
          out.add(
            CoopIssue(
              StatusLevel.warning,
              '${key.substring(6) == 'temp' ? 'Temperature' : key.substring(6, 7).toUpperCase() + key.substring(7)} sensor not responding',
            ),
          );
        }
      }
    }
    if (cleaningDue) {
      out.add(const CoopIssue(StatusLevel.warning, 'Cleaning is due'));
    }
    return [
      ...out.where((i) => i.level == StatusLevel.critical),
      ...out.where((i) => i.level == StatusLevel.warning),
    ];
  }

  StatusLevel get level => issues.firstOrNull?.level ?? StatusLevel.normal;

  final _newAlerts = StreamController<CoopAlert>.broadcast();

  /// Alerts to notify the user about.
  Stream<CoopAlert> get newAlerts => _newAlerts.stream;

  String get _key => 'coop.$userId.${_mode.name}';

  void _open() {
    _mode = settings.mode;
    _status = DeviceStatus.checking;
    _problem = null;
    _load();
    _source = createSource(_mode)
      ..onUpdate = _onUpdate
      ..start();
  }

  void _load() {
    Map<String, dynamic> j = {};
    try {
      final raw = settings.prefs.getString(_key);
      if (raw != null) j = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      // Unreadable history must not stop the app from opening.
    }
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) => [
      for (final e in j[key] as List? ?? []) f(e as Map<String, dynamic>),
    ];
    DateTime? time(String key) => j[key] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(j[key] as int);
    _samples = [
      for (final e in j['samples'] as List? ?? [])
        HistorySample.fromJson(e as List),
    ];
    _events = list('events', ActuatorEvent.fromJson);
    _cleanings = list('cleanings', CleaningRecord.fromJson);
    _alerts = list('alerts', CoopAlert.fromJson);
    bool? wasOn(String key, bool isFan) =>
        j[key] as bool? ??
        _events.where((e) => e.isFan == isFan).firstOrNull?.on;
    _fanWasOn = wasOn('fanOn', true);
    _pumpWasOn = wasOn('pumpOn', false);
    _since = time('since') ?? _now();
    _remindedAt = time('remindedAt');
    _lastSeen = time('lastSeen');
    final last = j['lastReading'] as Map<String, dynamic>?;
    _last = last == null ? null : CoopReading.fromJson(last);
    _updated = {
      for (final e in (j['updated'] as Map<String, dynamic>? ?? {}).entries)
        e.key: DateTime.fromMillisecondsSinceEpoch(e.value as int),
    };
    // After a short restart, do not repeat alerts for ongoing problems.
    final seen = _lastSeen;
    final recent =
        seen != null && _now().difference(seen) < const Duration(hours: 1);
    _engine = AlertEngine(
      recent ? j['activeAlerts'] as Map<String, dynamic>? ?? {} : {},
    );
  }

  Future<void> flush() {
    _saveTimer?.cancel();
    _saveTimer = null;
    return settings.prefs.setString(
      _key,
      jsonEncode({
        'samples': _samples,
        'events': _events,
        'fanOn': _fanWasOn,
        'pumpOn': _pumpWasOn,
        'cleanings': _cleanings,
        'alerts': _alerts,
        'activeAlerts': _engine.active,
        'since': _since.millisecondsSinceEpoch,
        'remindedAt': _remindedAt?.millisecondsSinceEpoch,
        'lastSeen': _lastSeen?.millisecondsSinceEpoch,
        'lastReading': _last,
        'updated': {
          for (final e in _updated.entries)
            e.key: e.value.millisecondsSinceEpoch,
        },
      }),
    );
  }

  void _saveSoon() =>
      _saveTimer ??= Timer(const Duration(seconds: 15), () => flush());

  static void _prepend<T>(List<T> list, T item) {
    list.insert(0, item);
    if (list.length > _maxRecords) list.removeLast();
  }

  void _onUpdate(DeviceUpdate u) {
    final now = _now();
    final r = u.reading;
    _status = u.status;
    _problem = u.problem;
    if (r != null) {
      _trackActuators(r, now);
      _last = r;
      _lastSeen = now;
      for (final sensor in r.values.keys) {
        _updated[sensor] = now;
      }
      _sample(r, now);
    }
    // A poll without new data must not count as another failed sensor reading.
    if (r != null || u.status != DeviceStatus.live) {
      _engine.evaluate(r, u.status, now).forEach(_raise);
    }
    _remindToClean(now);
    _saveSoon();
    notifyListeners();
  }

  void _trackActuators(CoopReading r, DateTime now) {
    void track(
      bool isFan,
      bool? was,
      bool on,
      double? value, {
      bool byAmmonia = false,
    }) {
      if ((was ?? false) == on) return;
      _prepend(
        _events,
        ActuatorEvent(
          isFan: isFan,
          on: on,
          value: value,
          byAmmonia: byAmmonia,
          time: now,
        ),
      );
    }

    final byAmmonia =
        r.fanOn &&
        CoopRules.temperature(r.temperature) == StatusLevel.normal &&
        CoopRules.ammonia(r.ammonia) != StatusLevel.normal;
    track(
      true,
      _fanWasOn,
      r.fanOn,
      byAmmonia ? r.ammonia : r.temperature,
      byAmmonia: byAmmonia,
    );
    track(false, _pumpWasOn, r.pumpOn, r.water);
    _fanWasOn = r.fanOn;
    _pumpWasOn = r.pumpOn;
  }

  void _sample(CoopReading r, DateTime now) {
    final gap = _mode == SourceMode.demo
        ? const Duration(seconds: 6)
        : const Duration(minutes: 1);
    if (_samples.isNotEmpty && now.difference(_samples.last.time) < gap) return;
    _samples.add(HistorySample.of(now, r));
    _samples.removeWhere(
      (s) => now.difference(s.time) > const Duration(hours: 24),
    );
    if (_samples.length > _maxSamples) {
      _samples.removeRange(0, _samples.length - _maxSamples);
    }
  }

  void _remindToClean(DateTime now) {
    final reminded = _remindedAt;
    if (!cleaningDue ||
        (reminded != null &&
            now.difference(reminded) < const Duration(hours: 24))) {
      return;
    }
    _remindedAt = now;
    final days = now.difference(lastCleaned ?? _since).inDays;
    _raise(
      CoopAlert(
        id: 'clean-${now.microsecondsSinceEpoch}',
        type: AlertType.cleaningReminder,
        severity: StatusLevel.warning,
        title: 'Time to clean the coop',
        message: 'No cleaning has been recorded for $days days.',
        action: 'Clean the droppings tray, then record it under Hygiene.',
        time: now,
      ),
    );
  }

  void _raise(CoopAlert a) {
    _prepend(_alerts, a);
    if (settings.popupsEnabled) _newAlerts.add(a);
  }

  Future<void> refresh() => _source.refresh();

  Future<void> switchSource(
    SourceMode mode, {
    String? url,
    String? secret,
  }) async {
    await flush();
    await settings.saveSource(mode, url: url, secret: secret);
    _source.dispose();
    _open();
    notifyListeners();
  }

  void setScenario(DemoScenario s) {
    final source = _source;
    if (source is SimulatedCoopSource) source.setScenario(s);
  }

  void recordCleaning(String note) {
    _prepend(
      _cleanings,
      CleaningRecord(
        time: _now(),
        note: note.trim(),
        ammonia: reading?.ammonia,
      ),
    );
    _remindedAt = null;
    _source.coopCleaned();
    _changed();
  }

  void markRead(String id) {
    _alerts = [for (final a in _alerts) a.id == id ? a.asRead() : a];
    _changed();
  }

  void markAllRead() {
    _alerts = [for (final a in _alerts) a.asRead()];
    _changed();
  }

  void deleteAlert(String id) {
    _alerts.removeWhere((a) => a.id == id);
    _changed();
  }

  void clearEvents() {
    _events.clear();
    _changed();
  }

  void clearAlerts() {
    _alerts.clear();
    _changed();
  }

  Future<void> setPopups(bool v) async {
    await settings.setPopups(v);
    notifyListeners();
  }

  void _changed() {
    flush();
    notifyListeners();
  }

  /// Plain-text summary of the coop for the AI advisor.
  String describe(UserProfile user) {
    String v(double? x, String unit, [int digits = 1]) =>
        x == null ? 'unavailable' : '${x.toStringAsFixed(digits)}$unit';
    final r = reading;
    final cleaned = lastCleaned;
    return [
      'Coop: ${user.coopName}, ${user.henCount} laying hens',
      if (mode == SourceMode.demo) 'Note: these are simulated demo readings',
      'Device: ${r == null ? 'offline, no current readings' : 'online'}',
      'Temperature: ${v(r?.temperature, '°C')}',
      'Humidity: ${v(r?.humidity, '%', 0)}',
      'Ammonia: ${v(r?.ammonia, ' ppm')}',
      'Feed level: ${v(r?.feed, '%', 0)}',
      'Water level: ${v(r?.water, '%', 0)}',
      if (r != null)
        'Fan: ${r.fanOn ? 'on' : 'off'}, refill pump: ${r.pumpOn ? 'on' : 'off'}',
      'Last cleaned: ${cleaned == null ? 'not recorded' : '${_now().difference(cleaned).inDays} days ago'}',
    ].join('\n');
  }

  @override
  void dispose() {
    _source.dispose();
    flush();
    _newAlerts.close();
    super.dispose();
  }
}
