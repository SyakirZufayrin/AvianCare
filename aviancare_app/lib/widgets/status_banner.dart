import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../models/models.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';

/// Says why the background is orange or red.
class StatusBanner extends StatelessWidget {
  const StatusBanner({super.key, required this.issues, required this.onTap});
  final List<CoopIssue> issues;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (issues.isEmpty) return const SizedBox.shrink();
    final critical = issues.first.level == StatusLevel.critical;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      child: Material(
        color: critical ? AppColors.criticalBanner : AppColors.warningBanner,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  critical ? Icons.error_rounded : Icons.warning_rounded,
                  color: Colors.white,
                  size: 34,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(critical ? 'Critical: act now' : 'Action needed'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        issues.map((i) => tr(i.text)).join(' · '),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
