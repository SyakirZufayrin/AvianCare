import 'dart:convert';
import 'dart:math';

import 'package:aviancare/logic/coop_rules.dart';
import 'package:aviancare/models/models.dart';
import 'package:aviancare/services/coop_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The exact JSON format printed by the ESP32E firmware.
String firmware({int uptime = 1, bool tempOk = true}) => jsonEncode({
  'temperature': tempOk ? 31.2 : 0.0,
  'humidity': tempOk ? 70.0 : 0.0,
  'tempOk': tempOk,
  'feedLevel': 55,
  'feedOk': true,
  'waterLevel': 40,
  'waterOk': true,
  'ammoniaLevel': 0.0,
  'ammoniaOk': false,
  'fanOn': true,
  'pumpOn': false,
  'uptimeSec': uptime,
});

void main() {
  group('Firebase source', () {
    late DateTime clock;
    late http.Response Function() respond;
    late List<DeviceUpdate> updates;
    late List<Uri> requests;
    late FirebaseCoopSource source;

    setUp(() {
      clock = DateTime(2026);
      updates = [];
      requests = [];
      source = FirebaseCoopSource(
        url: 'https://db.example/',
        idToken: () async => 'tok',
        now: () => clock,
        client: MockClient((r) async {
          requests.add(r.url);
          return respond();
        }),
      )..onUpdate = updates.add;
    });

    Future<DeviceUpdate> poll({int seconds = 3}) async {
      clock = clock.add(Duration(seconds: seconds));
      await source.refresh();
      return updates.last;
    }

    test('live only once the uptime moves; missing sensors are null', () async {
      respond = () => http.Response(firmware(uptime: 10), 200);
      expect((await poll()).status, DeviceStatus.checking);
      expect(
        requests.single.toString(),
        'https://db.example/coops/coop1/current.json?auth=tok',
      );
      respond = () => http.Response(firmware(uptime: 13), 200);
      final u = await poll();
      expect(u.status, DeviceStatus.live);
      expect(u.reading!.temperature, 31.2);
      expect(u.reading!.ammonia, isNull);
      expect(u.reading!.fanOn, isTrue);
    });

    test('old data in Firebase never counts as live', () async {
      respond = () => http.Response(firmware(uptime: 500), 200);
      final seen = <DeviceStatus>{};
      for (var i = 0; i < 10; i++) {
        seen.add((await poll()).status);
      }
      expect(seen, {DeviceStatus.checking, DeviceStatus.offline});
    });

    test('goes offline when the device stops, then recovers', () async {
      var up = 1;
      respond = () => http.Response(firmware(uptime: up), 200);
      await poll();
      up = 4;
      expect((await poll()).status, DeviceStatus.live);
      expect((await poll(seconds: 10)).status, DeviceStatus.live);
      expect((await poll(seconds: 10)).status, DeviceStatus.offline);
      up = 2; // restarted
      expect((await poll()).status, DeviceStatus.live);
    });

    test('short network drops are ignored, long ones reported', () async {
      var up = 1;
      respond = () => http.Response(firmware(uptime: up++), 200);
      await poll();
      await poll();
      final count = updates.length;
      respond = () => throw http.ClientException('down');
      await poll();
      expect(updates.length, count);
      expect((await poll(seconds: 20)).status, DeviceStatus.unreachable);
    });

    test('explains denied access and an empty database', () async {
      respond = () => http.Response('{"error":"Permission denied"}', 401);
      expect((await poll()).problem, contains('denied'));
      respond = () => http.Response('null', 200);
      expect((await poll()).problem, contains('not sent any data'));
    });

    test('url validation', () {
      expect(FirebaseCoopSource.validateUrl('https://a.b'), isNull);
      expect(FirebaseCoopSource.validateUrl('http://localhost:9000'), isNull);
      expect(FirebaseCoopSource.validateUrl('http://a.b'), isNotNull);
      expect(FirebaseCoopSource.validateUrl('hello'), isNotNull);
    });
  });

  test('simulator controls the fan and pump like the firmware', () async {
    CoopReading? r;
    final sim = SimulatedCoopSource(random: Random(1))
      ..onUpdate = (u) => r = u.reading;
    sim.setScenario(DemoScenario.hotWeather);
    expect(r!.fanOn, isTrue);
    sim.setScenario(DemoScenario.lowResources);
    expect(r!.fanOn, isFalse);
    expect(r!.pumpOn, isTrue);
    for (var i = 0; i < 20; i++) {
      await sim.refresh();
    }
    expect(r!.water, greaterThan(75));
    expect(r!.pumpOn, isFalse);
    sim.setScenario(DemoScenario.poorHygiene);
    expect(r!.temperature, lessThan(CoopRules.fanOnAbove));
    expect(r!.fanOn, isTrue, reason: 'ammonia is high');
    sim.coopCleaned();
    expect(r!.fanOn, isFalse);
    sim.setScenario(DemoScenario.noAmmoniaSensor);
    expect(r!.ammonia, isNull);
    sim.setScenario(DemoScenario.deviceOffline);
    expect(r, isNull);
  });
}
