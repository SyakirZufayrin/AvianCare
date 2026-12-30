// Requirements of the SRS that no other test checks directly. Each name starts
// with the requirement it covers.
import 'package:aviancare/logic/coop_rules.dart';
import 'package:aviancare/main.dart';
import 'package:aviancare/models/models.dart';
import 'package:aviancare/services/auth_service.dart';
import 'package:aviancare/services/coop_source.dart';
import 'package:aviancare/services/settings_store.dart';
import 'package:aviancare/state/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeSource extends CoopSource {
  @override
  void start() {}
  @override
  Future<void> refresh() async {}
  @override
  void dispose() {}
  void live(CoopReading r) =>
      onUpdate!(DeviceUpdate(DeviceStatus.live, reading: r));
}

const first = CoopReading(
  temperature: 27.4,
  humidity: 61.5,
  ammonia: 9.2,
  feed: 73,
  water: 58,
);

void main() {
  late FakeSource source;
  late SharedPreferences prefs;

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> start(WidgetTester t) async {
    t.view.physicalSize = const Size(400, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(
      AvianCareApp(
        auth: AuthController(LocalAuthService(prefs, iterations: 10)),
        settings: SettingsStore(prefs),
        createSource: (_) => source = FakeSource(),
      ),
    );
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pump();
    await t.tap(f.first);
    await settle(t);
  }

  Future<void> fill(WidgetTester t, String label, String text) =>
      t.enterText(find.widgetWithText(TextFormField, label), text);

  Future<void> register(
    WidgetTester t, {
    String name = 'Aina Binti Ali',
    String email = 'aina@mail.com',
    String password = 'password1',
  }) async {
    if (find.text('Confirm Password').evaluate().isEmpty) {
      await tap(t, find.text('Create Account'));
    }
    await fill(t, 'Full Name', name);
    await fill(t, 'Email Address', email);
    await fill(t, 'Phone Number', '0123456789');
    await fill(t, 'Password', password);
    await fill(t, 'Confirm Password', password);
    await tap(t, find.widgetWithText(ElevatedButton, 'Create Account'));
  }

  Future<void> finish(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 20));
  }

  testWidgets('FR-02, FR-03: a bad email or short password is refused', (
    t,
  ) async {
    await start(t);
    await register(t, email: 'test@@mail.com');
    expect(find.text('Enter a valid email address'), findsOneWidget);
    await register(t, password: '1234567');
    expect(find.text('Use at least 8 characters'), findsWidgets);
    expect(prefs.getKeys().where((k) => k.startsWith('auth.')), isEmpty);
    await register(t, password: '12345678');
    expect(find.text('Hello, Aina'), findsOneWidget);
    await finish(t);
  });

  testWidgets('FR-08, FR-10, FR-12: profile is shown, checked and confirmed', (
    t,
  ) async {
    await start(t);
    await register(t);
    await tap(t, find.text('Profile').last);
    expect(find.text('Aina Binti Ali'), findsOneWidget);
    expect(find.text('aina@mail.com'), findsOneWidget);
    await tap(t, find.text('Edit profile'));
    await fill(t, 'Full Name', '  ');
    await tap(t, find.text('Save'));
    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('Profile updated.'), findsNothing);
    await fill(t, 'Full Name', 'Aina Ali');
    await tap(t, find.text('Save'));
    expect(find.text('Profile updated.'), findsOneWidget);
    expect(find.text('Aina Ali'), findsOneWidget);
    await finish(t);
  });

  testWidgets('FR-13 to FR-18: every reading is shown and refreshes itself', (
    t,
  ) async {
    await start(t);
    await register(t);
    await tap(t, find.text('Monitor').last);
    source.live(first);
    await settle(t);
    for (final v in ['27.4', '61.5', '9.2 ppm', '73%', '58%']) {
      expect(find.text(v), findsOneWidget, reason: v);
    }
    source.live(
      const CoopReading(
        temperature: 29.1,
        humidity: 66,
        ammonia: 12.6,
        feed: 41,
        water: 90,
      ),
    );
    await settle(t);
    for (final v in ['29.1', '66.0', '12.6 ppm', '41%', '90%']) {
      expect(find.text(v), findsOneWidget, reason: v);
    }
    expect(find.text('27.4'), findsNothing);
    await finish(t);
  });

  testWidgets('FR-19: the update time of every reading is shown', (t) async {
    await start(t);
    await register(t);
    await tap(t, find.text('Monitor').last);
    expect(find.textContaining('Updated '), findsNothing);
    source.live(first);
    await settle(t);
    final time = RegExp(r'^Updated \d\d:\d\d:\d\d$');
    expect(find.textContaining(time), findsNWidgets(5));
    expect(find.textContaining('Last updated: '), findsOneWidget);
    await finish(t);
  });

  testWidgets('UC003: the last reading stays when the connection is lost', (
    t,
  ) async {
    await start(t);
    await register(t);
    source.live(first);
    source.onUpdate!(const DeviceUpdate(DeviceStatus.unreachable));
    await settle(t);
    final notice = find.textContaining('Not live. Showing the last reading');
    expect(find.text('27.4°C'), findsOneWidget);
    expect(notice, findsOneWidget);
    await tap(t, find.text('Monitor').last);
    for (final v in ['27.4', '61.5', '9.2 ppm', '73%', '58%']) {
      expect(find.text(v), findsOneWidget, reason: v);
    }
    expect(find.text('Last reading'), findsNWidgets(5));
    expect(notice, findsOneWidget);
    await tap(t, find.text('Care').last);
    expect(find.text('27.4 °C'), findsOneWidget);
    expect(notice, findsOneWidget);
    source.live(first);
    await settle(t);
    expect(notice, findsNothing);
    await finish(t);
  });

  testWidgets('FR-27, FR-28, FR-33: fan, pump and hygiene status are shown', (
    t,
  ) async {
    await start(t);
    await register(t);
    await tap(t, find.text('Care').last);
    source.live(first);
    await settle(t);
    expect(find.text('OFF'), findsNWidgets(2));
    source.live(const CoopReading(temperature: 31, fanOn: true, ammonia: 16));
    await settle(t);
    expect(find.text('ON'), findsOneWidget);
    expect(find.text('OFF'), findsOneWidget);
    source.live(const CoopReading(fanOn: true, pumpOn: true, ammonia: 16));
    await settle(t);
    expect(find.text('ON'), findsNWidgets(2));
    await tap(t, find.text('Hygiene').last);
    expect(find.textContaining('Hygiene: Clean soon'), findsOneWidget);
    await finish(t);
  });

  test('FR-31: hygiene status follows the ammonia level', () {
    expect(CoopRules.hygiene(14.9), HygieneStatus.good);
    expect(CoopRules.hygiene(15), HygieneStatus.moderate);
    expect(CoopRules.hygiene(24.9), HygieneStatus.moderate);
    expect(CoopRules.hygiene(25), HygieneStatus.poor);
    expect(CoopRules.hygiene(null), HygieneStatus.unknown);
  });

  testWidgets(
    'Security: signed-out users see no coop data, others only theirs',
    (t) async {
      await start(t);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Monitor'), findsNothing);
      await register(t);
      source.live(const CoopReading(temperature: 34));
      await settle(t);
      await tap(t, find.byTooltip('Alerts'));
      expect(find.text('High temperature'), findsOneWidget);
      await tap(t, find.byType(BackButton));
      await tap(t, find.text('Profile').last);
      await tap(t, find.text('Log Out'));
      await tap(t, find.widgetWithText(TextButton, 'Log Out'));
      expect(find.text('Monitor'), findsNothing);

      await register(t, name: 'Budi', email: 'budi@mail.com');
      await tap(t, find.byTooltip('Alerts'));
      expect(find.text('High temperature'), findsNothing);
      await finish(t);
    },
  );

  testWidgets('Usability: every button has a name for screen readers', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    await start(t);
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await register(t);
    source.live(first);
    await settle(t);
    for (final tab in ['Monitor', 'Care', 'Profile', 'Home']) {
      await tap(t, find.text(tab).last);
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    }
    handle.dispose();
    await finish(t);
  });
}
