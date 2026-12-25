import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import '../models/health_chat.dart';
import '../theme_tokens.dart';
import 'common_widgets.dart';

/// Sends the conversation so far and returns the assistant's reply.
typedef AssistantAsk = Future<HealthChatReply> Function(
  List<ChatTurn> turns,
  String language,
);

/// The chat used by the health assistant and the vaccine assistant: notices, suggested
/// questions, the conversation, a typing indicator, errors with a retry, and the composer.
/// The answers come from the server; nothing here is medical text.
class AssistantChat extends StatefulWidget {
  const AssistantChat({
    super.key,
    required this.ask,
    required this.suggestions,
    required this.safetyNotice,
    this.status,
    this.demoNotice,
    this.extraNotice,
    this.onChanged,
    this.footer,
  });

  final AssistantAsk ask;

  /// Arabic and English pairs.
  final List<(String, String)> suggestions;
  final (String, String) safetyNotice;

  /// When given and the status says demo, [demoNotice] is shown on top.
  final Future<HealthAssistantStatus>? status;
  final (String, String)? demoNotice;

  /// An optional second notice under the safety one, for example about the schedule.
  final (String, String)? extraNotice;

  /// Called with the number of messages and whether a reply is on its way.
  final void Function(int turns, bool sending)? onChanged;
  final Widget? footer;

  @override
  State<AssistantChat> createState() => AssistantChatState();
}

class AssistantChatState extends State<AssistantChat> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _endKey = GlobalKey();
  final List<ChatTurn> _turns = [];
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(VoidCallback change) {
    setState(change);
    widget.onChanged?.call(_turns.length, _sending);
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final end = _endKey.currentContext;
      if (end != null) {
        Scrollable.ensureVisible(
          end,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    final language = context.isArabic ? 'ar' : 'en';
    _changed(() {
      _turns.add(ChatTurn(fromUser: true, text: text));
      _sending = true;
      _error = null;
      _input.clear();
    });
    _scrollToEnd();
    await _ask(language);
  }

  Future<void> _ask(String language) async {
    try {
      final reply = await widget.ask(List.unmodifiable(_turns), language);
      if (!mounted) return;
      _changed(() => _turns.add(reply.toTurn()));
    } catch (error) {
      if (!mounted) return;
      _changed(() => _error = errorText(context, error));
    } finally {
      if (mounted) _changed(() => _sending = false);
      _scrollToEnd();
    }
  }

  Future<void> _retry() async {
    if (_sending) return;
    final language = context.isArabic ? 'ar' : 'en';
    _changed(() {
      _sending = true;
      _error = null;
    });
    _scrollToEnd();
    await _ask(language);
  }

  /// Starts over with an empty conversation.
  void restart() {
    if (_sending) return;
    _changed(() {
      _turns.clear();
      _error = null;
      _input.clear();
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.status != null && widget.demoNotice != null)
        FutureBuilder<HealthAssistantStatus>(
          future: widget.status,
          builder: (context, snapshot) {
            final status = snapshot.data;
            if (status == null || !status.isDemo) {
              return const SizedBox.shrink();
            }
            final (arabic, english) = widget.demoNotice!;
            return AssistantNotice(
              icon: Icons.science_outlined,
              color: ShifaColors.warning,
              text: context.tr(arabic, english),
            );
          },
        ),
      AssistantNotice(
        icon: Icons.health_and_safety_outlined,
        color: shifaGreen,
        text: context.tr(widget.safetyNotice.$1, widget.safetyNotice.$2),
      ),
      if (widget.extraNotice != null)
        AssistantNotice(
          icon: Icons.info_outline_rounded,
          color: ShifaColors.info,
          text: context.tr(widget.extraNotice!.$1, widget.extraNotice!.$2),
        ),
      if (_turns.isEmpty)
        _Suggestions(suggestions: widget.suggestions, onPick: _send),
      for (final turn in _turns) _Bubble(turn: turn),
      if (_sending) const _Typing(),
      if (_error != null)
        SectionCard(
          color: ShifaColors.error.withValues(alpha: 0.06),
          borderColor: ShifaColors.error.withValues(alpha: 0.4),
          child: Row(
            children: [
              Icon(Icons.error_outline_rounded, color: ShifaColors.error),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _error!,
                  style: TextStyle(color: shifaInk, height: 1.5),
                ),
              ),
              TextButton(
                onPressed: _retry,
                child: Text(context.tr('إعادة المحاولة', 'Try again')),
              ),
            ],
          ),
        ),
      SizedBox(key: _endKey, height: 4),
      const SizedBox(height: ShifaSpacing.xs),
      _Composer(
        controller: _input,
        focus: _focus,
        sending: _sending,
        onSend: _send,
      ),
      if (widget.footer != null) ...[
        const SizedBox(height: ShifaSpacing.sm),
        widget.footer!,
      ],
    ],
  );
}

