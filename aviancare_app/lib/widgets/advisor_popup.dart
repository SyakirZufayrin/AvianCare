import 'dart:math';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/advisor_controller.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';

/// Common questions, each of which also has a built-in answer.
const advisorQuestions = [
  'How much feed do my hens need?',
  'How much water do hens drink?',
  'Why are my hens laying fewer eggs?',
  'What should I do when it is too hot?',
  'Macam mana nak kurangkan bau reban?',
  'How do I spot a sick hen?',
];

/// A round button floating over the page. It can be dragged out of the way and
/// comes to rest at the nearer side. Must be placed in a [Stack].
class AdvisorBubble extends StatefulWidget {
  const AdvisorBubble({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  State<AdvisorBubble> createState() => _AdvisorBubbleState();
}

class _AdvisorBubbleState extends State<AdvisorBubble> {
  static const _size = 60.0;

  /// Place within the free area, from 0 to 1, so that it survives rotation.
  Offset _place = const Offset(1, .92);
  bool _dragging = false;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: LayoutBuilder(
        builder: (context, box) {
          final free = Size(
            max(1, box.maxWidth - _size),
            max(1, box.maxHeight - _size),
          );
          return Stack(
            children: [
              AnimatedPositioned(
                duration: _dragging
                    ? Duration.zero
                    : const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                left: _place.dx * free.width,
                top: _place.dy * free.height,
                width: _size,
                height: _size,
                child: GestureDetector(
                  onPanStart: (_) => setState(() => _dragging = true),
                  onPanUpdate: (d) => setState(
                    () => _place = Offset(
                      (_place.dx + d.delta.dx / free.width).clamp(0, 1),
                      (_place.dy + d.delta.dy / free.height).clamp(0, 1),
                    ),
                  ),
                  onPanEnd: (_) => _rest(),
                  onPanCancel: _rest,
                  child: Tooltip(
                    message: 'AI Advisor',
                    // A long press starts a drag, not the label.
                    triggerMode: TooltipTriggerMode.manual,
                    child: Material(
                      color: AppColors.primary,
                      elevation: 6,
                      shape: const CircleBorder(
                        side: BorderSide(color: Colors.white, width: 3),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: widget.onTap,
                        child: const Icon(
                          Icons.auto_awesome_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  void _rest() => setState(() {
    _dragging = false;
    _place = Offset(_place.dx < .5 ? 0 : 1, _place.dy);
  });
}

/// Opens the advisor in a box above the navigation bar, over the current page.
Future<void> showAdvisor(
  BuildContext context, {
  required AdvisorController advisor,
  required CoopController coop,
  required UserProfile user,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Close advisor',
  barrierColor: Colors.black45,
  transitionDuration: const Duration(milliseconds: 200),
  transitionBuilder: (_, animation, _, child) => FadeTransition(
    opacity: animation,
    child: ScaleTransition(
      scale: Tween(
        begin: .85,
        end: 1.0,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      alignment: const Alignment(0, .9),
      child: child,
    ),
  ),
  pageBuilder: (_, _, _) =>
      _AdvisorPopup(advisor: advisor, coop: coop, user: user),
);

class _AdvisorPopup extends StatefulWidget {
  const _AdvisorPopup({
    required this.advisor,
    required this.coop,
    required this.user,
  });
  final AdvisorController advisor;
  final CoopController coop;
  final UserProfile user;
  @override
  State<_AdvisorPopup> createState() => _AdvisorPopupState();
}

class _AdvisorPopupState extends State<_AdvisorPopup> {
  final _input = TextEditingController();

  /// Opens on the common questions; an earlier chat is one tap away.
  late bool _showChat = widget.advisor.busy;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _ask(String text) {
    if (text.trim().isEmpty || widget.advisor.busy) return;
    _input.clear();
    setState(() => _showChat = true);
    widget.advisor.ask(text, widget.coop.describe(widget.user));
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        // Clear of the navigation bar, or of the keyboard while typing.
        padding: EdgeInsets.fromLTRB(12, 12, 12, max(84, keyboard + 8)),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440, maxHeight: 520),
            child: Material(
              color: AppColors.surface,
              elevation: 12,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: ListenableBuilder(
                listenable: widget.advisor,
                builder: (context, _) => _content(typing: keyboard > 0),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content({required bool typing}) {
    final a = widget.advisor;
    final started = _showChat && a.messages.isNotEmpty;
    return Column(
      children: [
        ColoredBox(
          color: AppColors.primary,
          child: Row(
            children: [
              const SizedBox(width: 16),
              const Icon(Icons.auto_awesome_rounded, color: Colors.white),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'AI Advisor',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!started && a.messages.isNotEmpty)
                IconButton(
                  tooltip: 'Previous chat',
                  color: Colors.white,
                  onPressed: () => setState(() => _showChat = true),
                  icon: const Icon(Icons.history_rounded),
                ),
              if (started)
                IconButton(
                  tooltip: 'Clear chat',
                  color: Colors.white,
                  onPressed: a.clear,
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
              IconButton(
                tooltip: 'Close',
                color: Colors.white,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        Expanded(child: started ? _chat(a) : _questions(a)),
        // The questions stay within reach during a chat.
        if (started && !typing)
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: advisorQuestions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => Center(
                child: ActionChip(
                  label: Text(advisorQuestions[i]),
                  onPressed: () => _ask(advisorQuestions[i]),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _ask,
                  decoration: const InputDecoration(
                    hintText: 'Ask a question',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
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
        if (!typing)
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Text(
              'AI can be wrong. See a veterinarian for sick hens.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5),
            ),
          ),
      ],
    );
  }

  Widget _questions(AdvisorController a) => ListView(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
    children: [
      const Text(
        'Common questions',
        style: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      for (final q in [
        // Needs the AI: the built-in tips do not know the readings.
        if (a.hasKey) 'How is my coop right now?',
        ...advisorQuestions,
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _ask(q),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Text(
                  q,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      if (!a.hasKey)
        const Text(
          'Basic tips only. Add a Gemini API key in Profile to get AI answers about your coop.',
          style: TextStyle(fontSize: 12),
        ),
    ],
  );

  Widget _chat(AdvisorController a) => ListView(
    reverse: true,
    padding: const EdgeInsets.all(14),
    children: [
      if (a.busy)
        const Align(
          alignment: Alignment.centerLeft,
          child: Padding(padding: EdgeInsets.all(12), child: Text('Thinking…')),
        ),
      for (final m in a.messages.reversed) _Bubble(m),
    ],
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
        maxWidth: (MediaQuery.sizeOf(context).width * 0.75).clamp(0, 340),
      ),
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: m.isUser
            ? AppColors.primary
            : m.isError
            ? AppColors.criticalBg
            : AppColors.surfaceVariant,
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
