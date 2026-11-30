import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/widgets/app_icons.dart';

class ChatIcons {
  static const String chatbot = AppIcons.aiAgent;
  static const String chatBubble = AppIcons.chatBubble;
  static const String send = AppIcons.chatSend;
  static const String restart = AppIcons.chatRestart;
  static const String delete = AppIcons.chatDelete;

  static Widget icon(String path, {double size = 24, Color? color, Key? key}) {
    return SvgPicture.asset(
      path,
      key: key,
      width: size,
      height: size,
      colorFilter: color != null
          ? ColorFilter.mode(color, BlendMode.srcIn)
          : null,
    );
  }
}
