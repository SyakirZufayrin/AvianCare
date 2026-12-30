import 'dart:math';

import 'package:flutter/material.dart';

import '../l10n/language.dart';
import '../models/models.dart';
import '../state/advisor_controller.dart';
import '../state/coop_controller.dart';
import '../theme/app_theme.dart';
import 'coop_banner.dart';

/// Common questions, each of which also has a built-in answer.
enum AdvisorTopic {
  feed(
    'How much feed do my hens need?',
    Icons.grass_rounded,
    AppColors.accentDark,
    AppColors.accentLight,
  ),
  water(
    'How much water do hens drink?',
    Icons.water_drop_rounded,
    AppColors.info,
    AppColors.infoBg,
  ),
  eggs(
    'Why are my hens laying fewer eggs?',
    Icons.egg_rounded,
    AppColors.primary,
    AppColors.primaryLight,
  ),
  heat(
    'What should I do when it is too hot?',
    Icons.wb_sunny_rounded,
    AppColors.warning,
    AppColors.warningBg,
  ),
  smell(
    'How do I reduce the coop smell?',
    Icons.air_rounded,
    AppColors.normal,
    AppColors.normalBg,
  ),
  illness(
    'How do I spot a sick hen?',
    Icons.medical_services_rounded,
    AppColors.critical,
    AppColors.criticalBg,
  );

