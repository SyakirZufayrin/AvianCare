import '../l10n/language.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/models.dart';

/// Shows alerts as phone notifications with sound and vibration.
class Notifier {
  final _plugin = FlutterLocalNotificationsPlugin();

  /// Set when a notification was tapped and its alerts should be opened.
  final tapped = ValueNotifier(false);

  static final _warningPattern = Int64List.fromList([0, 400, 250, 400]);
  static final _criticalPattern = Int64List.fromList([
    0, 900, 250, 900, 250, 900, 250, 900, //
  ]);

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_coop'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (_) => tapped.value = true,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) tapped.value = true;
  }

  /// Asks the user once; afterwards returns their current choice.
  Future<bool> requestPermission() async {
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await _android?.requestNotificationsPermission() ??
        await ios?.requestPermissions(alert: true, sound: true) ??
        false;
  }

  Future<void> show(CoopAlert a) {
    final critical = a.severity == StatusLevel.critical;
    final text = '${tr(a.message)} ${tr(a.action)}';
    return _plugin.show(
      // A newer alert about the same problem replaces the older one.
      id: 1000 + a.title.codeUnits.fold(0, (h, c) => (h * 31 + c) % 100000),
      title:
          '${critical ? '🔴 ${tr('CRITICAL')}' : '🟠 ${tr('Action needed')}'}: '
          '${tr(a.title)}',
      body: text,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          critical ? 'coop_critical' : 'coop_warning',
          tr(critical ? 'Critical alerts' : 'Action needed'),
          channelDescription: critical
              ? tr('Problems that need action immediately')
              : tr('Problems that need action soon'),
          importance: critical ? Importance.max : Importance.high,
          priority: critical ? Priority.max : Priority.high,
          category: critical
              ? AndroidNotificationCategory.alarm
              : AndroidNotificationCategory.reminder,
          // Critical alerts use the alarm volume, so they are heard even when
          // notification sounds are turned down.
          audioAttributesUsage: critical
              ? AudioAttributesUsage.alarm
              : AudioAttributesUsage.notification,
          vibrationPattern: critical ? _criticalPattern : _warningPattern,
          color: critical ? const Color(0xFFC23450) : const Color(0xFFE07B00),
          styleInformation: BigTextStyleInformation(text),
        ),
        iOS: DarwinNotificationDetails(
          interruptionLevel: critical
              ? InterruptionLevel.timeSensitive
              : InterruptionLevel.active,
        ),
      ),
    );
  }
}
