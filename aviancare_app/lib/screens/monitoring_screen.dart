import 'package:flutter/material.dart';

import '../logic/coop_rules.dart';
import '../models/models.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/history_chart.dart';
import '../widgets/status_widgets.dart';
import 'dashboard_screen.dart';

class MonitoringScreen extends StatelessWidget {
  const MonitoringScreen({super.key, required this.coop});
  final CoopController coop;

  @override
  Widget build(BuildContext context) {
    final r = coop.reading;
    return RefreshIndicator(
      onRefresh: coop.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 32),
        children: [
          SourceRow(coop: coop),
          const SectionHeader(title: 'Sensor readings'),
          const SizedBox(height: 10),
          Row(
            children: [
              _gauge(
                'Temperature',
                'Best: 24–30°C',
                r?.temperature,
                50,
                '°C',
                CoopRules.temperature(r?.temperature),
              ),
              const SizedBox(width: 10),
              _gauge(
                'Humidity',
                'Best: 50–75%',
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
            'Ammonia (NH₃)',
            'MQ-137 · safe below 15 ppm',
            r?.ammonia,
            35,
            'ppm',
            CoopRules.ammonia(r?.ammonia),
          ),
          _bar(
            Icons.grain_rounded,
            'Feed level',
            'Ultrasonic · alert at 25%',
            r?.feed,
            100,
            '%',
            CoopRules.resource(r?.feed),
          ),
          _bar(
            Icons.local_drink_outlined,
            'Water level',
            'Ultrasonic · alert at 25%',
            r?.water,
            100,
            '%',
            CoopRules.resource(r?.water),
          ),
          const SizedBox(height: 10),
          const SectionHeader(title: 'History'),
          const SizedBox(height: 10),
          HistoryChart(samples: coop.samples),
        ],
      ),
    );
  }

  Widget _badge(double? value, StatusLevel level) => value == null
      ? const StatusBadge(label: 'No data', level: StatusLevel.warning)
      : StatusBadge(label: levelLabel(level), level: level);

  Widget _gauge(
    String name,
    String range,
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
            _badge(value, level),
            const SizedBox(height: 14),
            if (value == null)
              const SizedBox(
                height: 96,
                child: Center(child: Text('—', style: TextStyle(fontSize: 24))),
              )
            else
              AnimatedMetricValue(
                value: value,
                maxValue: max,
                unit: unit,
                level: level,
                size: 96,
              ),
            const SizedBox(height: 10),
            Text(
              name,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(range, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    ),
  );

  Widget _bar(
    IconData icon,
    String name,
    String detail,
    double? value,
    double max,
    String unit,
    StatusLevel level,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(detail, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                _badge(value, level),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value == null
                  ? 'Unavailable'
                  : '${value.toStringAsFixed(unit == '%' ? 0 : 1)} $unit',
              style: TextStyle(
                fontSize: value == null ? 16 : 22,
                fontWeight: FontWeight.w800,
                color: value == null
                    ? AppColors.textSecondary
                    : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: ((value ?? 0) / max).clamp(0, 1),
              minHeight: 9,
              borderRadius: BorderRadius.circular(8),
              backgroundColor: AppColors.border,
              color: levelColors(level).$1,
            ),
          ],
        ),
      ),
    ),
  );
}
