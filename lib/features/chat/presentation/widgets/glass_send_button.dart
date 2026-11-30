import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassFlex, LiquidGlassLens, LiquidGlassShape, LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart' show LiquidPress;
import 'package:tarlan_bank/features/chat/presentation/widgets/chat_icons.dart';

/// Send control with the same soft-body glass response as the shell bell.
class GlassSendButton extends StatelessWidget {
  const GlassSendButton({
    super.key,
    required this.isProcessing,
    required this.onPressed,
  });

  final bool isProcessing;
  final VoidCallback onPressed;

  static const double size = 40;
  static const _shape = LiquidGlassShape.continuousRoundedRectangle(
    cornerRadius: 40,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: LiquidGlassLens(
        style: themedGlassStyle(
          theme,
          shape: _shape,
          accent: cs.primaryContainer,
        ),
        touch: const LiquidGlassTouch.flexing(LiquidGlassFlex()),
        child: LiquidPress(
          semanticLabel: isProcessing ? 'Sending' : 'Send',
          onTap: isProcessing ? () {} : onPressed,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: isProcessing
                  ? SizedBox.square(
                      key: const ValueKey('loader'),
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: cs.onSurfaceVariant,
                      ),
                    )
                  : ChatIcons.icon(
                      ChatIcons.send,
                      key: const ValueKey('send'),
                      size: 20,
                      color: cs.primary,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
