import 'package:aviancare/main.dart';
import 'package:aviancare/services/auth_service.dart';
import 'package:aviancare/services/coop_source.dart';
import 'package:aviancare/services/settings_store.dart';
import 'package:aviancare/state/auth_controller.dart';
import 'package:aviancare/theme/app_theme.dart';
import 'package:aviancare/widgets/advisor_popup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SimulatedCoopSource sim;

  Future<void> start(WidgetTester t, {Size size = const Size(360, 800)}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(
      AvianCareApp(
        auth: AuthController(LocalAuthService(prefs, iterations: 10)),
        settings: SettingsStore(prefs),
        createSource: (_) => sim = SimulatedCoopSource(),
      ),
    );
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pump();
    await t.tap(f.first);
    await settle(t);
  }

  Future<void> fill(WidgetTester t, String label, String text) =>
      t.enterText(find.widgetWithText(TextFormField, label), text);

  Future<void> ask(WidgetTester t, String question) async {
    await t.enterText(find.byType(TextField).last, question);
    await tap(t, find.byTooltip('Send'));
  }

  Future<void> register(WidgetTester t) async {
    await tap(t, find.text('Create Account'));
    await fill(t, 'Full Name', 'Aina Binti Ali');
    await fill(t, 'Email Address', 'aina@mail.com');
    await fill(t, 'Phone Number', '0123456789');
    await fill(t, 'Password', 'password1');
    await fill(t, 'Confirm Password', 'password1');
    await tap(t, find.widgetWithText(ElevatedButton, 'Create Account'));
  }

  Future<void> finish(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  }

  testWidgets('sign-in rejects unknown accounts; full account journey', (
    t,
  ) async {
    await start(t);
    await fill(t, 'Email Address', 'aina@mail.com');
    await fill(t, 'Password', 'password1');
    await tap(t, find.text('Log In'));
    expect(find.text('Incorrect email or password.'), findsOneWidget);

    await register(t);
    expect(find.text('Hello, Aina'), findsOneWidget);
    expect(find.text('Demo data'), findsWidgets);

    await tap(t, find.text('Profile'));
    await tap(t, find.text('Edit profile'));
    await fill(t, 'Coop Name', 'Reban Aina');
    await fill(t, 'Number of Hens', '12');
    await tap(t, find.text('Save'));
    await tap(t, find.text('Home'));
    expect(find.text('Reban Aina'), findsOneWidget);
    expect(find.text('12 hens'), findsOneWidget);

    for (var i = 0; i < 5; i++) {
      await settle(t); // until the message has gone
    }
    await tap(t, find.text('Profile').last);
    await t.drag(find.text('Phone notifications'), const Offset(0, -600));
    await settle(t);
    await tap(t, find.text('Log Out'));
    await tap(t, find.widgetWithText(TextButton, 'Log Out'));
    expect(find.text('Welcome back'), findsOneWidget);
    await fill(t, 'Email Address', 'aina@mail.com');
    await fill(t, 'Password', 'password1');
    await tap(t, find.text('Log In'));
    expect(find.text('Reban Aina'), findsWidgets);
    await finish(t);
  });

  for (final size in const [Size(320, 640), Size(360, 800), Size(1000, 800)]) {
    testWidgets('every screen fits at ${size.width}px in every scenario', (
      t,
    ) async {
      await start(t, size: size);
      await register(t);
      for (final s in DemoScenario.values) {
        sim.setScenario(s);
        await settle(t);
        for (final tab in ['Monitor', 'Care', 'Profile', 'Home']) {
          await tap(t, find.text(tab).last);
          if (tab == 'Care') {
            await tap(t, find.text('Hygiene').last);
            await tap(t, find.text('Cooling').last);
          }
        }
      }
      await t.pump(const Duration(seconds: 60));
      await settle(t);
      await finish(t);
    });
  }

  for (final width in const [360.0, 800.0]) {
    testWidgets('text and icons stay readable on every colour at ${width}px', (
      t,
    ) async {
      await start(t, size: Size(width, 2400));
      await register(t);
      final pages = <Color>{};
      final hidden = <String>{};
      for (final s in DemoScenario.values) {
        sim.setScenario(s);
        for (var i = 0; i < 25; i++) {
          await settle(t);
        }
        for (final tab in ['Monitor', 'Care', 'Hygiene', 'Profile', 'Home']) {
          await tap(t, find.text(tab).last);
          pages.add(
            t.widget<Scaffold>(find.byType(Scaffold).last).backgroundColor!,
          );
          for (final e in find.byType(RichText).evaluate()) {
            final span = (e.widget as RichText).text;
            final icon = span.style?.fontFamily?.contains('Icons') ?? false;
            final ratio = worstContrast(e, span.style!.color!);
            if (ratio < (icon ? 3 : 4.5)) {
              hidden.add(
                '${s.name}/$tab "${icon ? 'icon' : span.toPlainText()}" '
                '${ratio.toStringAsFixed(1)}',
              );
            }
          }
        }
        await tap(t, find.text('Care').last);
        await tap(t, find.text('Cooling').last);
      }
      expect(pages, {
        AppColors.background,
        AppColors.warningPage,
        AppColors.criticalPage,
      });
      expect(hidden, isEmpty, reason: hidden.join('\n'));
      await finish(t);
    });
  }

  testWidgets('only the activity list scrolls, and it can be cleared', (
    t,
  ) async {
    await start(t, size: const Size(360, 1200));
    await register(t);
    for (var i = 0; i < 8; i++) {
      sim.setScenario(i.isEven ? DemoScenario.hotWeather : DemoScenario.normal);
      for (var j = 0; j < 25; j++) {
        await settle(t);
      }
    }
    await tap(t, find.text('Care').last);
    final box = find.ancestor(
      of: find.textContaining('turned').first,
      matching: find.byType(ListView),
    );
    final title = t.getTopLeft(find.text('Recent activity'));
    final first = t.getTopLeft(
      find.descendant(of: box, matching: find.byType(ListTile)).first,
    );
    expect(
      t.getBottomLeft(box).dy,
      t.getTopLeft(find.byType(NavigationBar)).dy,
      reason: 'the list reaches the bottom',
    );
    await t.drag(box, const Offset(0, -150));
    await t.pump();
    expect(t.getTopLeft(find.text('Recent activity')), title);
    expect(
      find
          .descendant(of: box, matching: find.byType(ListTile))
          .evaluate()
          .any(
            (e) =>
                (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy <
                first.dy,
          ),
      isTrue,
    );

    await tap(t, find.text('Clear'));
    await tap(t, find.text('Cancel'));
    expect(find.byType(ListTile), findsWidgets);
    await tap(t, find.text('Clear'));
    await tap(t, find.text('Clear').last);
    expect(
      find.text('Fan and pump activity will be listed here.'),
      findsOneWidget,
    );
    expect(find.text('Clear'), findsNothing);
    await finish(t);
  });

  for (final size in const [Size(320, 568), Size(740, 360), Size(800, 1280)]) {
    testWidgets('advisor pop-up fits $size, also with the keyboard', (t) async {
      await start(t, size: const Size(800, 1280));
      await register(t);
      t.view.physicalSize = size;
      await settle(t);
      await tap(t, find.byTooltip('AI Advisor'));
      await tap(t, find.text(AdvisorTopic.feed.question));
      expect(find.textContaining('110–120 g'), findsOneWidget);
      t.view.viewInsets = FakeViewPadding(bottom: size.height * .5);
      await settle(t);
      await ask(t, 'telur');
      expect(find.textContaining('kulit tiram'), findsOneWidget);
      t.view.resetViewInsets();
      await settle(t);
      await t.tapAt(const Offset(4, 4));
      await settle(t);
      expect(find.byTooltip('Send'), findsNothing);
      await finish(t);
    });
  }

  testWidgets('advisor button floats on every page and can be dragged', (
    t,
  ) async {
    await start(t);
    await register(t);
    final bubble = find.byTooltip('AI Advisor');
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('AI Advisor'),
      ),
      findsNothing,
    );
    expect(t.getCenter(bubble).dx, greaterThan(300));
    await t.drag(bubble, const Offset(-250, -300));
    await settle(t);
    final moved = t.getCenter(bubble);
    expect(moved.dx, 40, reason: 'rests at the left side');
    expect(find.byTooltip('Send'), findsNothing, reason: 'a drag is no tap');
    for (final tab in ['Monitor', 'Care', 'Profile', 'Home']) {
      await tap(t, find.text(tab).last);
      expect(t.getCenter(bubble), moved);
    }
    await t.drag(bubble, const Offset(-900, -2000));
    await settle(t);
    expect(t.getTopLeft(bubble).dy, greaterThan(0), reason: 'stays on screen');
    await tap(t, bubble);
    expect(find.text('Common questions'), findsOneWidget);
    await finish(t);
  });

  testWidgets('alerts, cleaning and advisor work', (t) async {
    await start(t);
    await register(t);
    sim.setScenario(DemoScenario.poorHygiene);
    await settle(t);
    expect(find.textContaining('High ammonia'), findsWidgets);
    expect(find.text('Critical: act now'), findsOneWidget);
    await tap(t, find.byTooltip('Alerts'));
    expect(find.text('Unread (1)'), findsOneWidget);
    await tap(t, find.byTooltip('Mark all as read'));
    expect(find.text('Unread (0)'), findsOneWidget);
    await tap(t, find.byType(BackButton));

    await tap(t, find.text('Care'));
    await tap(t, find.text('Hygiene').last);
    await t.pump(const Duration(seconds: 6));
    await tap(t, find.text('Record cleaning'));
    await t.enterText(find.byType(TextField).last, 'Tray cleaned');
    await tap(t, find.text('Save'));
    expect(find.text('Tray cleaned'), findsOneWidget);

    await tap(t, find.byTooltip('AI Advisor'));
    await t.drag(find.text(AdvisorTopic.feed.question), const Offset(0, -300));
    await settle(t);
    await tap(t, find.text('How do I spot a sick hen?'));
    expect(find.textContaining('lethargy'), findsOneWidget);
    expect(find.text('Tray cleaned'), findsOneWidget, reason: 'page behind');
    await tap(t, find.byTooltip('Close'));
    expect(find.textContaining('lethargy'), findsNothing);
    await tap(t, find.byTooltip('AI Advisor'));
    expect(find.text('Common questions'), findsOneWidget);
    await tap(t, find.byTooltip('Previous chat'));
    expect(find.textContaining('lethargy'), findsOneWidget);
    await finish(t);
  });
}