  const AdvisorTopic(this.question, this.icon, this.color, this.background);
  final String question;
  final IconData icon;
  final Color color;
  final Color background;
}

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
                    message: tr('AI Advisor'),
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
                        child: const Padding(
                          padding: EdgeInsets.all(3),
                          child: HenAvatar(size: _size - 6),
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
  barrierLabel: tr('Close advisor'),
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
            constraints: const BoxConstraints(maxWidth: 440, maxHeight: 615),
            child: Material(
              color: AppColors.surface,
              elevation: 12,
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              child: ListenableBuilder(
                listenable: widget.advisor,
                builder: (_, _) => LayoutBuilder(
                  builder: (_, box) =>
                      _content(compact: keyboard > 0 || box.maxHeight < 360),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// [compact] leaves room for the answers while typing or on a low screen.
  Widget _content({required bool compact}) {
    final a = widget.advisor;
    final started = _showChat && a.messages.isNotEmpty;
    return Column(
      children: [
        _header(a, started: started, compact: compact),
        Expanded(child: started ? _chat(a) : _questions(a)),
        // The questions stay within reach during a chat.
        if (started && !compact)
          SizedBox(
            height: 50,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: AdvisorTopic.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final t = AdvisorTopic.values[i];
                return Center(
                  child: ActionChip(
                    avatar: Icon(t.icon, size: 17, color: t.color),
                    label: Text(tr(t.question)),
                    backgroundColor: t.background,
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    onPressed: () => _ask(tr(t.question)),
                  ),
                );
              },
            ),
          ),
        _inputRow(a),
        if (!compact)
          Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Text(
              tr('AI can be wrong. See a veterinarian for sick hens.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5),
            ),
          ),
      ],
    );
  }

  Widget _header(
    AdvisorController a, {
    required bool started,
    required bool compact,
  }) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(colors: AppColors.heroGradient),
    ),
    child: Padding(
      padding: EdgeInsets.fromLTRB(16, compact ? 4 : 14, 6, compact ? 4 : 14),
      child: Row(
        children: [
          HenAvatar(size: compact ? 34 : 50),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('AI Advisor'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (!compact)
                  Text(
                    tr('Your laying hen helper'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white, fontSize: 12.5),
                  ),
              ],
            ),
          ),
          if (!started && a.messages.isNotEmpty)
            IconButton(
              tooltip: tr('Previous chat'),
              color: Colors.white,
              onPressed: () => setState(() => _showChat = true),
              icon: const Icon(Icons.history_rounded),
            ),
          if (started)
            IconButton(
              tooltip: tr('Clear chat'),
              color: Colors.white,
              onPressed: a.clear,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
          IconButton(
            tooltip: tr('Close'),
            color: Colors.white,
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    ),
  );

  Widget _inputRow(AdvisorController a) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(26),
      borderSide: BorderSide(color: color),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 10, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _input,
              textInputAction: TextInputAction.send,
              onSubmitted: _ask,
              decoration: InputDecoration(
                hintText: tr('Ask a question'),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 13,
                ),
                enabledBorder: border(AppColors.border),
                focusedBorder: border(AppColors.primary),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            tooltip: tr('Send'),
            onPressed: a.busy ? null : () => _ask(_input.text),
            icon: const Icon(Icons.arrow_upward_rounded),
          ),
        ],
      ),
    );
  }

  Widget _questions(AdvisorController a) {
    const topics = AdvisorTopic.values;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
      children: [
        Text(
          tr('Hi ${widget.user.fullName.split(' ').first}, how can I help?'),
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(tr('Common questions'), style: TextStyle(fontSize: 13)),
        const SizedBox(height: 12),
        // Needs the AI: the built-in tips do not know the readings.
        if (a.hasKey) ...[
          _QuestionCard(
            question: tr('How is my coop right now?'),
            icon: Icons.monitor_heart_rounded,
            color: AppColors.primary,
            background: AppColors.primaryLight,
            onTap: _ask,
          ),
          const SizedBox(height: 10),
        ],
        for (var i = 0; i < topics.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _QuestionCard.of(topics[i], _ask)),
                  const SizedBox(width: 10),
                  Expanded(child: _QuestionCard.of(topics[i + 1], _ask)),
                ],
              ),
            ),
          ),
        if (!a.hasKey)
          Text(
            tr(
              'Basic tips only. Add a Gemini API key in Profile to get AI answers about your coop.',
            ),
            style: TextStyle(fontSize: 12),
          ),
      ],
    );
  }

  Widget _chat(AdvisorController a) => ColoredBox(
    color: AppColors.surfaceVariant,
    child: ListView(
      reverse: true,
      padding: const EdgeInsets.all(14),
      children: [
        if (a.busy) const _AdvisorRow(child: _TypingDots()),
        for (final m in a.messages.reversed) _Bubble(m),
      ],
    ),
  );
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.icon,
    required this.color,
    required this.background,
    required this.onTap,
  });

  _QuestionCard.of(AdvisorTopic t, this.onTap)
    : question = tr(t.question),
      icon = t.icon,
      color = t.color,
      background = t.background;

  final String question;
  final IconData icon;
  final Color color;
  final Color background;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: background,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => onTap(question),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: color,
              child: Icon(icon, size: 18, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              question,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13.5,
                height: 1.25,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Something the advisor says, next to its face.
class _AdvisorRow extends StatelessWidget {
  const _AdvisorRow({required this.child, this.color = AppColors.surface});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 5, bottom: 5, right: 24),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const HenAvatar(size: 30),
        const SizedBox(width: 8),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.all(Radius.circular(18))
                  .copyWith(bottomLeft: const Radius.circular(4)),
              border: Border.all(color: AppColors.border),
            ),
            child: child,
          ),
        ),
      ],
    ),
  );
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat();

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('Thinking'),
    child: AnimatedBuilder(
      animation: _wave,
      builder: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2.5, vertical: 5),
              child: Opacity(
                opacity:
                    .35 + .65 * max(0, sin((_wave.value - i / 5) * 2 * pi)),
                child: const CircleAvatar(
                  radius: 4,
                  backgroundColor: AppColors.primary,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final ChatMessage m;

  @override
  Widget build(BuildContext context) {
    final text = SelectableText(
      m.isError ? tr(m.text) : m.text,
      style: TextStyle(
        height: 1.4,
        color: m.isUser ? Colors.white : AppColors.textPrimary,
      ),
    );
    if (!m.isUser) {
      return _AdvisorRow(
        color: m.isError ? AppColors.criticalBg : AppColors.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (m.isOffline)
              Text(
                tr('Basic tip'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            if (m.reason case final reason?)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(tr(reason), style: const TextStyle(fontSize: 12)),
              ),
            text,
          ],
        ),
      );
    }
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(top: 5, bottom: 5, left: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: const BorderRadius.all(Radius.circular(18))
              .copyWith(bottomRight: const Radius.circular(4)),
        ),
        child: text,
      ),
    );
  }
}
