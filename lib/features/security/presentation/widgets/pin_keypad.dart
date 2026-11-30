import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/widgets/app_icons.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxAvailableHeight = constraints.maxHeight;
        final double maxAvailableWidth = constraints.maxWidth;

        const int crossAxisCount = 3;
        const int mainAxisCount = 4;
        const double spacing = 12.0;

        final double totalSpacingHeight = (mainAxisCount - 1) * spacing;
        final double buttonHeight =
            (maxAvailableHeight - totalSpacingHeight) / mainAxisCount;

        final double desiredButtonWidth = buttonHeight;
        final double requiredTotalWidth =
            (crossAxisCount * desiredButtonWidth) +
            ((crossAxisCount - 1) * spacing);
        if (requiredTotalWidth > maxAvailableWidth) {
          final double totalSpacingWidth = (crossAxisCount - 1) * spacing;
          final double buttonWidth =
              (maxAvailableWidth - totalSpacingWidth) / crossAxisCount;
          final double effectiveAspectRatio = buttonWidth / buttonWidth;
          final double effectiveHeight =
              (mainAxisCount * buttonWidth) + totalSpacingHeight;

          return SizedBox(
            width: maxAvailableWidth,
            height: effectiveHeight,
            child: GridView.count(
              childAspectRatio: effectiveAspectRatio,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
              children: _keys(theme),
            ),
          );
        }

        return SizedBox(
          width: requiredTotalWidth.clamp(50, 275),
          height: maxAvailableHeight,
          child: GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: 1.0,
            children: _keys(theme),
          ),
        );
      },
    );
  }

  List<Widget> _keys(ThemeData theme) => [
    for (var i = 1; i <= 9; i++) _key(i.toString(), theme),
    _biometricKey(theme),
    _key('0', theme),
    _deleteKey(theme),
  ];

  Widget _key(String value, ThemeData theme) {
    final borderRadius = BorderRadius.circular(100);
    return Container(
      decoration: BoxDecoration(
        color: locked
            ? theme.colorScheme.surfaceContainerHighest
            : theme.colorScheme.surfaceContainer,
        borderRadius: borderRadius,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: borderRadius,
          splashFactory: InkRipple.splashFactory,
          splashColor: theme.colorScheme.primary.withValues(alpha: 0.08),
          highlightColor: theme.colorScheme.primary.withValues(alpha: 0.04),
          onTap: locked ? null : () => onDigit(value),
          child: Center(
            child: Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: locked
                    ? theme.colorScheme.onSurface.withValues(alpha: 0.38)
                    : theme.colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _biometricKey(ThemeData theme) {
    if (locked || !showBiometric) return const SizedBox();
    final borderRadius = BorderRadius.circular(100);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: borderRadius,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: borderRadius,
          splashFactory: InkRipple.splashFactory,
          splashColor: theme.colorScheme.primary.withValues(alpha: 0.08),
          highlightColor: theme.colorScheme.primary.withValues(alpha: 0.04),
          onTap: onBiometric,
          child: const Center(
            child: Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.fingerprint_rounded, size: 48),
            ),
          ),
        ),
      ),
    );
  }

  Widget _deleteKey(ThemeData theme) {
    final borderRadius = BorderRadius.circular(100);
    return Container(
      decoration: BoxDecoration(
        color: locked
            ? theme.colorScheme.surfaceContainerHighest
            : theme.colorScheme.surfaceContainer,
        borderRadius: borderRadius,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: borderRadius,
          splashFactory: InkRipple.splashFactory,
          splashColor: theme.colorScheme.primary.withValues(alpha: 0.08),
          highlightColor: theme.colorScheme.primary.withValues(alpha: 0.04),
          onTap: locked ? null : onDelete,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: SvgPicture.asset(
                AppIcons.clear,
                width: 32,
                height: 32,
                colorFilter: ColorFilter.mode(
                  locked
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.38)
                      : theme.colorScheme.primary,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
