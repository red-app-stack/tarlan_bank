import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/providers/service_providers.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/frosted_app_bar.dart';
import 'package:tarlan_bank/features/chat/data/chat_service.dart';
import 'package:tarlan_bank/features/chat/domain/message.dart';
import 'package:tarlan_bank/features/chat/presentation/widgets/chat_composer.dart';
import 'package:tarlan_bank/features/chat/presentation/widgets/chat_icons.dart';
import 'package:tarlan_bank/features/chat/presentation/widgets/chat_message_bubbles.dart';
import 'package:tarlan_bank/features/chat/presentation/widgets/chat_message_view.dart';
import 'package:tarlan_bank/features/chat/presentation/widgets/message_options_sheet.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';
import 'package:uuid/uuid.dart';

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------
class ChatBotScreen extends ConsumerStatefulWidget {
  const ChatBotScreen({super.key});

  @override
  ConsumerState<ChatBotScreen> createState() => _ChatBotScreenState();
}

class _ChatBotScreenState extends ConsumerState<ChatBotScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final List<ChatMessageView> _messages = [];
  final Map<String, AnimationController> _messageAnimations = {};
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final Uuid _uuid = const Uuid();
  late final ValueNotifier<double> _keyboardHeight;
  late final ValueNotifier<bool> _isProcessingNotifier;
  late final ChatService chat;
  late final String _sessionId;
  Timer? _scrollTimer;
  bool _wasNearBottom = false;
  String? _streamingMessageId;
  late final AnimationController _headerAnimationController;
  late final Animation<double> _headerFade;
  late final Animation<Offset> _headerSlide;

  /// The bank's example questions. Kept verbatim — only their presentation
  /// (a horizontally auto-scrolling row of chips) was reworked.
  static const List<String> kquestions = [
    'Когда пришла зарплата?',
    'Когда истекает моя карта?',
    'Сколько осталось выплатить по кредиту?',
    'Сколько процентов по вкладу?',
    'Сколько у меня сейчас на счёте?',
    'Где ближайший банкомат?',
    'Когда платить за интернет?',
    'Как подключить Apple Pay?',
    'Как изменить лимит по карте?',
    'Как подключить SMS-уведомления?',
    'Как сменить ПИН-код карты?',
    'Могу ли я заказать новую карту онлайн?',
    'Как открыть вклад на 6 месяцев?',
    'Какие комиссии за переводы?',
    'Как перевести деньги между своими счетами?',
    'Как заблокировать карту при потере?',
    'Как изменить адрес электронной почты или телефон?',
    'Есть ли бонусы за покупки по карте?',
  ];

  List<String> _remainingSuggestions = List<String>.from(kquestions);

  @override
  void initState() {
    super.initState();
    chat = ChatService(dio: ref.read(dioManagerProvider));
    _sessionId = _uuid.v4();
    _keyboardHeight = ValueNotifier(0.0);
    _isProcessingNotifier = ValueNotifier(false);
    WidgetsBinding.instance.addObserver(this);

    _headerAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    final sharedCurve = CurvedAnimation(
      parent: _headerAnimationController,
      curve: Curves.easeOut,
    );
    _headerFade = sharedCurve;
    _headerSlide = Tween<Offset>(
      begin: const Offset(0.0, 1),
      end: const Offset(0.0, 0.7),
    ).animate(sharedCurve);
    _headerAnimationController.forward();

    // Kitaphub warms the session up on entry without showing a greeting
    // bubble, so the empty state and the suggestion row stay visible.
    _warmup();
  }

  Future<void> _warmup() async {
    try {
      await chat.warmup();
    } catch (e) {
      debugPrint('ChatBotScreen: warmup skipped — $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollTimer?.cancel();
    _headerAnimationController.dispose();
    for (final controller in _messageAnimations.values) {
      controller.dispose();
    }
    for (final message in _messages) {
      message.dispose();
    }
    _textController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    _keyboardHeight.dispose();
    _isProcessingNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    _checkNearBottom();
    super.didChangeMetrics();
    _updateKeyboardHeight();
    if (_keyboardHeight.value > 0 && _wasNearBottom) {
      _scheduleScrollToBottom();
    }
  }

  void _updateKeyboardHeight() {
    if (!mounted) return;
    _keyboardHeight.value = MediaQueryData.fromView(View.of(context))
        .viewInsets
        .bottom;
  }

  void _checkNearBottom() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    _wasNearBottom = (position.maxScrollExtent - position.pixels) <= 140;
  }

  void _setProcessing(bool value) {
    _isProcessingNotifier.value = value;
    if (mounted) setState(() {});
  }

  AnimationController _makeEntranceAnimation() {
    return AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    )..forward();
  }

  void _addMessage(ChatMessageView message) {
    final controller = _makeEntranceAnimation();
    setState(() {
      _messages.add(message);
      _messageAnimations[message.id] = controller;
    });
    _scheduleScrollToBottom();
  }

  /// Push a streaming chunk — updates the ValueNotifier directly.
  void _pushChunk(String id, String fullText) {
    final index = _messages.lastIndexWhere((message) => message.id == id);
    if (index == -1) return;
    _messages[index].text = fullText;
    _scheduleScrollToBottom(fast: true);
  }

  void _finalizeMessage(String id) {
    final index = _messages.lastIndexWhere((message) => message.id == id);
    if (index == -1) return;
    _messages[index].isStreaming = false;
  }

  Future<void> _handleSend(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isProcessingNotifier.value) return;

    final l = AppLocalizations.of(context);
    _textController.clear();
    _setProcessing(true);
    _addMessage(
      ChatMessageView(
        id: _uuid.v4(),
        isBot: false,
        text: text,
        timestamp: DateTime.now(),
      ),
    );

    final botMessage = ChatMessageView(
      id: _uuid.v4(),
      isBot: true,
      text: '',
      isStreaming: true,
      timestamp: DateTime.now(),
    );
    _streamingMessageId = botMessage.id;
    _addMessage(botMessage);

    final accumulated = StringBuffer();
    try {
      await chat.sendMessage(
        sessionId: _sessionId,
        message: text,
        onChunk: (chunk) {
          accumulated.write(chunk);
          final id = _streamingMessageId;
          if (id != null) _pushChunk(id, accumulated.toString());
        },
      );
      final id = _streamingMessageId;
      if (id != null) _finalizeMessage(id);
    } catch (e) {
      final id = _streamingMessageId;
      if (id != null) {
        _pushChunk(
          id,
          accumulated.isEmpty ? l.chatErrorResponse : accumulated.toString(),
        );
        _finalizeMessage(id);
      }
      debugPrint('ChatBotScreen: send failed — $e');
    } finally {
      _streamingMessageId = null;
      _setProcessing(false);
      _scheduleScrollToBottom();
    }
  }

  void _scheduleScrollToBottom({bool fast = false}) {
    _scrollTimer?.cancel();
    _scrollTimer = Timer(Duration(milliseconds: fast ? 50 : 200), () {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: Duration(milliseconds: fast ? 150 : 380),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _clearChat() async {
    await chat.clearSession(_sessionId);
    for (final message in _messages) {
      message.dispose();
    }
    for (final controller in _messageAnimations.values) {
      controller.dispose();
    }
    setState(() {
      _messages.clear();
      _messageAnimations.clear();
      _remainingSuggestions = List<String>.from(kquestions);
    });
    _headerAnimationController.forward(from: 0);
  }

  void _onLongPressMessage(ChatMessageView message) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => MessageOptionsSheet(
        message: Message(
          id: message.id,
          text: message.text,
          isBot: message.isBot,
          timestamp: message.timestamp,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context);

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: true,
      appBar: _buildAppBar(cs, tt, l),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 1000),
                  curve: Curves.easeInOut,
                  child: _messages.isEmpty
                      ? SlideTransition(
                          position: _headerSlide,
                          child: ChatEmptyState(
                            fade: _headerFade,
                            title: l.chatEmptyTitle,
                            subtitle: l.chatEmptySubtitle,
                            greeting: l.chatGreeting,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                Expanded(
                  child: NotificationListener<ScrollUpdateNotification>(
                    onNotification: (notification) {
                      _checkNearBottom();
                      return false;
                    },
                    child: ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        kToolbarHeight + 56,
                        16,
                        92,
                      ),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        return AnimatedChatBubble(
                          key: ValueKey(message.id),
                          message: message,
                          entranceAnim: _messageAnimations[message.id],
                          onLongPress: () => _onLongPressMessage(message),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: MediaQuery.of(context).padding.bottom + 4,
              child: _buildInputArea(cs, tt, l),
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    ColorScheme cs,
    TextTheme tt,
    AppLocalizations l,
  ) {
    return FrostedAppBar(
      leading: IconButton(
        icon: SvgPicture.asset(
          AppIcons.back,
          width: 36,
          height: 36,
          colorFilter: ColorFilter.mode(cs.primary, BlendMode.srcIn),
        ),
        onPressed: () {
          FocusScope.of(context).unfocus();
          Navigator.of(context).pop();
        },
      ),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: l.chatGreeting,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [cs.primary, cs.tertiary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: ChatIcons.icon(
                  ChatIcons.chatBubble,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l.chatBotName,
                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: _isProcessingNotifier,
                builder: (_, processing, _) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    processing ? l.chatBotThinking : l.chatBotSubtitle,
                    key: ValueKey(processing),
                    style: tt.labelSmall?.copyWith(
                      color: processing ? cs.primary : cs.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: l.chatClearConversation,
          icon: ChatIcons.icon(ChatIcons.restart, size: 22, color: cs.primary),
          onPressed: _messages.isEmpty ? null : _clearChat,
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildInputArea(ColorScheme cs, TextTheme tt, AppLocalizations l) {
    return Column(
      spacing: 32,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
          child: _remainingSuggestions.isNotEmpty && _messages.isEmpty
              ? SuggestionChips(
                  key: ValueKey(_remainingSuggestions.length),
                  questions: _remainingSuggestions,
                  onSelected: (question) {
                    if (_isProcessingNotifier.value) return;
                    setState(() => _remainingSuggestions.remove(question));
                    _handleSend(question);
                  },
                )
              : const SizedBox.shrink(),
        ),
        ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(24)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: cs.surface.withValues(alpha: 0.82),
                border: Border(
                  top: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.7),
                  ),
                  left: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.7),
                  ),
                  right: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: ValueListenableBuilder<bool>(
                  valueListenable: _isProcessingNotifier,
                  builder: (_, processing, _) => Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: ChatInputField(
                          controller: _textController,
                          focusNode: _focusNode,
                          enabled: !processing,
                          onSubmitted: _handleSend,
                          hint: processing
                              ? l.chatInputHintThinking
                              : l.chatInputHint,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ChatSendButton(
                        isProcessing: processing,
                        onPressed: () => _handleSend(_textController.text),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
