import '../l10n/language.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/models.dart';

class AdvisorException implements Exception {
  final String message;
  const AdvisorException(this.message);
}

class GeminiService {
  GeminiService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  static const _instructions =
      'You are AvianCare AI Laying Hen Advisor, helping an urban household '
      'poultry keeper in Malaysia manage laying hens safely and sustainably. '
      'Reply in the language the user writes in (Malay or English), in plain '
      'text without markdown, concisely and practically (under 140 words '
      'unless asked for detail). Use the coop data below when relevant. If a '
      'value is unavailable, say so; never invent a reading. For signs of '
      'serious illness, tell the user to consult a licensed veterinarian.';

  Future<String> ask({
    required String apiKey,
    required List<ChatMessage> conversation,
    required String coopContext,
  }) async {
    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.https(
              'generativelanguage.googleapis.com',
              '/v1beta/models/${AppConfig.geminiModel}:generateContent',
            ),
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode({
              'systemInstruction': {
                'parts': [
                  {'text': '$_instructions\n\nCoop data:\n$coopContext'},
                ],
              },
              'contents': [
                for (final m in conversation)
                  {
                    'role': m.isUser ? 'user' : 'model',
                    'parts': [
                      {'text': m.text},
                    ],
                  },
              ],
              'generationConfig': {'temperature': 0.5, 'maxOutputTokens': 1024},
            }),
          )
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw const AdvisorException(
        'Cannot reach the AI service. Check your internet connection.',
      );
    }
    switch (res.statusCode) {
      case 200:
        break;
      case 400 || 401 || 403:
        throw const AdvisorException(
          'Gemini rejected the request. Check the API key in Profile.',
        );
      case 404:
        throw const AdvisorException('The Gemini model is not available.');
      case 429:
        throw const AdvisorException(
          'The Gemini usage limit was reached. Try again later.',
        );
      default:
        throw const AdvisorException(
          'The AI service is temporarily unavailable. Try again shortly.',
        );
    }
    try {
      final json = jsonDecode(utf8.decode(res.bodyBytes));
      final parts = json['candidates'][0]['content']['parts'] as List;
      final text = parts.map((p) => p['text'] ?? '').join().trim();
      if (text.isNotEmpty) return text;
    } catch (_) {}
    throw const AdvisorException('The AI gave no answer. Try rephrasing.');
  }
}

/// A built-in tip, used when no Gemini key has been set.
String offlineTip(String question) =>
    basicTip(question) ??
    (_inMalay(question)
        ? 'Saya boleh beri tip asas tentang makanan, air, telur, haba, kebersihan dan penyakit. Tambah kunci API Gemini di Profil untuk jawapan penuh berdasarkan reban anda.'
        : 'I can offer basic tips on feed, water, eggs, heat, hygiene and illness. Add a Gemini API key in Profile for full answers based on your coop.');

/// Whether to answer in Malay: the language of the question or, if that is
/// unclear, of the app.
bool _inMalay(String question) {
  final q = question.toLowerCase();
  bool written(String words) => RegExp('\\b($words)\\b').hasMatch(q);
  final inMalay = written(
    'apa|macam|mana|berapa|kenapa|mengapa|bagaimana|bila|boleh|nak|saya|ayam|reban|telur|makan|makanan|minum|sakit|panas|suhu|bau|bersih|cuci|dedak|penyakit',
  );
  final inEnglish = written(
    'what|how|why|when|the|is|are|my|do|does|should|can|hens?|eggs?|water|feed|sick|hot|clean',
  );
  return inMalay || (language.value == AppLanguage.malay && !inEnglish);
}

/// The built-in tip about [question], or null when it is about something else.
String? basicTip(String question) {
  final q = question.toLowerCase();
  bool has(List<String> words) => words.any(q.contains);
  final malay = _inMalay(question);
  String tip(String english, String bahasa) => malay ? bahasa : english;
  if (has(['sick', 'disease', 'health', 'sakit', 'penyakit', 'lemah'])) {
    return tip(
      'Watch for lethargy, ruffled feathers, sneezing or a sudden drop in eggs. Isolate a sick hen, clean feeders and drinkers, and consult a licensed veterinarian.',
      'Perhatikan ayam yang lesu, bulu kembang, bersin atau telur berkurang tiba-tiba. Asingkan ayam sakit, bersihkan bekas makanan dan air, dan rujuk doktor haiwan berlesen.',
    );
  }
  if (has(['egg', 'telur', 'laying'])) {
    return tip(
      'For steady egg production, provide layer feed, a calcium source such as crushed oyster shell, 14–16 hours of light and constant clean water. Heat stress reduces laying.',
      'Untuk telur yang konsisten, beri makanan ayam penelur, sumber kalsium seperti kulit tiram hancur, cahaya 14–16 jam dan air bersih sentiasa. Tekanan haba mengurangkan telur.',
    );
  }
  if (has(['ammonia', 'clean', 'hygiene', 'smell', 'bau', 'bersih', 'cuci'])) {
    return tip(
      'Remove droppings every 2–3 days, keep the bedding dry and ventilate well. Strong ammonia irritates the hens’ eyes and airways; aim for below 15 ppm.',
      'Buang najis setiap 2–3 hari, pastikan alas reban kering dan pengudaraan baik. Ammonia yang kuat merengsakan mata dan saluran pernafasan ayam; kekalkan di bawah 15 ppm.',
    );
  }
  if (has(['heat', 'hot', 'temp', 'cool', 'panas', 'suhu'])) {
    return tip(
      'Above 30°C hens begin to suffer heat stress. Provide shade, airflow and cool water, and avoid feeding in the hottest hours. The coop fan starts above 30°C or when ammonia reaches 15 ppm.',
      'Melebihi 30°C, ayam mula mengalami tekanan haba. Sediakan teduhan, aliran udara dan air sejuk, dan elakkan memberi makan pada waktu paling panas. Kipas reban hidup apabila suhu melebihi 30°C atau ammonia mencecah 15 ppm.',
    );
  }
  if (has(['water', 'drink', 'air', 'minum'])) {
    return tip(
      'A laying hen drinks roughly 200–300 ml a day, and more in hot weather. Keep water clean and shaded. The pump refills the tank at 25% and stops at 80%.',
      'Seekor ayam penelur minum kira-kira 200–300 ml sehari, dan lebih banyak ketika panas. Pastikan air bersih dan teduh. Pam mengisi tangki pada 25% dan berhenti pada 80%.',
    );
  }
  if (has(['feed', 'food', 'eat', 'makan', 'diet', 'dedak'])) {
    return tip(
      'Give a balanced layer feed (about 16–18% protein), around 110–120 g per hen a day, plus a separate calcium source for strong shells.',
      'Beri makanan ayam penelur yang seimbang (protein 16–18%), kira-kira 110–120 g seekor sehari, serta sumber kalsium berasingan untuk kulit telur yang kuat.',
    );
  }
  return null;
}
