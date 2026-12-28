import 'package:aviancare/main.dart';
import 'package:aviancare/services/auth_service.dart';
import 'package:aviancare/services/coop_source.dart';
import 'package:aviancare/services/settings_store.dart';
import 'package:aviancare/state/auth_controller.dart';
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

    await tap(t, find.text('AI Advisor'));
    await tap(t, find.text('How do I spot a sick hen?'));
    expect(find.textContaining('lethargy'), findsOneWidget);
    await finish(t);
  });
}
