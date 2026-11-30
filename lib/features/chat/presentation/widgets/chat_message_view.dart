import 'package:flutter/foundation.dart';

import 'package:material_ui/material_ui.dart';

/// Streaming-aware message view model (ValueNotifier for fine-grained rebuilds).
class ChatMessageView {
  final String id;
  final bool isBot;
  final DateTime timestamp;
  final ValueNotifier<String> textNotifier;
  final ValueNotifier<bool> isStreamingNotifier;

  ChatMessageView({
    required this.id,
    required this.isBot,
    required String text,
    bool isStreaming = false,
    required this.timestamp,
  }) : textNotifier = ValueNotifier(text),
       isStreamingNotifier = ValueNotifier(isStreaming);

  String get text => textNotifier.value;
  set text(String value) => textNotifier.value = value;

  bool get isStreaming => isStreamingNotifier.value;
  set isStreaming(bool value) => isStreamingNotifier.value = value;

  void dispose() {
    textNotifier.dispose();
    isStreamingNotifier.dispose();
  }
}