/// A small coloured note above the chat.
class AssistantNotice extends StatelessWidget {
  const AssistantNotice({
    super.key,
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: ShifaSpacing.xs),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: shifaInk, fontSize: 12.5, height: 1.5),
          ),
        ),
      ],
    ),
  );
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.suggestions, required this.onPick});

  final List<(String, String)> suggestions;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ShifaSpacing.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.tr('جرّب أن تسأل:', 'Try asking:'),
          style: TextStyle(
            color: shifaDeepGreen,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: ShifaSpacing.xs),
        Wrap(
          spacing: ShifaSpacing.xs,
          runSpacing: ShifaSpacing.xs,
          children: [
            for (final (arabic, english) in suggestions)
              ActionChip(
                avatar: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                label: Text(context.tr(arabic, english)),
                onPressed: () => onPick(context.tr(arabic, english)),
              ),
          ],
        ),
      ],
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.turn});

  final ChatTurn turn;

  @override
  Widget build(BuildContext context) {
    final user = turn.fromUser;
    final emergency = turn.emergency;
    final accent = emergency ? ShifaColors.error : shifaGreen;
    return Align(
      alignment: user
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Container(
          margin: const EdgeInsets.only(bottom: ShifaSpacing.xs),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: user
                ? ShifaColors.primaryContainer
                : emergency
                ? ShifaColors.error.withValues(alpha: 0.07)
                : ShifaColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: user
                  ? Colors.transparent
                  : accent.withValues(alpha: emergency ? 0.5 : 0.18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!user && (emergency || turn.demo))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        emergency
                            ? Icons.emergency_outlined
                            : Icons.science_outlined,
                        size: 16,
                        color: emergency
                            ? ShifaColors.error
                            : ShifaColors.warning,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        emergency
                            ? context.tr(
                                'حالة طارئة محتملة',
                                'Possible emergency',
                              )
                            : context.tr('رد تجريبي', 'Demo reply'),
                        style: TextStyle(
                          color: emergency
                              ? ShifaColors.error
                              : ShifaColors.warning,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              SelectableText(
                turn.text,
                style: TextStyle(color: shifaInk, height: 1.65, fontSize: 14.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: Container(
      margin: const EdgeInsets.only(bottom: ShifaSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: ShifaColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: shifaGreen.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Text(
            context.tr('جارٍ كتابة الرد...', 'Writing a reply...'),
            style: TextStyle(color: shifaMuted, fontSize: 13),
          ),
        ],
      ),
    ),
  );
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focus,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: TextField(
          controller: controller,
          focusNode: focus,
          enabled: !sending,
          minLines: 1,
          maxLines: 4,
          maxLength: 1500,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => onSend(),
          decoration: InputDecoration(
            counterText: '',
            hintText: context.tr(
              'اكتب سؤالك هنا...',
              'Type your question here...',
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      IconButton.filled(
        tooltip: context.tr('إرسال', 'Send'),
        onPressed: sending ? null : onSend,
        icon: const Icon(Icons.send_rounded),
      ),
    ],
  );
}
