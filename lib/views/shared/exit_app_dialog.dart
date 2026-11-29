import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassShape, LiquidGlassLens;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/generated/app_localizations.dart';
import 'package:tarlan_bank/utils/themes/glass_settings.dart';
import 'package:tarlan_bank/views/shared/liquid_motion.dart';

/// Asks before leaving the app. Returns `true` only when the user taps Exit.
Future<bool?> showExitAppDialog(BuildContext context) => showLiquidDialog<bool>(
  context: context,
  barrierLabel: AppLocalizations.of(context).exitAppTitle,
  builder: (context) => const _ExitAppDialog(),
);

class _ExitAppDialog extends StatelessWidget {
  const _ExitAppDialog();

  static const _panelShape = LiquidGlassShape.squircle(cornerRadius: 30);
  static const _buttonShape = LiquidGlassShape.continuousRoundedRectangle(
    cornerRadius: 24,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);

    Widget button({
      required String label,
      required Color accent,
      required Color foreground,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: SizedBox(
          height: 48,
          child: LiquidPress(
            onTap: onTap,
            semanticLabel: label,
            child: LiquidGlassLens(
              style: themedGlassStyle(
                theme,
                shape: _buttonShape,
                accent: accent,
                blur: 0,
                refractionIndex: capsuleGlassRefractionIndex,
                refractionWidth: capsuleGlassRefractionWidth,
              ),
              child: Center(
                child: Text(
                  label,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Align(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: LiquidGlassLens(
            style: themedGlassStyle(theme, shape: _panelShape),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l.exitAppTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l.exitAppMessage,
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    spacing: 12,
                    children: [
                      button(
                        label: l.cancel,
                        accent: theme.colorScheme.primaryContainer,
                        foreground: theme.colorScheme.onPrimaryContainer,
                        onTap: () => Navigator.of(context).pop(false),
                      ),
                      button(
                        label: l.exitAppConfirm,
                        accent: theme.colorScheme.error,
                        foreground: theme.colorScheme.onError,
                        onTap: () => Navigator.of(context).pop(true),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
