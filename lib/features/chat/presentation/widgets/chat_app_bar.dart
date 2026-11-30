import 'dart:ui';

import 'package:flutter_svg/svg.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassFlex, LiquidGlassLens, LiquidGlassShape, LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart' show LiquidPress;
import 'package:tarlan_bank/features/chat/presentation/widgets/chat_icons.dart';

/// Chat title bar using the exact shell chrome recipe: blurred status strip,
/// one 88pt glass capsule, a 40pt flexing back control and a flexing clear
/// control. Keeping it separate lets the screen stay about chat state only.
class ChatAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ChatAppBar({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isProcessing,
    required this.canClear,
    required this.backTooltip,
    required this.clearTooltip,
    required this.onBack,
    required this.onClear,
  });

  final String title;
  final String subtitle;
  final bool isProcessing;
  final bool canClear;
  final String backTooltip;
  final String clearTooltip;
  final VoidCallback onBack;
  final VoidCallback onClear;

  static const _shape = LiquidGlassShape.continuousRoundedRectangle(
    cornerRadius: 40,
  );

  @override
  Size get preferredSize => const Size.fromHeight(88);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tt = theme.textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
            child: ColoredBox(
              color: cs.surface.withValues(alpha: .5),
              child: SizedBox(
                height: MediaQuery.paddingOf(context).top,
                width: double.infinity,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: LiquidGlassLens(
            style: themedGlassStyle(theme, shape: _shape),
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: SizedBox(
                height: 40,
                child: Row(
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: Tooltip(
                        message: backTooltip,
                        child: LiquidPress(
                          semanticLabel: backTooltip,
                          onTap: onBack,
                          child: Center(
                            child: SvgPicture.asset(
                              AppIcons.back,
                              width: 24,
                              height: 24,
                              colorFilter: ColorFilter.mode(
                                cs.primary,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tt.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tt.labelSmall?.copyWith(
                              color: cs.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: LiquidGlassLens(
                        style: themedGlassStyle(
                          theme,
                          shape: const LiquidGlassShape.roundedRectangle(
                            cornerRadius: 20,
                          ),
                          accent: cs.secondaryContainer,
                        ),
                        touch: const LiquidGlassTouch.flexing(
                          LiquidGlassFlex(),
                        ),
                        child: Tooltip(
                          message: clearTooltip,
                          child: LiquidPress(
                            semanticLabel: clearTooltip,
                            onTap: canClear ? onClear : () {},
                            child: Center(
                              child: ChatIcons.icon(
                                ChatIcons.delete,
                                size: 20,
                                color: canClear
                                    ? cs.primary
                                    : cs.onSurfaceVariant.withValues(
                                        alpha: 0.4,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
