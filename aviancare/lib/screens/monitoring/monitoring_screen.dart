import 'package:flutter/material.dart';

import '../../models/coop_models.dart';
import '../../state/aviancare_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/scenario_sheet.dart';
import '../../widgets/status_widgets.dart';

class MonitoringScreen extends StatelessWidget {
  final AvianCareState state;
  const MonitoringScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final r = state.reading;

    return RefreshIndicator(
      onRefresh: state.refreshReadings,
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
        children: [
          GradientCard(
            colors: r.esp32Connected
                ? AppColors.heroGradient
                : AppColors.dangerGradient,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.sensors_rounded, color: AppColors.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.readingSource,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sync Firebase',
                      onPressed: state.autoConnectFirebase,
                      icon: const Icon(Icons.sync_rounded, color: Colors.white),
                    ),
                    IconButton(
                      tooltip: 'Simulate conditions',
                      onPressed: () =>
                          showScenarioSimulatorSheet(context, state),
                      icon: const Icon(Icons.tune_rounded, color: Colors.white),
                    ),
                  ],
                ),
                Text(
                  'Updated ${formatTimeAgo(r.updatedTime)}  ·  Pull to refresh',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Sensor readings',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),

          // Sensor cards (2-column for the circular gauges)
          _buildSensorGrid(context, r, state),
        ],
      ),
    );
  }

  Widget _buildSensorGrid(
    BuildContext context,
    CoopReading r,
    AvianCareState state,
  ) {
    final sensors = [
      _SensorInfo(
        icon: Icons.thermostat_rounded,
        name: 'Temperature',
        sub: 'DHT22 Sensor',
        value: r.tempSensorOk ? r.temperature : 0,
        maxValue: 50,
        unit: '°C',
        ok: r.esp32Connected && r.tempSensorOk,
        level: r.tempSensorOk ? state.temperatureStatus : StatusLevel.critical,
        range: 'Optimal: 24–30°C',
        gradColors: state.temperatureStatus == StatusLevel.normal
            ? AppColors.heroGradient
            : AppColors.warmGradient,
      ),
      _SensorInfo(
        icon: Icons.water_drop_outlined,
        name: 'Humidity',
        sub: 'DHT22 Sensor',
        value: r.humidity,
        maxValue: 100,
        unit: '%',
        ok: r.esp32Connected && r.tempSensorOk,
        level: StatusLevel.normal,
        range: 'Optimal: 50–75%',
        gradColors: AppColors.coolGradient,
      ),
      _SensorInfo(
        icon: Icons.air_rounded,
        name: 'Ammonia (NH₃)',
        sub: 'MQ-137 Sensor',
        value: r.ammoniaSensorOk ? r.ammoniaLevel : 0,
        maxValue: 35,
        unit: 'ppm',
        ok: r.esp32Connected && r.ammoniaSensorOk,
        level: r.ammoniaSensorOk ? state.ammoniaStatus : StatusLevel.critical,
        range: 'Safe: < 15 ppm',
        gradColors: state.ammoniaStatus == StatusLevel.normal
            ? AppColors.heroGradient
            : AppColors.dangerGradient,
      ),
      _SensorInfo(
        icon: Icons.grain_rounded,
        name: 'Feed Level',
        sub: 'Ultrasonic Sensor',
        value: r.feedSensorOk ? r.feedLevel : 0,
        maxValue: 100,
        unit: '%',
        ok: r.esp32Connected && r.feedSensorOk,
        level: state.resourceStatus(r.feedLevel),
        range: 'Alert: ≤ 25%',
        gradColors: state.resourceStatus(r.feedLevel) == StatusLevel.normal
            ? AppColors.heroGradient
            : AppColors.warmGradient,
      ),
      _SensorInfo(
        icon: Icons.local_drink_outlined,
        name: 'Water Level',
        sub: 'Ultrasonic Sensor',
        value: r.waterSensorOk ? r.waterLevel : 0,
        maxValue: 100,
        unit: '%',
        ok: r.esp32Connected && r.waterSensorOk,
        level: state.resourceStatus(r.waterLevel),
        range: 'Alert: ≤ 25%',
        gradColors: state.resourceStatus(r.waterLevel) == StatusLevel.normal
            ? AppColors.coolGradient
            : AppColors.warmGradient,
      ),
    ];

    return Column(
      children: [
        // First 2 as row
        Row(
          children: sensors
              .take(2)
              .map(
                (s) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: s == sensors.elementAt(0) ? 5 : 0,
                      left: s == sensors.elementAt(1) ? 5 : 0,
                    ),
                    child: _SensorGaugeCard(sensor: s),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 10),
        // Remaining as list
        ...sensors
            .skip(2)
            .map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SensorDetailCard(sensor: s),
              ),
            ),
      ],
    );
  }
}

class _SensorInfo {
  final IconData icon;
  final String name;
  final String sub;
  final double value;
  final double maxValue;
  final String unit;
  final bool ok;
  final StatusLevel level;
  final String range;
  final List<Color> gradColors;

  const _SensorInfo({
    required this.icon,
    required this.name,
    required this.sub,
    required this.value,
    required this.maxValue,
    required this.unit,
    required this.ok,
    required this.level,
    required this.range,
    required this.gradColors,
  });
}

class _SensorGaugeCard extends StatelessWidget {
  final _SensorInfo sensor;
  const _SensorGaugeCard({required this.sensor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: sensor.gradColors),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(sensor.icon, color: Colors.white, size: 16),
              ),
              StatusBadge(
                label: sensor.ok ? sensor.level.name.toUpperCase() : 'OFFLINE',
                level: sensor.ok ? sensor.level : StatusLevel.critical,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!sensor.ok)
            const SizedBox(height: 96, child: Center(child: Text("—")))
          else
            AnimatedMetricValue(
              value: sensor.value,
              maxValue: sensor.maxValue,
              unit: sensor.unit,
              level: sensor.level,
              size: 96,
            ),
          const SizedBox(height: 10),
          Text(
            sensor.name,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            sensor.sub,
            style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _SensorDetailCard extends StatelessWidget {
  final _SensorInfo sensor;
  const _SensorDetailCard({required this.sensor});

  @override
  Widget build(BuildContext context) {
    final Color barColor = switch (sensor.level) {
      StatusLevel.normal => AppColors.normal,
      StatusLevel.warning => AppColors.warning,
      StatusLevel.critical => AppColors.critical,
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: sensor.gradColors),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(sensor.icon, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sensor.name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      sensor.ok
                          ? '${sensor.sub} • Online'
                          : '${sensor.sub} • Offline',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: sensor.ok
                            ? AppColors.textSecondary
                            : AppColors.critical,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: sensor.ok ? sensor.level.name.toUpperCase() : 'OFFLINE',
                level: sensor.ok ? sensor.level : StatusLevel.critical,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                sensor.ok
                    ? '${sensor.value.toStringAsFixed(sensor.value >= 100 ? 0 : 1)} ${sensor.unit}'
                    : 'Unavailable',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                sensor.range,
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(
                begin: 0,
                end: sensor.ok
                    ? (sensor.value / sensor.maxValue).clamp(0.0, 1.0)
                    : 0,
              ),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOut,
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 9,
                backgroundColor: AppColors.border,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
