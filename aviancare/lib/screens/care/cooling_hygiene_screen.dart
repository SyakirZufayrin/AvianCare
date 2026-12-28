import 'package:flutter/material.dart';

import '../../models/coop_models.dart';
import '../../state/aviancare_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/status_widgets.dart';

class CoolingHygieneScreen extends StatelessWidget {
  final AvianCareState state;
  final int selectedSegment;
  final ValueChanged<int> onChanged;
  const CoolingHygieneScreen({
    super.key,
    required this.state,
    required this.selectedSegment,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: AppColors.background,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.ac_unit_rounded, size: 17),
                label: Text('Cooling'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.cleaning_services_rounded, size: 17),
                label: Text('Hygiene'),
              ),
            ],
            selected: {selectedSegment},
            onSelectionChanged: (s) => onChanged(s.first),
          ),
        ),
        Expanded(
          child: selectedSegment == 0
              ? _CoolingTab(state: state)
              : _HygieneTab(state: state),
        ),
      ],
    );
  }
}

class _CoolingTab extends StatelessWidget {
  final AvianCareState state;
  const _CoolingTab({required this.state});

  @override
  Widget build(BuildContext context) {
    final r = state.reading;
    final active = state.isFanOn;

    return RefreshIndicator(
      onRefresh: state.refreshReadings,
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
        children: [
          // Big temperature status card
          GradientCard(
            colors: active ? AppColors.warmGradient : AppColors.heroGradient,
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Fan status',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 13,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        !r.esp32Connected
                            ? 'OFFLINE'
                            : active
                            ? 'RUNNING'
                            : 'STANDBY',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text.rich(
                            TextSpan(
                              text: r.tempSensorOk && r.esp32Connected
                                  ? r.temperature.toStringAsFixed(1)
                                  : '—',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 44,
                                fontWeight: FontWeight.w800,
                              ),
                              children: [
                                const TextSpan(
                                  text: ' °C',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Icon(
                      Icons.wind_power_rounded,
                      color: Colors.white70,
                      size: 56,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Auto-cooling threshold: > ${AvianCareState.tempThreshold.toStringAsFixed(1)}°C',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: _ActuatorCard(
                  icon: Icons.wind_power_rounded,
                  name: 'Cooling Fan',
                  detail: 'DC Motor',
                  isOn: state.isFanOn,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActuatorCard(
                  icon: Icons.water_rounded,
                  name: 'Water Pump',
                  detail: 'Water refill',
                  isOn: state.isPumpOn,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.infoBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.info.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.info,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'The ESP32E turns the fan on above 30°C. The pump starts at 25% water and stops at 80%.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          SectionHeader(title: 'Recent activity'),
          const SizedBox(height: 10),

          ...state.coolingHistory.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: item.fanStatus
                              ? AppColors.warmGradient
                              : AppColors.heroGradient,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.fanStatus
                            ? Icons.ac_unit_rounded
                            : Icons.check_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.coolingStatus,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Trigger: ${item.triggerTemp.toStringAsFixed(1)}°C • Fan: ${item.fanStatus ? "ON" : "OFF"} • Pump: ${item.pumpStatus ? "ON" : "OFF"}',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatTimeAgo(item.timestamp),
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActuatorCard extends StatelessWidget {
  final IconData icon;
  final String name;
  final String detail;
  final bool isOn;

  const _ActuatorCard({
    required this.icon,
    required this.name,
    required this.detail,
    required this.isOn,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isOn
              ? AppColors.warmGradient
              : [AppColors.surfaceVariant, AppColors.surfaceVariant],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isOn ? Colors.transparent : AppColors.border),
        boxShadow: isOn
            ? [
                BoxShadow(
                  color: AppColors.warning.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(
                icon,
                color: isOn ? Colors.white : AppColors.textSecondary,
                size: 24,
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isOn
                      ? Colors.white.withValues(alpha: 0.25)
                      : AppColors.border,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isOn ? 'ON' : 'OFF',
                  style: TextStyle(
                    color: isOn ? Colors.white : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            name,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isOn ? Colors.white : AppColors.textPrimary,
            ),
          ),
          Text(
            detail,
            style: TextStyle(
              fontSize: 11.5,
              color: isOn
                  ? Colors.white.withValues(alpha: 0.75)
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HygieneTab extends StatelessWidget {
  final AvianCareState state;
  const _HygieneTab({required this.state});

  @override
  Widget build(BuildContext context) {
    final r = state.reading;
    final status = state.hygieneStatus;
    final (List<Color> gradColors, String emoji) = switch (status) {
      HygieneStatus.good => (AppColors.heroGradient, '🌿'),
      HygieneStatus.moderate => (AppColors.warmGradient, '⚠️'),
      HygieneStatus.poor => (AppColors.dangerGradient, '🚨'),
    };
    final label = switch (status) {
      HygieneStatus.good => 'Good Hygiene',
      HygieneStatus.moderate => 'Moderate — Clean Soon',
      HygieneStatus.poor => 'Poor — Clean Now!',
    };

    return RefreshIndicator(
      onRefresh: state.refreshReadings,
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
        children: [
          GradientCard(
            colors: gradColors,
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Ammonia · MQ-137',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 13,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        r.ammoniaSensorOk && r.esp32Connected
                            ? '$emoji $label'
                            : 'Unavailable',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text.rich(
                            TextSpan(
                              text: r.ammoniaSensorOk && r.esp32Connected
                                  ? r.ammoniaLevel.toStringAsFixed(1)
                                  : '—',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 44,
                                fontWeight: FontWeight.w800,
                              ),
                              children: [
                                const TextSpan(
                                  text: ' ppm',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Icon(Icons.air_rounded, color: Colors.white70, size: 56),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Safe: < 15 ppm • Warning: 15–24.9 • Critical: ≥ 25 ppm',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 11.5,
                  ),
                ),
                if (status != HygieneStatus.good) ...[
                  const SizedBox(height: 14),
                  Material(
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        state.markCoopCleaned();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Cleaning logged! Hygiene status updated.',
                            ),
                          ),
                        );
                      },
                      child: Ink(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.check_circle_outline_rounded,
                                color: AppColors.primary,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Mark Coop as Cleaned',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),
          SectionHeader(title: 'Cleaning History'),
          const SizedBox(height: 10),

          ...state.hygieneHistory.map(
            (record) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: switch (record.status) {
                            HygieneStatus.good => AppColors.heroGradient,
                            HygieneStatus.moderate => AppColors.warmGradient,
                            HygieneStatus.poor => AppColors.dangerGradient,
                          },
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.cleaning_services_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            record.note,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'NH₃: ${record.ammoniaLevel.toStringAsFixed(1)} ppm • ${record.status.name.toUpperCase()}',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatTimeAgo(record.timestamp),
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
