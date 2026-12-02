import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassFlex, LiquidGlassShape, LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';

const double _barHeight = 56;
const double _buttonHeight = 40;
const double _verticalMargin = 8;

const LiquidGlassShape _barShape = LiquidGlassShape.continuousRoundedRectangle(
  cornerRadius: _barHeight,
);

const LiquidGlassShape _capsuleShape =
    LiquidGlassShape.continuousRoundedRectangle(
      cornerRadius: _buttonHeight / 2,
    );

/// Glass app bar for the QR screen: scan / create, with the same floating
/// glass capsule as the bottom nav.
class QrModeSwitch extends StatelessWidget implements PreferredSizeWidget {
  const QrModeSwitch({
    super.key,
    required this.isScanning,
    required this.onChanged,
    required this.scanLabel,
    required this.createLabel,
  });

  final bool isScanning;
  final ValueChanged<bool> onChanged;
  final String scanLabel;
  final String createLabel;

  @override
  Size get preferredSize => const Size.fromHeight(40 + 24 + 8 + 16);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = isScanning ? 0 : 1;
    final labels = [scanLabel, createLabel];

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: LiquidSelectionBar(
          selected: selected,
          count: labels.length,
          height: _barHeight,
          inset: (_barHeight - _buttonHeight) / 2,
          barStyle: themedGlassStyle(theme, shape: _barShape),
          capsuleStyle: themedGlassStyle(
            theme,
            shape: _capsuleShape,
            accent: theme.colorScheme.primaryContainer,
            blur: 0,
            refractionIndex: capsuleGlassRefractionIndex,
            refractionWidth: capsuleGlassRefractionWidth,
          ),
          touch: const LiquidGlassTouch.flexing(LiquidGlassFlex.subtle()),
          itemBuilder: (context, index) => _item(
            theme,
            label: labels[index],
            isSelected: index == selected,
            onTap: () => onChanged(index == 0),
          ),
        ),
      ),
    );
  }

  Widget _item(
    ThemeData theme, {
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      selected: isSelected,
      child: LiquidPress(
        semanticLabel: label,
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: theme.textTheme.labelLarge!.copyWith(
                // TODO: decide what color should the unselected one be. same as selected?
                color: isSelected
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.bold,
              ),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
      ),
    );
  }
}