/// Lowest contrast between [text] and what is painted behind [e].
double worstContrast(Element e, Color text) {
  final layers = <List<Color>>[];
  e.visitAncestorElements((a) {
    final w = a.widget;
    final d = w is DecoratedBox ? w.decoration : null;
    final colors = switch (w) {
      ColoredBox() => [w.color],
      Material() when w.type != MaterialType.transparency => [?w.color],
      _ => switch (d) {
        BoxDecoration(:final LinearGradient gradient?) => gradientBehind(
          gradient,
          a.renderObject! as RenderBox,
          e.renderObject! as RenderBox,
        ),
        BoxDecoration(:final color?) => [color],
        ShapeDecoration(:final color?) => [color],
        _ => <Color>[],
      },
    };
    if (colors.isNotEmpty) layers.add(colors);
    return colors.isEmpty || colors.any((c) => c.a < 1);
  });
  var behind = <Color>[Colors.white];
  for (final layer in layers.reversed) {
    behind = [
      for (final b in behind)
        for (final c in layer) Color.alphaBlend(c, b),
    ];
  }
  return behind
      .map((b) {
        final x = Color.alphaBlend(text, b).computeLuminance() + .05;
        final y = b.computeLuminance() + .05;
        return x > y ? x / y : y / x;
      })
      .reduce((a, b) => a < b ? a : b);
}

/// Colours of an evenly spaced [g], painted on [box], at the corners of [text].
List<Color> gradientBehind(LinearGradient g, RenderBox box, RenderBox text) {
  final from = (g.begin as Alignment).alongSize(box.size);
  final line = (g.end as Alignment).alongSize(box.size) - from;
  final area = text.localToGlobal(Offset.zero, ancestor: box) & text.size;
  return [
    for (final p in [
      area.topLeft,
      area.topRight,
      area.bottomLeft,
      area.bottomRight,
    ])
      () {
        final d = p - from;
        final t =
            ((d.dx * line.dx + d.dy * line.dy) / line.distanceSquared).clamp(
              0.0,
              1.0,
            ) *
            (g.colors.length - 1);
        final i = t.floor().clamp(0, g.colors.length - 2);
        return Color.lerp(g.colors[i], g.colors[i + 1], t - i)!;
      }(),
  ];
}
