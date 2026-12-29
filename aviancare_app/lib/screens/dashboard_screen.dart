import 'package:flutter/material.dart';

import '../logic/coop_rules.dart';
import '../models/models.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/coop_banner.dart';
import '../widgets/source_sheets.dart';
import '../widgets/status_widgets.dart';
import 'alerts_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.coop,
    required this.user,
    required this.onNavigate,
    required this.onOpenAlerts,
  });
  final CoopController coop;
  final UserProfile user;
  final void Function(int tab, {bool hygiene}) onNavigate;
  final VoidCallback onOpenAlerts;

  @override
  Widget build(BuildContext context) {
    final r = coop.reading;
    final (hygiene, hygieneLevel) = hygieneDisplay(coop.hygiene);
    return RefreshIndicator(
      onRefresh: coop.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
        children: [
          CoopBanner(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hello, ${user.fullName.split(' ').first}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Text(
                  user.coopName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 24,
                    height: 1.12,
                    letterSpacing: -.6,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '${user.henCount} hens',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SourceRow(coop: coop),
          SectionHeader(
            title: 'Coop climate',
            actionLabel: 'Sensors',
            onAction: () => onNavigate(1),
          ),
          const SizedBox(height: 10),
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => onNavigate(1),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 18,
                  horizontal: 6,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _climate(
                      Icons.thermostat_rounded,
                      'Temp',
                      r?.temperature,
                      '°C',
                      1,
                      CoopRules.temperature(r?.temperature),
                    ),
                    _climate(
                      Icons.water_drop_rounded,
                      'Humidity',
                      r?.humidity,
                      '%',
                      0,
                      StatusLevel.normal,
                    ),
                    _climate(
                      Icons.air_rounded,
                      'NH₃',
                      r?.ammonia,
                      ' ppm',
                      1,
                      CoopRules.ammonia(r?.ammonia),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _resource(
                'Feed',
                Icons.grass_rounded,
                r?.feed,
                const Color(0xffac570b),
                AppColors.accentLight,
                'Refill soon',
              ),
              const SizedBox(width: 12),
              _resource(
                'Water',
                Icons.water_drop_outlined,
                r?.water,
                AppColors.info,
                AppColors.infoBg,
                r?.pumpOn == true ? 'Refilling' : 'Refill soon',
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'Coop care',
            actionLabel: 'Manage',
            onAction: () => onNavigate(2),
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                ListTile(
                  onTap: () => onNavigate(2),
                  leading: const Icon(
                    Icons.wind_power_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Fan & pump'),
                  subtitle: Text(
                    r == null
                        ? 'Unavailable'
                        : 'Fan ${r.fanOn ? "on" : "off"}   ·   Pump ${r.pumpOn ? "on" : "off"}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                ),
                const Divider(height: 1, indent: 54),
                ListTile(
                  onTap: () => onNavigate(2, hygiene: true),
                  leading: const Icon(
                    Icons.cleaning_services_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Hygiene'),
                  subtitle: Text(
                    coop.cleaningDue ? 'Cleaning is due' : 'Cleaning on track',
                  ),
                  trailing: StatusBadge(label: hygiene, level: hygieneLevel),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'Recent alerts',
            actionLabel: 'View All',
            onAction: onOpenAlerts,
          ),
          const SizedBox(height: 10),
          if (coop.alerts.isEmpty)
            const Card(
              child: EmptyState(
                Icons.check_circle_outline_rounded,
                'No alerts. Your coop is fine.',
              ),
            ),
          for (final a in coop.alerts.take(3))
            AlertTile(
              alert: a,
              onTap: () {
                coop.markRead(a.id);
                showAlertDetails(context, a);
              },
            ),
        ],
      ),
    );
  }

  Widget _climate(
    IconData icon,
    String label,
    double? value,
    String unit,
    int digits,
    StatusLevel level,
  ) {
    final alert = level != StatusLevel.normal;
    final color = value == null
        ? AppColors.textSecondary
        : alert
        ? levelColors(level).$1
        : AppColors.primary;
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 7),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value == null ? '—' : '${value.toStringAsFixed(digits)}$unit',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: alert ? color : AppColors.textPrimary,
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
          if (alert)
            Text(
              levelLabel(level),
              style: TextStyle(color: color, fontSize: 12),
            ),
        ],
      ),
    );
  }

  Widget _resource(
    String name,
    IconData icon,
    double? level,
    Color color,
    Color background,
    String lowText,
  ) {
    final low = CoopRules.resource(level) != StatusLevel.normal;
    return Expanded(
      child: Card(
        color: low ? AppColors.warningBg : background,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => onNavigate(1),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 21, color: color),
                    const SizedBox(width: 6),
                    Text(
                      name,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  level == null ? '—' : '${level.round()}%',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 25,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  minHeight: 7,
                  value: ((level ?? 0) / 100).clamp(0, 1),
                  borderRadius: BorderRadius.circular(9),
                  color: low ? AppColors.critical : color,
                  backgroundColor: color.withValues(alpha: .14),
                ),
                const SizedBox(height: 6),
                Text(
                  level == null
                      ? 'Unavailable'
                      : low
                      ? lowText
                      : 'Enough',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: low ? AppColors.critical : AppColors.textSecondary,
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

/// Connection state with shortcuts to change the source.
class SourceRow extends StatelessWidget {
  const SourceRow({super.key, required this.coop});
  final CoopController coop;

  @override
  Widget build(BuildContext context) {
    final (label, level) = sourceDisplay(coop);
    final problem = coop.problem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // White ring: the dot must also show on an orange or red page.
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: levelColors(level).$1,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  fontSize: 13,
                ),
              ),
            ),
            IconButton(
              color: AppColors.textPrimary,
              tooltip: 'Data source',
              onPressed: () => showSourceSheet(context, coop),
              icon: const Icon(Icons.cloud_outlined),
            ),
            IconButton(
              color: AppColors.textPrimary,
              tooltip: 'Refresh',
              onPressed: coop.refresh,
              icon: const Icon(Icons.sync_rounded),
            ),
            if (coop.mode == SourceMode.demo)
              IconButton(
                color: AppColors.textPrimary,
                tooltip: 'Demo conditions',
                onPressed: () => showScenarioSheet(context, coop),
                icon: const Icon(Icons.tune_rounded),
              ),
          ],
        ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              problem,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
              ),
            ),
          ),
      ],
    );
  }
}
