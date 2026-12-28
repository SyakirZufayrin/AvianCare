import '../../widgets/coop_banner.dart';
import '../../widgets/firebase_sheet.dart';

import 'package:flutter/material.dart';

import '../../models/coop_models.dart';
import '../../state/aviancare_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/scenario_sheet.dart';
import '../../widgets/status_widgets.dart';

class DashboardScreen extends StatelessWidget {
  final AvianCareState state;
  final void Function(int, {bool hygiene}) onNavigateTab;
  final VoidCallback onOpenNotifications;

  const DashboardScreen({
    super.key,
    required this.state,
    required this.onNavigateTab,
    required this.onOpenNotifications,
  });

  @override
  Widget build(BuildContext context) {
    final r = state.reading;
    final hygieneLevel = switch (state.hygieneStatus) {
      HygieneStatus.good => StatusLevel.normal,
      HygieneStatus.moderate => StatusLevel.warning,
      HygieneStatus.poor => StatusLevel.critical,
    };
    final hygieneLabel = switch (state.hygieneStatus) {
      HygieneStatus.good => 'Good',
      HygieneStatus.moderate => 'Moderate',
      HygieneStatus.poor => 'Poor',
    };

    final connected = r.esp32Connected;
    final climate = connected && r.tempSensorOk;
    final air = connected && r.ammoniaSensorOk;
    final source = state.readingSource;
    return RefreshIndicator(
      onRefresh: state.refreshReadings,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
        children: [
          CoopBanner(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hello, ${state.user.fullName.split(' ').first}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xffe0e0ff),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  state.user.coopName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 24,
                    height: 1.12,
                    letterSpacing: -.6,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '${state.user.henCount} hens  ·  ${formatTimeAgo(r.updatedTime)}',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  source,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Firebase settings',
                onPressed: () => showFirebaseSetupSheet(context, state),
                icon: const Icon(Icons.cloud_outlined),
              ),
              IconButton(
                tooltip: 'Sync Firebase',
                onPressed: () => state.autoConnectFirebase(),
                icon: const Icon(Icons.sync_rounded),
              ),
              IconButton(
                tooltip: 'Simulate conditions',
                onPressed: () => showScenarioSimulatorSheet(context, state),
                icon: const Icon(Icons.tune_rounded),
              ),
            ],
          ),
          SectionHeader(
            title: 'Coop climate',
            actionLabel: 'Sensors',
            onAction: () => onNavigateTab(1),
          ),
          const SizedBox(height: 10),
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => onNavigateTab(1),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 18,
                  horizontal: 6,
                ),
                child: Row(
                  children: [
                    _climate(
                      Icons.thermostat_rounded,
                      'Temp',
                      climate ? '${r.temperature.toStringAsFixed(1)}°C' : '—',
                      state.temperatureStatus,
                    ),
                    _climate(
                      Icons.water_drop_rounded,
                      'Humidity',
                      climate ? '${r.humidity.round()}%' : '—',
                      StatusLevel.normal,
                    ),
                    _climate(
                      Icons.air_rounded,
                      'NH₃',
                      air ? '${r.ammoniaLevel.toStringAsFixed(1)} ppm' : '—',
                      state.ammoniaStatus,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Resources'),
          const SizedBox(height: 10),
          Row(
            children: [
              _resource(
                'Feed',
                Icons.grass_rounded,
                r.feedLevel,
                connected && r.feedSensorOk,
                const Color(0xffac570b),
                AppColors.accentLight,
              ),
              const SizedBox(width: 12),
              _resource(
                'Water',
                Icons.water_drop_outlined,
                r.waterLevel,
                connected && r.waterSensorOk,
                AppColors.info,
                AppColors.infoBg,
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'Coop care',
            actionLabel: 'Manage',
            onAction: () => onNavigateTab(2),
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                ListTile(
                  onTap: () => onNavigateTab(2),
                  leading: const Icon(
                    Icons.wind_power_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Fan & pump'),
                  subtitle: Text(
                    connected
                        ? 'Fan ${state.isFanOn ? "on" : "off"}   ·   Pump ${state.isPumpOn ? "on" : "off"}'
                        : 'Offline',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                ),
                const Divider(height: 1, indent: 54),
                ListTile(
                  onTap: () => onNavigateTab(2, hygiene: true),
                  leading: const Icon(
                    Icons.cleaning_services_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Hygiene'),
                  trailing: StatusBadge(
                    label: air ? hygieneLabel : 'Unavailable',
                    level: air ? hygieneLevel : StatusLevel.warning,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // ── Notifications ──────────────────────────────────
          SectionHeader(
            title: 'Recent Alerts',
            actionLabel: 'View All',
            onAction: onOpenNotifications,
          ),
          const SizedBox(height: 10),

          ...state.notifications
              .take(3)
              .map(
                (n) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _NotifTile(
                    n: n,
                    onTap: () {
                      state.markNotificationRead(n.notificationId);
                      onOpenNotifications();
                    },
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _climate(
    IconData icon,
    String label,
    String value,
    StatusLevel status,
  ) {
    final color = value == '—'
        ? AppColors.textSecondary
        : switch (status) {
            StatusLevel.normal => AppColors.primary,
            StatusLevel.warning => AppColors.warning,
            StatusLevel.critical => AppColors.critical,
          };
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: status == StatusLevel.normal
                    ? AppColors.textPrimary
                    : color,
              ),
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          if (value != '—' && status != StatusLevel.normal)
            Text(
              status == StatusLevel.critical ? 'Critical' : 'Warning',
              style: TextStyle(color: color, fontSize: 12),
            ),
        ],
      ),
    );
  }

  Widget _resource(
    String name,
    IconData icon,
    double level,
    bool ok,
    Color color,
    Color background,
  ) {
    final low = ok && state.resourceStatus(level) != StatusLevel.normal;
    return Expanded(
      child: Card(
        color: low ? AppColors.warningBg : background,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => onNavigateTab(1),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 21, color: color),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        name,
                        style: TextStyle(
                          fontSize: 14,
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  ok ? '${level.round()}%' : '—',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 25,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  minHeight: 7,
                  value: ok ? (level / 100).clamp(0, 1) : 0,
                  borderRadius: BorderRadius.circular(9),
                  color: low ? AppColors.critical : color,
                  backgroundColor: color.withValues(alpha: .14),
                ),
                if (low || !ok)
                  Text(
                    low ? 'Refill soon' : 'Unavailable',
                    style: const TextStyle(
                      color: AppColors.critical,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotifTile extends StatelessWidget {
  final AppNotification n;
  final VoidCallback onTap;

  const _NotifTile({required this.n, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final Color bg = switch (n.severity) {
      StatusLevel.normal => AppColors.normalBg,
      StatusLevel.warning => AppColors.warningBg,
      StatusLevel.critical => AppColors.criticalBg,
    };
    final Color fg = switch (n.severity) {
      StatusLevel.normal => AppColors.normal,
      StatusLevel.warning => AppColors.warning,
      StatusLevel.critical => AppColors.critical,
    };

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: n.isRead ? Colors.white : AppColors.primaryLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: n.isRead
                ? AppColors.border
                : AppColors.primary.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Icon(
                Icons.notifications_active_outlined,
                size: 20,
                color: fg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    n.message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatTimeAgo(n.timestamp),
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
