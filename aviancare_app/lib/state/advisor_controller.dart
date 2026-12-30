import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/advisor_service.dart';
import '../services/settings_store.dart';

class AdvisorController extends ChangeNotifier {
  AdvisorController({
    required this.userId,
    required this.settings,
    GeminiService? gemini,
  }) : _gemini = gemini ?? GeminiService() {
    try {
      final raw = settings.prefs.getString(_key);
      if (raw != null) {
        _messages = [
          for (final m in jsonDecode(raw) as List)
            ChatMessage.fromJson(m as Map<String, dynamic>),
        ];
      }
    } catch (_) {
      // Start with an empty chat if the saved one is unreadable.
    }
  }

  final String userId;
  final SettingsStore settings;
  final GeminiService _gemini;
  String get _key => 'chat.$userId';

  List<ChatMessage> _messages = [];
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool _busy = false;
  bool get busy => _busy;
  bool _disposed = false;
  int _chat = 0;
  bool get hasKey => settings.geminiKey.isNotEmpty;

  Future<void> setKey(String key) async {
    await settings.setGeminiKey(key);
    notifyListeners();
  }

  /// The recent exchange, starting with a question, without failed answers.
  List<ChatMessage> get _context {
    final usable = <ChatMessage>[];
    for (final m in _messages) {
      if (m.isError || m.isOffline) {
        // Drop the unanswered question too, so that turns keep alternating.
        if (usable.isNotEmpty && usable.last.isUser) usable.removeLast();
      } else {
        usable.add(m);
      }
    }
    return usable.length <= 11 ? usable : usable.sublist(usable.length - 11);
  }

  Future<void> ask(String question, String coopContext) async {
    final q = question.trim();
    if (q.isEmpty || _busy) return;
    final chat = _chat;
    _busy = true;
    _add(ChatMessage(text: q, isUser: true, time: DateTime.now()));

    String text;
    var isError = false;
    String? reason;
    var offline = !hasKey;
    if (offline) {
      text = offlineTip(q);
    } else {
      try {
        text = await _gemini.ask(
          apiKey: settings.geminiKey,
          conversation: _context,
          coopContext: coopContext,
        );
      } on AdvisorException catch (e) {
        // A tip is more use than an error, if there is one for the question.
        final tip = basicTip(q);
        offline = tip != null;
        isError = tip == null;
        text = tip ?? e.message;
        if (offline) reason = e.message;
      }
    }
    if (_disposed || chat != _chat) return;
    _busy = false;
    _add(
      ChatMessage(
        text: text,
        isUser: false,
        isError: isError,
        isOffline: offline,
        reason: reason,
        time: DateTime.now(),
      ),
    );
  }

  void _add(ChatMessage m) {
    _messages.add(m);
    if (_messages.length > 100) _messages.removeAt(0);
    settings.prefs.setString(_key, jsonEncode(_messages));
    notifyListeners();
  }

  void clear() {
    _chat++;
    _busy = false;
    _messages = [];
    settings.prefs.remove(_key);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
