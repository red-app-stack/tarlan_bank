import 'dart:async';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/features/chat/presentation/widgets/chat_icons.dart';

// ---------------------------------------------------------------------------
// Empty state — kitaphub's icon-first layout with bank/support wording.
// ---------------------------------------------------------------------------
class ChatEmptyState extends StatelessWidget {
  final Animation<double> fade;
  final String title;
  final String subtitle;
  final String greeting;

  const ChatEmptyState({
    super.key,
    required this.fade,
    required this.title,
    required this.subtitle,
    required this.greeting,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return FadeTransition(
      opacity: fade,
      child: Semantics(
        label: greeting,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cs.primaryContainer.withValues(alpha: 0.45),
                  boxShadow: [
                    BoxShadow(
                      color: cs.primary.withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: SvgPicture.asset(ChatIcons.chatbot),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Scrollable suggestion questions (kitaphub behaviour, bank questions).
// ---------------------------------------------------------------------------
class SuggestionChips extends StatefulWidget {
  final List<String> questions;
  final ValueChanged<String> onSelected;

  const SuggestionChips({
    super.key,
    required this.questions,
    required this.onSelected,
  });

  @override
  State<SuggestionChips> createState() => SuggestionChipsState();
}

class SuggestionChipsState extends State<SuggestionChips> {
  static const _tick = Duration(milliseconds: 30);
  static const _baseStep = 1.2;
  static const _resumeDelay = Duration(seconds: 2);
  static const _wrapDuration = Duration(milliseconds: 600);

  late final ScrollController _scrollController;
  Timer? _autoScrollTimer;
  Timer? _resumeTimer;
  double _speed = 1;
  double _targetSpeed = 1;
  bool _userInteracting = false;
  bool _wrapping = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startAutoScroll());
  }

  void _startAutoScroll() {
    _autoScrollTimer = Timer.periodic(_tick, (_) {
      if (!mounted || _userInteracting || _wrapping) return;
      final position = _scrollController.position;
      if (!_scrollController.hasClients || position.maxScrollExtent <= 0) {
        return;
      }
      // Ease the velocity toward its target so touch pauses and resumes are
      // smooth instead of an abrupt stop/start.
      _speed += (_targetSpeed - _speed) * 0.08;
      if (_speed < 0.01 && _targetSpeed == 0) return;
      if (position.pixels >= position.maxScrollExtent) {
        _wrapping = true;
        _scrollController
            .animateTo(0, duration: _wrapDuration, curve: Curves.easeInOut)
            .whenComplete(() {
              _wrapping = false;
            });
      } else {
        _scrollController.jumpTo(position.pixels + _speed * _baseStep);
      }
    });
  }

  void _pauseAutoScroll() {
    _userInteracting = true;
    _targetSpeed = 0;
    _resumeTimer?.cancel();
  }

  void _scheduleResume() {
    _resumeTimer?.cancel();
    _resumeTimer = Timer(_resumeDelay, () {
      if (!mounted) return;
      _userInteracting = false;
      _targetSpeed = 1;
    });
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _resumeTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return SizedBox(
      height: 44,
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollStartNotification &&
              notification.dragDetails != null) {
            _pauseAutoScroll();
          } else if (notification is ScrollEndNotification &&
              _userInteracting) {
            _scheduleResume();
          }
          return false;
        },
        child: ListView.separated(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          itemCount: widget.questions.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, index) {
            final question = widget.questions[index];
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _pauseAutoScroll(),
              onTapUp: (_) {
                _scheduleResume();
                widget.onSelected(question);
              },
              onTapCancel: _scheduleResume,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cs.outline.withValues(alpha: 0.3)),
                ),
                child: Center(
                  child: Text(
                    question,
                    style: tt.labelMedium?.copyWith(
                      color: cs.onSecondaryContainer,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Input field and send button (kitaphub style).
// ---------------------------------------------------------------------------
class ChatInputField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final ValueChanged<String> onSubmitted;
  final String hint;

  const ChatInputField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onSubmitted,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      maxLines: 4,
      minLines: 1,
      textInputAction: TextInputAction.send,
      onSubmitted: onSubmitted,
      textAlignVertical: TextAlignVertical.center,
      style: tt.bodyMedium,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: tt.bodyMedium?.copyWith(
          color: cs.onSurfaceVariant.withValues(alpha: 0.6),
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 12, right: 4),
          child: Center(
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: ChatIcons.icon(
              ChatIcons.chatBubble,
              size: 20,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
        prefixIconConstraints: const BoxConstraints(maxWidth: 36),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 12,
          horizontal: 12,
        ),
        isDense: false,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: cs.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: cs.primary.withValues(alpha: 0.6),
            width: 1.5,
          ),
        ),
        filled: true,
        fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.7),
      ),
    );
  }
}

class ChatSendButton extends StatelessWidget {
  final bool isProcessing;
  final VoidCallback onPressed;

  const ChatSendButton({
    super.key,
    required this.isProcessing,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: isProcessing ? cs.onSurface.withValues(alpha: 0.10) : cs.primary,
        borderRadius: BorderRadius.circular(24),
        boxShadow: isProcessing
            ? const []
            : [
                BoxShadow(
                  color: cs.primary.withValues(alpha: 0.30),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: isProcessing ? null : onPressed,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: isProcessing
                  ? SizedBox.square(
                      key: const ValueKey('loader'),
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: cs.onSurfaceVariant,
                      ),
                    )
                  : ChatIcons.icon(
                      ChatIcons.send,
                      key: const ValueKey('send'),
                      size: 20,
                      color: cs.onPrimary,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
