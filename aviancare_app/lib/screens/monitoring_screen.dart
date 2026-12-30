import '../l10n/language.dart';

import 'package:flutter/material.dart';

import '../logic/coop_rules.dart';
import '../models/models.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/history_chart.dart';
import '../widgets/meters.dart';
import '../widgets/status_widgets.dart';
import 'dashboard_screen.dart';

class MonitoringScreen extends StatelessWidget {
  const MonitoringScreen({super.key, required this.coop});
  final CoopController coop;

  @override
  Widget build(BuildContext context) {
    final r = coop.shown;
    return RefreshIndicator(
      onRefresh: coop.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 96),
        children: [
          SourceRow(coop: coop),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Sensor readings'),
          const SizedBox(height: 10),
          Row(
            children: [
              _gauge(
                Icons.thermostat_rounded,
                AppColors.primary,
                'Temperature',
                (24, 30),
                'temperature',
                r?.temperature,
                50,
                '°C',
                CoopRules.temperature(r?.temperature),
              ),
              const SizedBox(width: 10),
              _gauge(
                Icons.water_drop_rounded,
                AppColors.info,
                'Humidity',
                (50, 75),
                'humidity',
                r?.humidity,
                100,
                '%',
                StatusLevel.normal,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _bar(
            Icons.air_rounded,
            AppColors.normal,
            'Ammonia (NH₃)',
            'MQ-137 · safe below 15 ppm',
            'ammonia',
            r?.ammonia,
            35,
            'ppm',
            CoopRules.ammonia(r?.ammonia),
            _ammoniaZones,
          ),
          _bar(
            Icons.grass_rounded,
            AppColors.accentDark,
            'Feed level',
            'Ultrasonic · alert at 25%',
            'feed',
            r?.feed,
            100,
            '%',
            CoopRules.resource(r?.feed),
            _resourceZones,
          ),
          _bar(
            Icons.water_drop_rounded,
            AppColors.info,
            'Water level',
            'Ultrasonic · alert at 25%',
            'water',
            r?.water,
            100,
            '%',
            CoopRules.resource(r?.water),
            _resourceZones,
          ),
          const SizedBox(height: 14),
          const SectionHeader(title: 'History'),
          const SizedBox(height: 10),
          HistoryChart(samples: coop.samples),
        ],
      ),
    );
  }

  static const _ammoniaZones = [
    (CoopRules.ammoniaWarning, StatusLevel.normal),
    (CoopRules.ammoniaCritical, StatusLevel.warning),
    (35.0, StatusLevel.critical),
  ];
  static const _resourceZones = [
    (CoopRules.resourceCritical, StatusLevel.critical),
    (CoopRules.resourceLow, StatusLevel.warning),
    (100.0, StatusLevel.normal),
  ];

  Widget _badge(double? value, StatusLevel level) => value == null
      ? const StatusBadge(
          label: 'No data',
          level: StatusLevel.warning,
          compact: true,
        )
      : coop.isStale
      ? const StatusBadge(
          label: 'Last reading',
          level: StatusLevel.warning,
          compact: true,
        )
      : StatusBadge(label: levelLabel(level), level: level, compact: true);

  /// When this sensor last sent a value.
  Widget _updated(String sensor) {
    final t = coop.updatedAt(sensor);
    return t == null
        ? const SizedBox.shrink()
        : Text(
            tr('Updated ${formatClock(t)}'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5),
          );
  }

  Widget _gauge(
    IconData icon,
    Color color,
    String name,
    (double, double) best,
    String sensor,
    double? value,
    double max,
    String unit,
    StatusLevel level,
  ) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconBadge(icon, color, size: 34),
                const SizedBox(width: 4),
                Flexible(child: _badge(value, level)),
              ],
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: DialGauge(
                value: value,
                max: max,
                best: best,
                unit: unit,
                level: level,
              ),
            ),
            Text(
              tr(name),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              tr('Best: ${best.$1.round()}–${best.$2.round()}$unit'),
              style: const TextStyle(fontSize: 12.5),
            ),
            _updated(sensor),
          ],
        ),
      ),
    ),
  );

  Widget _bar(
    IconData icon,
    Color color,
    String name,
    String detail,
    String sensor,
    double? value,
    double max,
    String unit,
    StatusLevel level,
    List<(double, StatusLevel)> zones,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                IconBadge(icon, color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(name),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(tr(detail), style: const TextStyle(fontSize: 12.5)),
                      _updated(sensor),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      value == null
                          ? '—'
                          : unit == '%'
                          ? '${value.round()}%'
                          : '${value.toStringAsFixed(1)} $unit',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    _badge(value, level),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            ZoneBar(value: value, max: max, zones: zones, level: level),
          ],
        ),
      ),
    ),
  );
}
