import '../l10n/language.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../state/coop_controller.dart';
import 'factories.dart';
import 'notifier.dart';
import 'settings_store.dart';

/// Keeps watching the real coop after the app is closed (Android only).
///
/// Only one side watches at a time, so that alerts are not duplicated: while
/// the app runs it sends a heartbeat and the background task stays idle.
class BackgroundMonitor {
  static const _heartbeat = Duration(seconds: 5);
  static const _released = 'released';
  static const _app = 'app';

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Timer? _timer;
  static Future<void> _last = Future.value();
  static bool? _wanted;

  /// Call before reading saved data: takes over from the background task.
  static Future<void> takeOver() async {
    if (!_supported) return;
    FlutterForegroundTask.initCommunicationPort();
    if (!await FlutterForegroundTask.isRunningService) return;
    final released = Completer<void>();
    void onData(Object data) {
      if (data == _released && !released.isCompleted) released.complete();
    }

    FlutterForegroundTask.addTaskDataCallback(onData);
    FlutterForegroundTask.sendDataToTask(_app);
    await released.future.timeout(const Duration(seconds: 2), onTimeout: () {});
    FlutterForegroundTask.removeTaskDataCallback(onData);
    _beat();
  }

  static void _beat() => _timer ??= Timer.periodic(
    _heartbeat,
    (_) => FlutterForegroundTask.sendDataToTask(_app),
  );

  /// Starts or stops the background task. Safe to call often.
  static void sync({required bool enabled}) {
    if (!_supported || enabled == _wanted) return;
    _wanted = enabled;
    _last = _last.then((_) => enabled ? _start() : _stop()).catchError((_) {
      _wanted = null; // try again at the next change
    });
  }

  static Future<void> _start() async {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'coop_monitor',
        channelName: tr('Background monitoring'),
        channelDescription: tr('Shown while AvianCare watches your coop'),
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(
          _heartbeat.inMilliseconds,
        ),
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
    _beat();
    if (await FlutterForegroundTask.isRunningService) return;
    await FlutterForegroundTask.startService(
      serviceId: 256,
      serviceTypes: [ForegroundServiceTypes.specialUse],
      notificationTitle: tr('AvianCare is watching your coop'),
      notificationText: tr('You will be alerted when action is needed.'),
      notificationIcon: const NotificationIcon(
        metaDataName: 'com.aviancare.app.NOTIFICATION_ICON',
      ),
      callback: startBackgroundMonitor,
    );
  }

  /// Shows the ongoing notification in the current language.
  static void updateLanguage() {
    if (!_supported) return;
    _last = _last
        .then((_) async {
          if (!await FlutterForegroundTask.isRunningService) return;
          await FlutterForegroundTask.updateService(
            notificationTitle: tr('AvianCare is watching your coop'),
            notificationText: tr('You will be alerted when action is needed.'),
          );
        })
        .catchError((_) {});
  }

  static Future<void> _stop() async {
    _timer?.cancel();
    _timer = null;
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }
}

@pragma('vm:entry-point')
void startBackgroundMonitor() =>
    FlutterForegroundTask.setTaskHandler(_MonitorTask());

class _MonitorTask extends TaskHandler {
  static const _appGoneAfter = Duration(seconds: 15);

  final _notifier = Notifier();
  DateTime _appSeen = DateTime(0);
  CoopController? _coop;
  bool _starting = false;

  bool get _appRunning => DateTime.now().difference(_appSeen) < _appGoneAfter;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    if (starter == TaskStarter.developer) _appSeen = DateTime.now();
    await _notifier.init();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    if (!_appRunning) _watch();
  }

  Future<void> _watch() async {
    if (_coop != null || _starting) return;
    _starting = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final settings = SettingsStore(prefs);
      language.value = settings.appLanguage;
      final auth = createAuth(prefs);
      final user = await auth.restore();
      if (user == null || settings.mode != SourceMode.firebase) return;
      if (_appRunning) return;
      _coop = CoopController(
        userId: user.id,
        settings: settings,
        createSource: (mode) => createCoopSource(mode, settings, auth),
      )..newAlerts.listen(_notifier.show);
    } finally {
      _starting = false;
    }
  }

  Future<void> _release() async {
    final coop = _coop;
    _coop = null;
    if (coop == null) return;
    await coop.flush();
    coop.dispose();
  }

  @override
  void onReceiveData(Object data) {
    if (data != BackgroundMonitor._app) return;
    _appSeen = DateTime.now();
    _release().whenComplete(
      () => FlutterForegroundTask.sendDataToMain(BackgroundMonitor._released),
    );
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) => _release();
}
