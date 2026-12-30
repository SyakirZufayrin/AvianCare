import 'package:aviancare/models/models.dart';
import 'package:aviancare/services/advisor_service.dart';
import 'package:aviancare/services/settings_store.dart';
import 'package:aviancare/state/advisor_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<AdvisorController> advisor(MockClientHandler reply) async {
    SharedPreferences.setMockInitialValues({'gemini.key': 'test'});
    return AdvisorController(
      userId: 'u',
      settings: SettingsStore(await SharedPreferences.getInstance()),
      gemini: GeminiService(client: MockClient(reply)),
    );
  }

  final failures = <String, (MockClientHandler, String)>{
    'limit reached': ((_) async => http.Response('', 429), 'usage limit'),
    'no internet': (
      (_) async => throw http.ClientException('offline'),
      'internet connection',
    ),
    'wrong key': ((_) async => http.Response('', 400), 'API key'),
  };
  for (final MapEntry(key: name, value: (reply, reason)) in failures.entries) {
    test('$name: gives a basic tip and says why', () async {
      final a = await advisor(reply);
      await a.ask('How much water do hens drink?', '');
      final m = a.messages.last;
      expect(m.isOffline, isTrue);
      expect(m.isError, isFalse);
      expect(m.text, contains('200–300 ml'));
      expect(m.reason, contains(reason));
      expect(ChatMessage.fromJson(m.toJson()).reason, m.reason);

      // Nothing suitable to say: only the error.
      await a.ask('How is my coop right now?', '');
      expect(a.messages.last.isError, isTrue);
      expect(a.messages.last.text, contains(reason));
    });
  }

  test('Gemini answers when it can, also after a failure', () async {
    var working = false;
    late String sent;
    final a = await advisor((r) async {
      sent = r.body;
      return working
          ? http.Response(
              '{"candidates":[{"content":{"parts":[{"text":"From Gemini"}]}}]}',
              200,
            )
          : http.Response('', 429);
    });
    await a.ask('How much water do hens drink?', '');
    working = true;
    await a.ask('And feed?', '');
    expect(a.messages.last.text, 'From Gemini');
    expect(a.messages.last.isOffline, isFalse);
    expect(sent, isNot(contains('drink')), reason: 'the tip is not repeated');
  });
}
