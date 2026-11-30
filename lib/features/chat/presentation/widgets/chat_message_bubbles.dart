import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/features/chat/presentation/widgets/bot_rich_text.dart';
import 'package:tarlan_bank/features/chat/presentation/widgets/chat_message_view.dart';

// ---------------------------------------------------------------------------
// Bubbles
// ---------------------------------------------------------------------------
class AnimatedChatBubble extends StatelessWidget {
  final ChatMessageView message;
  final AnimationController? entranceAnim;
  final VoidCallback? onLongPress;

  const AnimatedChatBubble({
    super.key,
    required this.message,
    this.entranceAnim,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    Widget bubble = ChatMessageBubble(
      message: message,
      onLongPress: onLongPress,
    );
    if (entranceAnim != null) {
      bubble = FadeTransition(
        opacity: CurvedAnimation(parent: entranceAnim!, curve: Curves.easeOut),
        child: SlideTransition(
          position:
              Tween<Offset>(
                begin: Offset(message.isBot ? -0.06 : 0.06, 0.04),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(
                  parent: entranceAnim!,
                  curve: Curves.easeOutCubic,
                ),
              ),
          child: bubble,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: bubble,
    );
  }
}

class ChatMessageBubble extends StatelessWidget {
  final ChatMessageView message;
  final VoidCallback? onLongPress;

  const ChatMessageBubble({super.key, required this.message, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isBot = message.isBot;
    return Align(
      alignment: isBot ? Alignment.centerLeft : Alignment.centerRight,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.80,
          ),
          child: Column(
            crossAxisAlignment: isBot
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: isBot ? cs.surfaceContainerHigh : cs.primary,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isBot ? 4 : 18),
                    bottomRight: Radius.circular(isBot ? 18 : 4),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (isBot ? cs.shadow : cs.primary).withValues(
                        alpha: 0.08,
                      ),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: isBot
                          ? ValueListenableBuilder<bool>(
                              valueListenable: message.isStreamingNotifier,
                              builder: (_, streaming, _) {
                                return ValueListenableBuilder<String>(
                                  valueListenable: message.textNotifier,
                                  builder: (_, text, _) {
                                    if (text.isEmpty) {
                                      return const SizedBox(
                                        width: 4,
                                        height: 20,
                                      );
                                    }
                                    return BotRichText(
                                      text: text,
                                      cs: cs,
                                      tt: tt,
                                      isStreaming: streaming,
                                    );
                                  },
                                );
                              },
                            )
                          : ValueListenableBuilder<String>(
                              valueListenable: message.textNotifier,
                              builder: (_, text, _) => Text(
                                text,
                                style: tt.bodyMedium?.copyWith(
                                  color: cs.onPrimary,
                                  height: 1.45,
                                ),
                              ),
                            ),
                    ),
                    if (isBot)
                      ValueListenableBuilder<bool>(
                        valueListenable: message.isStreamingNotifier,
                        builder: (_, streaming, _) {
                          if (!streaming) return const SizedBox.shrink();
                          return const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: TypingDots(),
                          );
                        },
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
                child: Text(
                  _formatTime(message.timestamp),
                  style: tt.labelSmall?.copyWith(
                    color: cs.onSurfaceVariant.withValues(alpha: 0.6),
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _formatTime(DateTime time) {
    final hours = time.hour.toString().padLeft(2, '0');
    final minutes = time.minute.toString().padLeft(2, '0');
    return '$hours:$minutes';
  }
}

class TypingDots extends StatefulWidget {
  const TypingDots({super.key});

  @override
  State<TypingDots> createState() => TypingDotsState();
}

class TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: 28,
      height: 14,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(3, (index) {
          return AnimatedBuilder(
            animation: _controller,
            builder: (_, _) {
              final phase = (_controller.value - index * 0.18).clamp(0.0, 1.0);
              final scale =
                  0.5 + 0.5 * (1 - (phase - 0.5).abs() * 2).clamp(0.0, 1.0);
              return Transform.scale(
                scale: scale,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              );
            },
          );
        }),
      ),
    );
  }
}
