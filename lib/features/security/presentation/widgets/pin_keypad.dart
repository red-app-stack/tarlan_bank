import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/glass_icon_button.dart';

class PinKeypad extends StatelessWidget {
  final bool locked;
  final bool showBiometric;
  final ValueChanged<String> onDigit;
  final VoidCallback onDelete;
  final VoidCallback onBiometric;

  const PinKeypad({
    super.key,
    required this.locked,
    required this.showBiometric,
    required this.onDigit,
    required this.onDelete,
    required this.onBiometric,
  });

  static const double _buttonSize = 64;
  static const double _spacing = 16;
  static const double _sidePadding = 32;
  static const int _columns = 3;
  static const int _rows = 4;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        // Width available for buttons after the inner side padding.
        final innerWidth = constraints.maxWidth - 2 * _sidePadding;
        final fitByWidth = (innerWidth - (_columns - 1) * _spacing) / _columns;

        // 64 normally; only shrinks on very narrow screens.
        var size = math.min(_buttonSize, math.max(0.0, fitByWidth));

        // Safety net for landscape, where the parent gives a bounded height.
        if (constraints.hasBoundedHeight) {
          final fitByHeight =
              (constraints.maxHeight - (_rows - 1) * _spacing) / _rows;
          size = math.min(size, math.max(0.0, fitByHeight));
        }

        final keys = _keys(theme, size);

        // The padding lives inside the widget so glass movement animations
        // have room and never touch the screen edges.
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: _sidePadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: _spacing,
            children: [
              for (var r = 0; r < _rows; r++)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: _spacing,
                  children: keys.sublist(r * _columns, (r + 1) * _columns),
                ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _keys(ThemeData theme, double size) => [
    for (var i = 1; i <= 9; i++) _digitKey(i.toString(), size),
    showBiometric && !locked
        ? _iconKey(theme, size, AppIcons.fingerprint, onBiometric)
        : SizedBox.square(dimension: size),
    _digitKey('0', size),
    _iconKey(theme, size, AppIcons.clear, locked ? null : onDelete),
  ];
  Widget _digitKey(String value, double size) {
    return GlassIconButton(
      label: value,
      size: size,
      showBackground: true,
      switchColors: true,
      onTap: locked ? null : () => onDigit(value),
    );
  }

  Widget _iconKey(
    ThemeData theme,
    double size,
    String asset,
    VoidCallback? onTap,
  ) {
    return GlassIconButton(
      iconPath: asset,
      iconSize: size * 0.6,
      iconColor: theme.colorScheme.primary, // dims itself when onTap is null
      size: size,
      showBackground: false,
      onTap: onTap,
    );
  }
}
