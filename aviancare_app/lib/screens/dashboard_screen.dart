import 'package:flutter/material.dart';

import '../logic/coop_rules.dart';
import '../l10n/language.dart';
import '../models/models.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/coop_banner.dart';
import '../widgets/meters.dart';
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
    final r = coop.shown;
    final (hygiene, hygieneLevel) = hygieneDisplay(coop.shownHygiene);
    return RefreshIndicator(
      onRefresh: coop.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 96),
        children: [
          CoopBanner(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Hello, ${user.fullName.split(' ').first}'),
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
                    fontSize: 27,
                    height: 1.12,
                    letterSpacing: -.6,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  tr('${user.henCount} hens'),
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SourceRow(coop: coop),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'Coop climate',
            actionLabel: 'Sensors',
            onAction: () => onNavigate(1),
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _climate(
                  Icons.thermostat_rounded,
                  'Temp',
                  r?.temperature,
                  '°C',
                  1,
                  CoopRules.temperature(r?.temperature),
                  AppColors.primary,
                ),
                const SizedBox(width: 10),
                _climate(
                  Icons.water_drop_rounded,
                  'Humidity',
                  r?.humidity,
                  '%',
                  0,
                  StatusLevel.normal,
                  AppColors.info,
                ),
                const SizedBox(width: 10),
                _climate(
                  Icons.air_rounded,
                  'NH₃',
                  r?.ammonia,
                  ' ppm',
                  1,
                  CoopRules.ammonia(r?.ammonia),
                  AppColors.normal,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const SectionHeader(title: 'Resources'),
          const SizedBox(height: 12),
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
                Icons.water_drop_rounded,
                r?.water,
                AppColors.info,
                AppColors.infoBg,
                r?.pumpOn == true ? 'Refilling' : 'Refill soon',
              ),
            ],
          ),
          const SizedBox(height: 24),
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
                  leading: const IconBadge(
                    Icons.wind_power_rounded,
                    AppColors.primary,
                  ),
                  title: Text(tr('Fan & pump')),
                  subtitle: Text(
                    tr(
                      r == null
                          ? 'Unavailable'
                          : 'Fan ${r.fanOn ? "on" : "off"}   ·   Pump ${r.pumpOn ? "on" : "off"}',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                ),
                const Divider(height: 1, indent: 74, endIndent: 16),
                ListTile(
                  onTap: () => onNavigate(2, hygiene: true),
                  leading: const IconBadge(
                    Icons.cleaning_services_rounded,
                    AppColors.normal,
                  ),
                  title: Text(tr('Hygiene')),
                  subtitle: Text(
                    tr(
                      coop.cleaningDue
                          ? 'Cleaning is due'
                          : 'Cleaning on track',
                    ),
                  ),
                  trailing: StatusBadge(label: hygiene, level: hygieneLevel),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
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
    Color topic,
  ) {
    final alert = level != StatusLevel.normal;
    final (levelColor, levelBg) = levelColors(level);
    return Expanded(
      child: Card(
        color: alert ? levelBg : AppColors.surface,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => onNavigate(1),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 8, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconBadge(
                  icon,
                  value == null
                      ? AppColors.textSecondary
                      : alert
                      ? levelColor
                      : topic,
                  size: 36,
                ),
                const SizedBox(height: 12),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value == null
                        ? '—'
                        : '${value.toStringAsFixed(digits)}$unit',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.5,
                      color: alert ? levelColor : AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(tr(label), style: const TextStyle(fontSize: 13)),
                if (alert)
                  Text(
                    tr(levelLabel(level)),
                    style: TextStyle(
                      color: levelColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ),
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
        color: low ? AppColors.criticalBg : background,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onNavigate(1),
          child: TankFill(
            level: level,
            color: low ? AppColors.critical : color,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconBadge(icon, color, size: 36),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            tr(name),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    level == null ? '—' : '${level.round()}%',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 36,
                      height: 1.1,
                      letterSpacing: -1.2,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      tr(
                        level == null
                            ? 'Unavailable'
                            : low
                            ? lowText
                            : 'Enough',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: low
                            ? AppColors.critical
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// When the readings on screen were received, and whether they are old.
class UpdatedLine extends StatelessWidget {
  const UpdatedLine({super.key, required this.coop});
  final CoopController coop;

  @override
  Widget build(BuildContext context) {
    final seen = coop.lastSeen;
    if (seen == null || coop.shown == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, right: 10),
      child: Text(
        tr(
          coop.isStale
              ? 'Not live. Showing the last reading: ${formatClock(seen)}'
              : 'Last updated: ${formatClock(seen)}',
        ),
        style: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 13,
          fontWeight: coop.isStale ? FontWeight.w700 : FontWeight.w400,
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: levelColors(level).$2,
                    shape: BoxShape.circle,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: levelColors(level).$1,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr(label),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                ),
                IconButton(
                  color: AppColors.primary,
                  tooltip: tr('Data source'),
                  onPressed: () => showSourceSheet(context, coop),
                  icon: const Icon(Icons.cloud_outlined),
                ),
                IconButton(
                  color: AppColors.primary,
                  tooltip: tr('Refresh'),
                  onPressed: coop.refresh,
                  icon: const Icon(Icons.sync_rounded),
                ),
                if (coop.mode == SourceMode.demo)
                  IconButton(
                    color: AppColors.primary,
                    tooltip: tr('Demo conditions'),
                    onPressed: () => showScenarioSheet(context, coop),
                    icon: const Icon(Icons.tune_rounded),
                  ),
              ],
            ),
            UpdatedLine(coop: coop),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12, right: 10),
                child: Text(
                  tr(problem),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
