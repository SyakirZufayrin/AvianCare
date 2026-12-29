import 'package:aviancare/l10n/language.dart';
import 'package:aviancare/l10n/malay.dart';
import 'package:aviancare/main.dart';
import 'package:aviancare/services/advisor_service.dart';
import 'package:aviancare/services/auth_service.dart';
import 'package:aviancare/services/coop_source.dart';
import 'package:aviancare/services/settings_store.dart';
import 'package:aviancare/state/auth_controller.dart';
import 'package:aviancare/widgets/advisor_popup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SimulatedCoopSource sim;
  late SettingsStore settings;

  setUp(() {
    language.value = AppLanguage.english;
    untranslated.clear();
  });
  tearDown(() => language.value = AppLanguage.english);

  test('values are kept, in every translation', () {
    final slots = RegExp(r'\{[ns]\}');
    for (final e in malay.entries) {
      expect(
        slots.allMatches(e.value).map((m) => m[0]),
        slots.allMatches(e.key).map((m) => m[0]),
        reason: e.key,
      );
    }
    language.value = AppLanguage.malay;
    expect(
      tr('The coop is at 33.6°C (limit 30°C).'),
      'Suhu reban 33.6°C (had 30°C).',
    );
    expect(tr('Water at 18%'), 'Air pada 18%');
  });

  test('basic tips answer every common question in its language', () {
    for (final l in AppLanguage.values) {
      language.value = l;
      for (final t in AdvisorTopic.values) {
        final tip = offlineTip(tr(t.question));
        expect(tip, isNot(contains('API')), reason: tr(t.question));
        expect(
          tip.contains(RegExp(r'\b(ayam|reban)\b')),
          l == AppLanguage.malay,
          reason: tip,
        );
      }
    }
    // The question decides, whatever the app language is.
    expect(offlineTip('How do I clean?'), contains('Remove'));
    expect(offlineTip('ammonia'), contains('Buang'));
  });

  for (final width in const [320.0, 800.0]) {
    testWidgets('every screen is in Malay at ${width}px', (t) async {
      t.view.physicalSize = Size(width, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      settings = SettingsStore(prefs);
      await t.pumpWidget(
        AvianCareApp(
          auth: AuthController(LocalAuthService(prefs, iterations: 10)),
          settings: settings,
          createSource: (_) => sim = SimulatedCoopSource(),
        ),
      );
      Future<void> settle([int n = 12]) async {
        for (var i = 0; i < n; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      }

      void check(String where) {
        expect(untranslated, isEmpty, reason: where);
        for (final e in find.byType(Text).evaluate()) {
          final text = (e.widget as Text).data;
          if (text != null) {
            expect(tr(text), text, reason: '$where still shows English');
          }
        }
        untranslated.clear();
      }

      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pump();
        await t.tap(f.first);
        await settle();
      }

      Future<void> closeSheet() async {
        await t.tapAt(const Offset(5, 5));
        await settle();
      }

      await tap(find.text('BM'));
      expect(find.text('Selamat kembali'), findsOneWidget);
      expect(settings.appLanguage, AppLanguage.malay);
      await tap(find.text('Log Masuk'));
      check('sign-in');

      await tap(find.text('Lupa Kata Laluan?'));
      check('reset');
      await tap(find.byType(BackButton));
      await tap(find.text('Daftar Akaun'));
      await tap(find.widgetWithText(ElevatedButton, 'Daftar Akaun'));
      check('register');
      for (final (label, text) in const [
        ('Nama Penuh', 'Aina Binti Ali'),
        ('Alamat E-mel', 'aina@mail.com'),
        ('Nombor Telefon', '0123456789'),
        ('Kata Laluan', 'password1'),
        ('Sahkan Kata Laluan', 'password1'),
      ]) {
        await t.enterText(find.widgetWithText(TextFormField, label), text);
      }
      await tap(find.widgetWithText(ElevatedButton, 'Daftar Akaun'));
      expect(find.text('Helo, Aina'), findsOneWidget);

      for (final s in DemoScenario.values) {
        sim.setScenario(s);
        await settle(250);
        for (final tab in const ['Utama', 'Pantau', 'Jagaan', 'Profil']) {
          await tap(find.text(tab).last);
          check('$tab, ${s.name}');
          if (tab == 'Profil') continue;
          await t.drag(
            find.byType(Scrollable).hitTestable().first,
            const Offset(0, -700),
          );
          await settle();
          check('$tab lower half, ${s.name}');
        }
      }
      sim.setScenario(DemoScenario.normal);
      await settle(50);

      await tap(find.text('Jagaan').last);
      await tap(find.text('Kebersihan').last);
      await tap(find.text('Rekod cucian'));
      check('cleaning form');
      await tap(find.text('Simpan'));
      check('cleaning recorded');
      await settle(60);

      await tap(find.byTooltip('Makluman'));
      check('alerts');
      await tap(find.text('Ammonia tinggi'));
      check('alert details');
      await closeSheet();
      await tap(find.byTooltip('Padam semua'));
      check('delete dialog');
      await tap(find.text('Batal'));
      await tap(find.byType(BackButton));

      await tap(find.text('Utama').last);
      await t.drag(
        find.byType(Scrollable).hitTestable().first,
        const Offset(0, 1500),
      );
      await settle();
      await tap(find.byTooltip('Keadaan demo'));
      check('scenarios');
      await closeSheet();
      await tap(find.byTooltip('Sumber data'));
      await tap(find.text('ESP32 (Firebase)'));
      check('source');
      await closeSheet();

      await tap(find.byTooltip('Penasihat AI'));
      check('advisor');
      await tap(find.text('Berapa banyak air yang ayam minum?'));
      expect(find.textContaining('Seekor ayam penelur minum'), findsOneWidget);
      check('advisor chat');
      await tap(find.byTooltip('Tutup'));

      await tap(find.text('Profil').last);
      for (final page in const ['Kemas kini profil', 'Tukar kata laluan']) {
        await tap(find.text(page));
        check(page);
        await tap(find.byType(BackButton));
      }
      await tap(find.text('Kunci API Gemini'));
      check('Gemini key');
      await closeSheet();

      // Back to English from Profile: everything changes, alerts included.
      await tap(find.text('Bahasa'));
      check('language');
      await tap(find.text('English'));
      expect(find.text('Edit profile'), findsOneWidget);
      expect(settings.appLanguage, AppLanguage.english);
      await tap(find.byTooltip('Alerts'));
      expect(find.text('High ammonia'), findsWidgets);

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 20));
    });
  }
}
