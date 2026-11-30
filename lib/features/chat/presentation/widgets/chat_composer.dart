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
          padding: const EdgeInsets.fromLTRB(32, 16, 32, 8),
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
  static const _horizontalPadding = 12.0;

  late final ScrollController _scrollController;
  Timer? _autoScrollTimer;
  Timer? _resumeTimer;
  double _speed = 1;
  double _targetSpeed = 1;
  double _cycleExtent = 0;
  bool _userInteracting = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _prepareLoop();
      _startAutoScroll();
    });
  }

  void _prepareLoop() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final contentWidth = position.maxScrollExtent + position.viewportDimension;
    final available = contentWidth - 2 * _horizontalPadding;
    if (available <= 0 || widget.questions.isEmpty) return;
    _cycleExtent = available / 3;
    if (_cycleExtent > 0) {
      _scrollController.jumpTo(_cycleExtent);
    }
  }

  void _startAutoScroll() {
    _autoScrollTimer = Timer.periodic(_tick, (_) {
      if (!mounted || _userInteracting) return;
      if (!_scrollController.hasClients || _cycleExtent <= 0) return;
      final position = _scrollController.position;
      // Ease the velocity toward its target so touch pauses and resumes are
      // smooth instead of an abrupt stop/start.
      _speed += (_targetSpeed - _speed) * 0.08;
      if (_speed < 0.01 && _targetSpeed == 0) return;
      if (position.pixels >= _cycleExtent * 2) {
        // Three identical copies are laid out; jumping back by one copy keeps
        // the visible chips identical, so the loop has no visible seam.
        _scrollController.jumpTo(position.pixels - _cycleExtent);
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
        child: ListView.builder(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          itemCount: widget.questions.length * 3,
          itemBuilder: (_, index) {
            final question = widget.questions[index % widget.questions.length];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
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
                    color: cs.secondaryContainer,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: cs.outline.withValues(alpha: 0.3),
                    ),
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
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
