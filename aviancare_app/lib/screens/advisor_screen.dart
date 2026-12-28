import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/advisor_controller.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class AdvisorScreen extends StatefulWidget {
  const AdvisorScreen({
    super.key,
    required this.advisor,
    required this.coop,
    required this.user,
  });
  final AdvisorController advisor;
  final CoopController coop;
  final UserProfile user;
  @override
  State<AdvisorScreen> createState() => _AdvisorScreenState();
}

class _AdvisorScreenState extends State<AdvisorScreen> {
  final _input = TextEditingController();

  static const _suggestions = [
    'How is my coop right now?',
    'How much feed do my hens need?',
    'Macam mana nak kurangkan bau reban?',
    'How do I spot a sick hen?',
  ];

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _ask(String text) {
    if (text.trim().isEmpty || widget.advisor.busy) return;
    _input.clear();
    widget.advisor.ask(text, widget.coop.describe(widget.user));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.advisor,
    builder: (context, _) {
      final a = widget.advisor;
      final messages = a.messages.reversed.toList();
      return Scaffold(
        appBar: AppBar(
          title: const Text('AI Laying Hen Advisor'),
          actions: [
            IconButton(
              tooltip: 'Clear chat',
              onPressed: messages.isEmpty ? null : a.clear,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                children: [
                  if (!a.hasKey)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.warningBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Basic tips only. Add a Gemini API key in Profile to get AI answers about your coop.',
                        style: TextStyle(color: AppColors.textPrimary),
                      ),
                    ),
                  Expanded(
                    child: messages.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              const EmptyState(
                                Icons.auto_awesome_rounded,
                                'Ask about feeding, eggs, hygiene, heat or illness, in English or Malay.',
                              ),
                              for (final s in _suggestions)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: OutlinedButton(
                                    onPressed: () => _ask(s),
                                    child: Text(s),
                                  ),
                                ),
                            ],
                          )
                        : ListView(
                            reverse: true,
                            padding: const EdgeInsets.all(16),
                            children: [
                              if (a.busy)
                                const Align(
                                  alignment: Alignment.centerLeft,
                                  child: Padding(
                                    padding: EdgeInsets.all(12),
                                    child: Text('Thinking…'),
                                  ),
                                ),
                              for (final m in messages) _Bubble(m),
                            ],
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _input,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.send,
                            onSubmitted: _ask,
                            decoration: const InputDecoration(
                              hintText: 'Ask a question',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Send',
                          color: AppColors.primary,
                          onPressed: a.busy ? null : () => _ask(_input.text),
                          icon: const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      'AI can be wrong. See a veterinarian for sick hens.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final ChatMessage m;

  @override
  Widget build(BuildContext context) => Align(
    alignment: m.isUser ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      constraints: BoxConstraints(
        maxWidth: (MediaQuery.sizeOf(context).width * 0.8).clamp(0, 560),
      ),
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: m.isUser
            ? AppColors.primary
            : m.isError
            ? AppColors.criticalBg
            : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: m.isUser ? null : Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (m.isOffline)
            const Text('Basic tip', style: TextStyle(fontSize: 11.5)),
          SelectableText(
            m.text,
            style: TextStyle(
              height: 1.4,
              color: m.isUser ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    ),
  );
}
