import 'package:flutter/material.dart';

import '../../models/coop_models.dart';
import '../../state/aviancare_state.dart';
import '../../theme/app_theme.dart';

void showScenarioSimulatorSheet(BuildContext context, AvianCareState state) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final scenarios = [
        (
          CoopScenario.normal,
          '✅  Normal Conditions',
          '28.4°C • 8.5 ppm NH₃ • Feed 78% • Water 84%',
          AppColors.heroGradient,
        ),
        (
          CoopScenario.hotWeather,
          '🌡️  Hot Weather — Cooling Active',
          '33.6°C • Fan & Pump ON • Critical alert',
          AppColors.warmGradient,
        ),
        (
          CoopScenario.poorHygiene,
          '💨  High Ammonia — Poor Hygiene',
          '27.4 ppm NH₃ • Critical • Cleaning needed',
          AppColors.dangerGradient,
        ),
        (
          CoopScenario.lowResources,
          '📦  Low Feed & Water',
          'Feed 14% • Water 18% • Refill alert',
          [AppColors.warning, AppColors.accentDark],
        ),
        (
          CoopScenario.sensorOffline,
          '📡  ESP32 / Sensor Offline',
          'No connection • MQ-135 unavailable',
          [AppColors.textSecondary, const Color(0xFF37474F)],
        ),
      ];

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'IoT Demo Simulator',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Preview alerts and system behaviour without hardware.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            ...scenarios.map((item) {
              final (scenario, title, sub, colors) = item;
              final selected = state.currentScenario == scenario;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () {
                    state.applyScenario(scenario);
                    Navigator.pop(ctx);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: selected
                          ? LinearGradient(colors: colors)
                          : null,
                      color: selected ? null : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected ? Colors.transparent : AppColors.border,
                        width: 1,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: colors.first.withValues(alpha: 0.3),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : [],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                sub,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: selected
                                      ? Colors.white.withValues(alpha: 0.8)
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (selected)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      );
    },
  );
}
