import 'package:flutter/material.dart';

import '../../models/coop_models.dart';
import '../../state/aviancare_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/status_widgets.dart';
import '../advisor/ai_advisor_screen.dart';

class NotificationScreen extends StatefulWidget {
  final AvianCareState state;
  const NotificationScreen({super.key, required this.state});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final all = widget.state.notifications;
    final filtered = switch (_filter) {
      'Alerts' => all.where((n) => n.severity != StatusLevel.normal).toList(),
      'Unread' => all.where((n) => !n.isRead).toList(),
      _ => all,
    };

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAiAdvisorPopup(context, widget.state),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.auto_awesome_rounded, size: 20),
        label: Text(
          'AI Advisor',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ),
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          if (widget.state.unreadNotificationsCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: () {
                  widget.state.markAllNotificationsRead();
                  setState(() {});
                },
                child: Text(
                  'Mark all read',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Wrap(
              runSpacing: 4,
              children: ['All', 'Alerts', 'Unread'].map((label) {
                final selected = _filter == label;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    showCheckmark: false,
                    label: Text(
                      label,
                      style: TextStyle(
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    selected: selected,
                    selectedColor: AppColors.primaryLight,
                    checkmarkColor: AppColors.primary,
                    onSelected: (_) => setState(() => _filter = label),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.notifications_none_rounded,
                          size: 48,
                          color: AppColors.border,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No notifications here.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    itemCount: filtered.length,
                    itemBuilder: (_, index) {
                      final n = filtered[index];
                      final Color fg = switch (n.severity) {
                        StatusLevel.normal => AppColors.normal,
                        StatusLevel.warning => AppColors.warning,
                        StatusLevel.critical => AppColors.critical,
                      };
                      final List<Color> gradColors = switch (n.severity) {
                        StatusLevel.normal => AppColors.heroGradient,
                        StatusLevel.warning => AppColors.warmGradient,
                        StatusLevel.critical => AppColors.dangerGradient,
                      };

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GestureDetector(
                          onTap: () {
                            widget.state.markNotificationRead(n.notificationId);
                            setState(() {});
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: n.isRead
                                  ? Colors.white
                                  : AppColors.primaryLight.withValues(
                                      alpha: 0.5,
                                    ),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: n.isRead
                                    ? AppColors.border
                                    : AppColors.primary.withValues(alpha: 0.3),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Coloured top strip
                                Container(
                                  height: 4,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: gradColors,
                                    ),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(18),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          StatusBadge(
                                            label: n.severity.name
                                                .toUpperCase(),
                                            level: n.severity,
                                          ),
                                          const Spacer(),
                                          if (!n.isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                color: AppColors.primary,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          const SizedBox(width: 6),
                                          Text(
                                            formatTimeAgo(n.timestamp),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        n.title,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        n.message,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: fg.withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: fg.withValues(alpha: 0.2),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.lightbulb_outline_rounded,
                                              size: 15,
                                              color: fg,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                n.recommendedAction,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
