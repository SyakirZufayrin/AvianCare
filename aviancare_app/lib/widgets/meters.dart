import 'dart:math';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Fills the space behind [child] like a tank, up to [level] percent.
class TankFill extends StatelessWidget {
  const TankFill({
    super.key,
    required this.level,
    required this.color,
    required this.child,
  });
  final double? level;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: ((level ?? 0) / 100).clamp(0, 1)),
    duration: const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (_, v, child) =>
        CustomPaint(painter: _Tank(v, color), child: child),
    child: child,
  );
}

class _Tank extends CustomPainter {
  const _Tank(this.level, this.color);
  final double level;
  final Color color;

  @override
  void paint(Canvas c, Size size) {
    if (level <= 0) return;
    void wave(double shift, double alpha) {
      final top = size.height * (1 - level);
      final path = Path()..moveTo(0, size.height);
      for (var x = 0.0; x < size.width + 4; x += 4) {
        path.lineTo(x, top + 4 * sin(x / size.width * 2 * pi + shift));
      }
      path
        ..lineTo(size.width + 4, size.height)
        ..close();
      c.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
    }

    wave(0, .13);
    wave(2.4, .15);
  }

  @override
  bool shouldRepaint(_Tank old) => old.level != level || old.color != color;
}

/// A dial from 0 to [max] with the best range marked on its track.
class DialGauge extends StatelessWidget {
  const DialGauge({
    super.key,
    required this.value,
    required this.max,
    required this.best,
    required this.unit,
    required this.level,
  });
  final double? value;
  final double max;
  final (double, double) best;
  final String unit;
  final StatusLevel level;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 116,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: ((value ?? 0) / max).clamp(0, 1)),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => CustomPaint(
        painter: _Dial(v, best.$1 / max, best.$2 / max, levelColors(level).$1),
        child: child,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value == null ? '—' : value!.toStringAsFixed(1),
            style: const TextStyle(
              fontSize: 27,
              height: 1.1,
              fontWeight: FontWeight.w800,
              letterSpacing: -.8,
              color: AppColors.textPrimary,
            ),
          ),
          Text(unit, style: const TextStyle(fontSize: 13)),
        ],
      ),
    ),
  );
}

class _Dial extends CustomPainter {
  const _Dial(this.value, this.low, this.high, this.color);
  final double value, low, high;
  final Color color;

  @override
  void paint(Canvas c, Size size) {
    final area = (Offset.zero & size).deflate(8);
    void arc(double from, double to, Color color, double width) => c.drawArc(
      area,
      pi * (.75 + 1.5 * from),
      pi * 1.5 * (to - from),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
    arc(0, 1, AppColors.border, 11);
    arc(low, high, const Color(0xFFA9E3D0), 11);
    if (value > 0) arc(0, value, color, 11);
  }

  @override
  bool shouldRepaint(_Dial old) => old.value != value || old.color != color;
}

/// A bar split into its safe, warning and critical ranges, with a marker.
class ZoneBar extends StatelessWidget {
  const ZoneBar({
    super.key,
    required this.value,
    required this.max,
    required this.zones,
    required this.level,
  });
  final double? value;
  final double max;

  /// Where each range ends, from left to right. The last one ends at [max].
  final List<(double, StatusLevel)> zones;
  final StatusLevel level;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: ((value ?? 0) / max).clamp(0, 1)),
    duration: const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (_, v, _) => CustomPaint(
      size: const Size(double.infinity, 20),
      painter: _Zones(value == null ? null : v, [
        for (final z in zones) (z.$1 / max, z.$2),
      ], levelColors(level).$1),
    ),
  );
}

class _Zones extends CustomPainter {
  const _Zones(this.value, this.zones, this.color);
  final double? value;
  final List<(double, StatusLevel)> zones;
  final Color color;

  @override
  void paint(Canvas c, Size size) {
    final y = size.height / 2;
    final v = value;
    var from = 0.0;
    for (final (to, level) in zones) {
      c.drawRRect(
        RRect.fromLTRBR(
          from * size.width + (from == 0 ? 0 : 1.5),
          y - 5,
          to * size.width - (to == 1 ? 0 : 1.5),
          y + 5,
          const Radius.circular(5),
        ),
        Paint()
          ..color = v == null
              ? AppColors.border
              : switch (level) {
                  StatusLevel.normal => const Color(0xFFA9E3D0),
                  StatusLevel.warning => const Color(0xFFFFCF8F),
                  StatusLevel.critical => const Color(0xFFF7A9B8),
                },
      );
      from = to;
    }
    if (v == null) return;
    final at = Offset((v * size.width).clamp(10, size.width - 10), y);
    c.drawCircle(at, 10, Paint()..color = Colors.white);
    c.drawCircle(at, 8, Paint()..color = color);
    c.drawCircle(at, 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Zones old) => old.value != value || old.color != color;
}

/// An icon that turns while [spinning], unless animations are switched off.
class SpinningIcon extends StatefulWidget {
  const SpinningIcon(this.icon, {super.key, required this.spinning});
  final IconData icon;
  final bool spinning;
  @override
  State<SpinningIcon> createState() => _SpinningIconState();
}

class _SpinningIconState extends State<SpinningIcon>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  void _sync() {
    final run = widget.spinning && !MediaQuery.disableAnimationsOf(context);
    if (run && !_turn.isAnimating) _turn.repeat();
    if (!run) _turn.reset();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SpinningIcon old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _turn,
    child: Icon(widget.icon, color: Colors.white, size: 44),
  );
}
