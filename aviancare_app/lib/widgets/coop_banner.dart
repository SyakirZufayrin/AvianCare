import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class CoopBanner extends StatelessWidget {
  final Widget child;
  const CoopBanner({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: _night,
      borderRadius: BorderRadius.circular(28),
    ),
    child: CustomPaint(
      painter: const _Farm(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 16, 26),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: .62,
            child: DefaultTextStyle(
              style: Theme.of(context).textTheme.bodyMedium!
                  .copyWith(color: Colors.white),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The same scene without a frame, for the top of the sign-in page. The
/// lowest [covered] pixels stay free for what lies over it.
class FarmBackdrop extends StatelessWidget {
  const FarmBackdrop({super.key, required this.covered, required this.child});
  final double covered;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: DecoratedBox(
      decoration: const BoxDecoration(gradient: _night),
      child: Padding(
        padding: EdgeInsets.only(bottom: covered),
        child: CustomPaint(painter: const _Farm(), child: child),
      ),
    ),
  );
}

const _night = LinearGradient(
  colors: [AppColors.primaryDeep, Color(0xff4546a4), Color(0xff8580ed)],
  end: Alignment.topRight,
  begin: Alignment.bottomLeft,
);

class _Farm extends CustomPainter {
  const _Farm();
  @override
  void paint(Canvas c, Size size) {
    final k = (size.width / 350).clamp(.7, 1.25);
    c.translate(size.width, size.height);
    c.scale(k);
    c.translate(-150, -160);
    Paint ink(int x) => Paint()..color = Color(x);
    void oval(double x, double y, double w, double h, int color) => c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: w, height: h),
      ink(color),
    );
    void box(double x, double y, double w, double h, int color) => c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        const Radius.circular(2),
      ),
      ink(color),
    );
    const gold = 0xffffca68,
        cream = 0xfffff4dc,
        red = 0xffff7161,
        night = 0xff222453;
    oval(104, 57, 92, 92, 0x18ffffff);
    oval(104, 57, 72, 72, 0x24ffffff);
    oval(104, 57, 56, 56, gold);
    for (final p in const [
      Offset(28, 43),
      Offset(57, 20),
      Offset(135, 23),
      Offset(15, 86),
    ]) {
      c.drawCircle(p, 1.6, ink(cream));
    }
    for (final x in [51.0, 120.0]) {
      final y = x == 51 ? 57.0 : 74.0;
      box(x - 15, y, 48, 5, 0xbfffffff);
      oval(x + 4, y, 18, 12, cream);
      oval(x + 14, y, 12, 8, cream);
    }
    oval(140, 163, 248, 133, 0xff7772d7);
    oval(21, 167, 200, 95, 0xff514fb2);
    for (final x in [47.0, 62.0, 135.0]) {
      oval(x, 107, 15, x == 62 ? 55 : 38, 0xff313478);
      box(x - 1, 111, 2, 26, night);
    }
    box(74, 95, 52, 40, cream);
    c.drawPath(
      Path()
        ..moveTo(74, 96)
        ..lineTo(99, 75)
        ..lineTo(126, 96)
        ..close(),
      ink(cream),
    );
    c.drawPath(
      Path()
        ..moveTo(69, 98)
        ..lineTo(99, 73)
        ..lineTo(131, 98),
      ink(red)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    box(91, 107, 17, 27, night);
    oval(100, 94, 10, 10, 0xff4846be);
    oval(127, 171, 283, 91, night);
    _paintHen(c);
    for (final x in [10.0, 105.0, 120.0, 133.0]) {
      oval(x, 140 + x % 7, 7, 3, 0xff7772d7);
    }
  }

  @override
  bool shouldRepaint(_Farm oldDelegate) => false;
}

/// The hen of the banner, standing at (68, 147) and facing left.
void _paintHen(Canvas c) {
  Paint ink(int x) => Paint()..color = Color(x);
  void oval(double x, double y, double w, double h, int color) => c.drawOval(
    Rect.fromCenter(center: Offset(x, y), width: w, height: h),
    ink(color),
  );
  void box(double x, double y, double w, double h, int color) => c.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, w, h),
      const Radius.circular(2),
    ),
    ink(color),
  );
  const gold = 0xffffca68,
      cream = 0xfffff4dc,
      red = 0xffff7161,
      night = 0xff222453;
  for (final x in [62.0, 74.0]) {
    box(x, 137, 3, 10, gold);
    box(x - 5, 145, 8, 2, gold);
  }
  oval(87, 117, 13, 23, cream);
  oval(68, 125, 46, 32, cream);
  oval(51, 115, 22, 31, cream);
  oval(46, 99, 7, 10, red);
  oval(52, 98, 7, 13, red);
  oval(58, 101, 7, 8, red);
  oval(47, 117, 7, 9, red);
  c.drawPath(
    Path()
      ..moveTo(41, 106)
      ..lineTo(32, 112)
      ..lineTo(41, 114)
      ..close(),
    ink(gold),
  );
  oval(48, 109, 4, 4, night);
  oval(71, 124, 24, 15, 0xffffcf86);
}

/// The hen's head in a round badge, as the face of the advisor.
class HenAvatar extends StatelessWidget {
  const HenAvatar({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: CustomPaint(size: Size.square(size), painter: const _HenFace()),
  );
}

class _HenFace extends CustomPainter {
  const _HenFace();
  @override
  void paint(Canvas c, Size size) {
    c.drawPaint(Paint()..color = const Color(0xff8580ed));
    c.scale(size.width / 54);
    c.translate(-28, -86);
    _paintHen(c);
  }

  @override
  bool shouldRepaint(_HenFace oldDelegate) => false;
}
