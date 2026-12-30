import 'dart:convert';

import 'package:aviancare/logic/coop_rules.dart';
import 'package:aviancare/models/models.dart';
import 'package:aviancare/services/advisor_service.dart';
import 'package:aviancare/services/coop_source.dart';
import 'package:aviancare/services/settings_store.dart';
import 'package:aviancare/state/advisor_controller.dart';
import 'package:aviancare/state/coop_controller.dart';
import 'package:aviancare/widgets/advisor_popup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

const fine = CoopReading(
  temperature: 28,
  humidity: 60,
  ammonia: 8,
  feed: 80,
  water: 80,
);

void main() {
  group('alerts', () {
    late AlertEngine engine;
    setUp(() => engine = AlertEngine());
    List<AlertType> run(CoopReading? r, [DeviceStatus s = DeviceStatus.live]) =>
        [for (final a in engine.evaluate(r, s, DateTime(2026))) a.type];
    CoopReading temp(double t) => CoopReading(
      temperature: t,
      humidity: 60,
      ammonia: 8,
      feed: 80,
      water: 80,
    );

    test('alerts once, again when critical, and again after clearing', () {
      expect(run(temp(30)), isEmpty);
      expect(run(temp(30.5)), [AlertType.highTemperature]);
      expect(run(temp(29.8)), isEmpty); // hovering at the limit
      expect(run(temp(30.5)), isEmpty);
      expect(run(temp(33.5)), [AlertType.highTemperature]);
      expect(run(temp(32)), isEmpty);
      expect(run(temp(33.5)), isEmpty);
      expect(run(temp(28)), isEmpty);
      expect(run(temp(31)), [AlertType.highTemperature]);
    });

    test('ammonia, feed and water', () {
      expect(
        run(
          const CoopReading(
            temperature: 28,
            humidity: 60,
            ammonia: 27,
            feed: 14,
            water: 20,
          ),
        ),
        [AlertType.highAmmonia, AlertType.lowFeed, AlertType.lowWater],
      );
    });

    test('a sensor is faulty after three misses; no MQ-137 is not a fault', () {
      const r = CoopReading(temperature: 28, humidity: 60, feed: 80);
      expect(run(r), isEmpty);
      expect(run(r), isEmpty);
      expect(run(r), [AlertType.sensorFault]);
      expect(run(r), isEmpty);
    });

    test('offline alerts once until the device returns', () {
      expect(run(null, DeviceStatus.offline), [AlertType.deviceOffline]);
      expect(run(null, DeviceStatus.checking), isEmpty);
      expect(run(null, DeviceStatus.offline), isEmpty);
      run(fine);
      expect(run(null, DeviceStatus.offline), [AlertType.deviceOffline]);
    });
  });

  group('controller', () {
    late SettingsStore settings;
    late FakeSource source;
    late DateTime clock;
    CoopController open() => CoopController(
      userId: 'u',
      settings: settings,
      createSource: (_) => source = FakeSource(),
      now: () => clock,
    );
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = SettingsStore(await SharedPreferences.getInstance());
      clock = DateTime(2026);
    });

    test('records the ammonia level when it started the fan', () {
      final c = open();
      source.live(const CoopReading(temperature: 28, ammonia: 27, fanOn: true));
      expect(c.events.single.byAmmonia, isTrue);
      expect(c.events.single.value, 27);
      final saved = ActuatorEvent.fromJson(c.events.single.toJson());
      expect(saved.byAmmonia, isTrue);
      source.live(const CoopReading(temperature: 28, ammonia: 9));
      expect(c.events.first.on, isFalse);
      expect(c.events.first.byAmmonia, isFalse);
      c.dispose();
    });

    test('hides readings when offline and records fan switches', () {
      final c = open();
      expect(c.reading, isNull);
      source.live(fine);
      expect(c.reading, isNotNull);
      source.live(const CoopReading(temperature: 31, fanOn: true));
      source.live(const CoopReading(temperature: 31.5, fanOn: true));
      source.live(fine);
      expect([for (final e in c.events) e.on], [false, true]);
      source.onUpdate!(const DeviceUpdate(DeviceStatus.offline));
      expect(c.reading, isNull);
      expect(c.hygiene, HygieneStatus.unknown);
      expect(c.lastSeen, clock);
      c.dispose();
    });

    test('the last reading is kept, also after a restart', () {
      var c = open();
      source.live(fine);
      final first = clock;
      clock = clock.add(const Duration(minutes: 5));
      source.live(const CoopReading(temperature: 29));
      expect(c.updatedAt('feed'), first);
      expect(c.updatedAt('temperature'), clock);
      expect(c.isStale, isFalse);
      source.onUpdate!(const DeviceUpdate(DeviceStatus.unreachable));
      expect(c.isStale, isTrue);
      c.dispose();
      c = open();
      expect(c.reading, isNull, reason: 'an old reading is never live');
      expect(c.shown!.temperature, 29);
      expect(c.updatedAt('feed'), first);
      c.dispose();
    });

    test('clearing activity does not invent a switch after a restart', () {
      var c = open();
      source.live(const CoopReading(temperature: 34, fanOn: true));
      expect(c.events, hasLength(1));
      c.clearEvents();
      c.dispose();
      c = open();
      source.live(const CoopReading(temperature: 34, fanOn: true));
      expect(c.events, isEmpty, reason: 'the fan was already on');
      source.live(fine);
      expect(c.events.single.on, isFalse);
      c.dispose();
    });

    test('everything survives a restart; demo and real stay apart', () async {
      var c = open();
      source.live(const CoopReading(temperature: 34, fanOn: true));
      c.recordCleaning(' tray ');
      c.dispose();
      c = open();
      expect(c.alerts.single.type, AlertType.highTemperature);
      expect(c.events.single.isFan, isTrue);
      expect(c.samples.single.temperature, 34);
      expect(c.cleanings.single.note, 'tray');
      source.live(const CoopReading(temperature: 34, fanOn: true));
      expect(c.alerts, hasLength(1), reason: 'same problem, still ongoing');
      expect(c.events, hasLength(1), reason: 'the fan never stopped');
      c.markAllRead();
      expect(c.unread, 0);

      await c.switchSource(SourceMode.firebase, url: 'https://x.y');
      expect(c.mode, SourceMode.firebase);
      expect(c.alerts, isEmpty);
      await c.switchSource(SourceMode.demo);
      expect(c.alerts, hasLength(1));
      expect(settings.databaseUrl, 'https://x.y');
      c.dispose();
    });

    test('cleaning reminder comes daily until a cleaning is recorded', () {
      final c = open();
      int reminders() =>
          c.alerts.where((a) => a.type == AlertType.cleaningReminder).length;
      source.live(fine);
      expect(reminders(), 0);
      clock = clock.add(const Duration(days: 3));
      source.live(fine);
      source.live(fine);
      expect(reminders(), 1);
      clock = clock.add(const Duration(days: 1));
      source.live(fine);
      expect(reminders(), 2);
      c.recordCleaning('');
      expect(c.cleaningDue, isFalse);
      clock = clock.add(const Duration(days: 2));
      source.live(fine);
      expect(reminders(), 2);
      c.dispose();
    });

    test('alerts once when the connection stays lost for 5 minutes', () {
      final c = open();
      void lost() =>
          source.onUpdate!(const DeviceUpdate(DeviceStatus.unreachable));
      lost();
      clock = clock.add(const Duration(minutes: 4));
      lost();
      expect(c.alerts, isEmpty);
      expect(c.level, StatusLevel.warning);
      clock = clock.add(const Duration(minutes: 1));
      lost();
      clock = clock.add(const Duration(minutes: 9));
      lost();
      expect(c.alerts.single.title, 'No connection to the coop');
      c.dispose();
    });

    test('page level follows the most serious current problem', () {
      final c = open();
      CoopReading at(double t, {double feed = 80}) => CoopReading(
        temperature: t,
        humidity: 60,
        ammonia: 8,
        feed: feed,
        water: 80,
      );
      expect(c.level, StatusLevel.normal);
      source.live(at(28));
      expect(c.level, StatusLevel.normal);
      source.live(at(28, feed: 20));
      expect(c.level, StatusLevel.warning);
      source.live(at(33.5, feed: 20));
      expect(c.level, StatusLevel.critical);
      expect(
        [for (final i in c.issues) i.text],
        ['Temperature 33.5°C', 'Feed 20%'],
      );
      source.live(at(29.8));
      expect(c.level, StatusLevel.warning, reason: 'still at the limit');
      source.live(at(28));
      expect(c.level, StatusLevel.normal);
      source.onUpdate!(const DeviceUpdate(DeviceStatus.offline));
      expect(c.level, StatusLevel.critical);
      source.live(at(28));
      clock = clock.add(const Duration(days: 3));
      expect(c.issues.single.text, 'Cleaning is due');
      c.dispose();
    });

    test('pop-ups can be turned off without losing alerts', () async {
      final c = open();
      final popups = <CoopAlert>[];
      c.newAlerts.listen(popups.add);
      await c.setPopups(false);
      source.live(const CoopReading(temperature: 34));
      await pumpEventQueue();
      expect(popups, isEmpty);
      expect(c.alerts, hasLength(1));
      c.dispose();
    });

    test('unreadable saved data does not stop the app', () async {
      await settings.prefs.setString('coop.u.demo', '{broken');
      final c = open();
      expect(c.alerts, isEmpty);
      c.dispose();
    });
  });

  group('advisor', () {
    late SettingsStore settings;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      settings = SettingsStore(await SharedPreferences.getInstance());
    });

    test('without a key it gives labelled basic tips', () async {
      final a = AdvisorController(userId: 'u', settings: settings);
      await a.ask('Berapa banyak makan ayam?', '');
      expect(a.messages.last.isOffline, isTrue);
      expect(a.messages.last.text, contains('110–120 g seekor'));
      expect(offlineTip('How much feed?'), contains('per hen'));
      for (final AdvisorTopic(question: q) in AdvisorTopic.values) {
        expect(offlineTip(q), isNot(contains('Gemini')), reason: q);
      }
      expect(
        AdvisorController(userId: 'u', settings: settings).messages,
        hasLength(2),
      );
    });

    test('sends coop data and earlier turns, but not failed ones', () async {
      await settings.setGeminiKey('k');
      Map? sent;
      var status = 200;
      final a = AdvisorController(
        userId: 'u',
        settings: settings,
        gemini: GeminiService(
          client: MockClient((r) async {
            expect(r.url.toString(), isNot(contains('key=')));
            expect(r.headers['x-goog-api-key'], 'k');
            sent = jsonDecode(r.body) as Map;
            return http.Response(
              '{"candidates":[{"content":{"parts":[{"text":"Ok"}]}}]}',
              status,
            );
          }),
        ),
      );
      await a.ask('one', 'Temperature: 29');
      expect('${sent!['systemInstruction']}', contains('Temperature: 29'));
      status = 429;
      await a.ask('two', '');
      expect(a.messages.last.isError, isTrue);
      status = 200;
      await a.ask('three', '');
      expect(
        [for (final c in sent!['contents']) c['parts'][0]['text']],
        ['one', 'Ok', 'three'],
      );
    });
  });
}
