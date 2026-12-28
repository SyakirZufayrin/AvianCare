import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';

class AvianCareLogo extends StatelessWidget {
  final double size;
  const AvianCareLogo({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F4),
        borderRadius: BorderRadius.circular(size * 0.26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset('assets/images/aviancare_logo.jpg', fit: BoxFit.cover),
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String label;
  final StatusLevel level;
  final bool compact;

  const StatusBadge({
    super.key,
    required this.label,
    required this.level,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg) = switch (level) {
      StatusLevel.normal => (AppColors.normal, AppColors.normalBg),
      StatusLevel.warning => (AppColors.warning, AppColors.warningBg),
      StatusLevel.critical => (AppColors.critical, AppColors.criticalBg),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: compact ? 10 : 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          GestureDetector(
            onTap: onAction,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class GradientCard extends StatelessWidget {
  final Widget child;
  final List<Color> colors;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;

  const GradientCard({
    super.key,
    required this.child,
    required this.colors,
    this.borderRadius,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: borderRadius ?? BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: padding ?? const EdgeInsets.all(20),
      child: child,
    );
  }
}

class AnimatedMetricValue extends StatelessWidget {
  final double value;
  final double maxValue;
  final String unit;
  final StatusLevel level;
  final double size;
  final bool onDark;

  const AnimatedMetricValue({
    super.key,
    required this.value,
    required this.maxValue,
    required this.unit,
    required this.level,
    this.size = 92,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color ringColor = onDark
        ? Colors.white
        : switch (level) {
            StatusLevel.normal => AppColors.normal,
            StatusLevel.warning => AppColors.warning,
            StatusLevel.critical => AppColors.critical,
          };
    final Color trackColor = onDark
        ? Colors.white.withValues(alpha: 0.24)
        : ringColor.withValues(alpha: 0.15);
    final Color textColor = onDark ? Colors.white : AppColors.textPrimary;
    final Color unitColor = onDark
        ? Colors.white.withValues(alpha: 0.85)
        : AppColors.textSecondary;
    final percent = (value / maxValue).clamp(0.0, 1.0);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: percent),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOut,
              builder: (context, v, child) => CircularProgressIndicator(
                value: v,
                strokeWidth: 7.5,
                backgroundColor: trackColor,
                valueColor: AlwaysStoppedAnimation<Color>(ringColor),
                strokeCap: StrokeCap.round,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value.toStringAsFixed(value >= 100 ? 0 : 1),
                    style: TextStyle(
                      fontSize: size * 0.21,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                      height: 1.05,
                    ),
                  ),
                ),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: size * 0.125,
                    fontWeight: FontWeight.w600,
                    color: unitColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String formatTimeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}
