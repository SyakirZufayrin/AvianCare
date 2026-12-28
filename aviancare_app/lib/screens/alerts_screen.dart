import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/status_widgets.dart';

IconData alertIcon(AlertType t) => switch (t) {
  AlertType.highTemperature => Icons.thermostat_rounded,
  AlertType.highAmmonia => Icons.air_rounded,
  AlertType.lowFeed => Icons.grain_rounded,
  AlertType.lowWater => Icons.water_drop_outlined,
  AlertType.sensorFault => Icons.sensors_off_rounded,
  AlertType.deviceOffline => Icons.wifi_off_rounded,
  AlertType.cleaningReminder => Icons.cleaning_services_rounded,
};

void showAlertDetails(BuildContext context, CoopAlert a) => showAppSheet<void>(
  context,
  a.title,
  (_) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      StatusBadge(label: levelLabel(a.severity), level: a.severity),
      const SizedBox(height: 12),
      Text(a.message),
      const SizedBox(height: 14),
      const Text(
        'What to do',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      Text(a.action),
      const SizedBox(height: 14),
      Text(formatDateTime(a.time), style: const TextStyle(fontSize: 12)),
    ],
  ),
);

class AlertTile extends StatelessWidget {
  const AlertTile({super.key, required this.alert, required this.onTap});
  final CoopAlert alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = levelColors(alert.severity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        color: alert.isRead ? AppColors.surface : AppColors.primaryLight,
        child: ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            backgroundColor: bg,
            child: Icon(alertIcon(alert.type), color: fg, size: 20),
          ),
          title: Text(
            alert.title,
            style: TextStyle(
              fontWeight: alert.isRead ? FontWeight.w500 : FontWeight.w700,
            ),
          ),
          subtitle: Text(
            alert.message,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text(formatTimeAgo(alert.time)),
        ),
      ),
    );
  }
}

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key, required this.coop});
  final CoopController coop;
  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  bool _unreadOnly = false;

  Future<void> _clear() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all alerts?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (yes == true) widget.coop.clearAlerts();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.coop,
    builder: (context, _) {
      final coop = widget.coop;
      final alerts = [
        for (final a in coop.alerts)
          if (!_unreadOnly || !a.isRead) a,
      ];
      return Scaffold(
        appBar: AppBar(
          title: const Text('Alerts'),
          actions: [
            IconButton(
              tooltip: 'Mark all as read',
              onPressed: coop.unread == 0 ? null : coop.markAllRead,
              icon: const Icon(Icons.done_all_rounded),
            ),
            IconButton(
              tooltip: 'Delete all',
              onPressed: coop.alerts.isEmpty ? null : _clear,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: !_unreadOnly,
                      onSelected: (_) => setState(() => _unreadOnly = false),
                    ),
                    ChoiceChip(
                      label: Text('Unread (${coop.unread})'),
                      selected: _unreadOnly,
                      onSelected: (_) => setState(() => _unreadOnly = true),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (alerts.isEmpty)
                  EmptyState(
                    Icons.notifications_none_rounded,
                    _unreadOnly ? 'No unread alerts.' : 'No alerts yet.',
                  ),
                for (final a in alerts)
                  Dismissible(
                    key: ValueKey(a.id),
                    onDismissed: (_) => coop.deleteAlert(a.id),
                    child: AlertTile(
                      alert: a,
                      onTap: () {
                        coop.markRead(a.id);
                        showAlertDetails(context, a);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
