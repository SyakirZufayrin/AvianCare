import 'package:flutter/material.dart';

import '../../state/aviancare_state.dart';
import '../../theme/app_theme.dart';

void showAiAdvisorPopup(BuildContext context, AvianCareState state) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return FractionallySizedBox(
        heightFactor: 0.92,
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          clipBehavior: Clip.antiAlias,
          child: AiAdvisorPopupContent(state: state),
        ),
      );
    },
  );
}

class AiAdvisorPopupContent extends StatefulWidget {
  final AvianCareState state;
  const AiAdvisorPopupContent({super.key, required this.state});

  @override
  State<AiAdvisorPopupContent> createState() => _AiAdvisorPopupContentState();
}

class _AiAdvisorPopupContentState extends State<AiAdvisorPopupContent> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;

  static const _quickTopics = [
    '🍽️ Feeding tips for laying hens',
    '🥚 How to improve egg production?',
    '💨 How to reduce coop ammonia?',
    '🌡️ Heat stress prevention',
    '🩺 Disease prevention tips',
  ];

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty || _sending) return;
    _controller.clear();
    setState(() => _sending = true);
    _scrollToBottom();
    await widget.state.askAiAdvisor(text);
    if (mounted) {
      setState(() => _sending = false);
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.of(context).viewInsets.bottom;

    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final messages = widget.state.aiMessages;
        final hasKey = widget.state.hasGeminiKey;

        return Padding(
          padding: EdgeInsets.only(bottom: keyboardInset),
          child: Column(
            children: [
              // Top Gradient Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: AppColors.nightGradient),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      'AI Laying Hen Advisor',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: hasKey
                                          ? AppColors.accent.withValues(
                                              alpha: 0.28,
                                            )
                                          : Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      hasKey ? 'Gemini' : 'Demo',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                hasKey
                                    ? 'Gemini  ·  ${widget.state.readingSource}'
                                    : 'Tap a question or type below',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          tooltip: 'Close',
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Veterinary Disclaimer (SRS CR033)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                color: AppColors.accentLight,
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 14,
                      color: AppColors.accentDark,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Recommendations only — consult a licensed vet for diagnosis.',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.accentDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Clickable Suggested Questions
              Container(
                width: double.infinity,
                color: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    itemCount: _quickTopics.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => ActionChip(
                      backgroundColor: AppColors.surfaceVariant,
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      label: Text(
                        _quickTopics[i],
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      onPressed: () => _send(_quickTopics[i]),
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),

              // Chat Messages
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  itemCount: messages.length + (_sending ? 1 : 0),
                  itemBuilder: (_, index) {
                    if (_sending && index == messages.length) {
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16)
                                .copyWith(bottomLeft: const Radius.circular(4)),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                hasKey ? 'Asking Gemini...' : 'Thinking...',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final msg = messages[index];
                    return Align(
                      alignment: msg.isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 11,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        decoration: BoxDecoration(
                          gradient: msg.isUser
                              ? const LinearGradient(
                                  colors: AppColors.nightGradient,
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : null,
                          color: msg.isUser ? null : Colors.white,
                          borderRadius: BorderRadius.circular(16).copyWith(
                            bottomRight: msg.isUser
                                ? const Radius.circular(4)
                                : null,
                            bottomLeft: !msg.isUser
                                ? const Radius.circular(4)
                                : null,
                          ),
                          border: msg.isUser
                              ? null
                              : Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          msg.text,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.42,
                            color: msg.isUser
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Input Bar
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                        style: TextStyle(fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: hasKey
                              ? 'Ask Gemini anything about your hens...'
                              : 'Type your question...',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          filled: true,
                          fillColor: AppColors.surfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: AppColors.nightGradient,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: IconButton(
                        onPressed: () => _send(_controller.text),
                        icon: const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
