import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/widgets/glass_pill_button.dart';

/// App-wide section header: title on the left, glass pill action on the right.
/// The icon sits to the right of the label and is 12px across this family.
/// The action is a copy of GlassWidgetGrid's edit button, so the two are
/// indistinguishable (content-sized pill, same radius, touch, label and tint).
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.buttonLabel,
    this.buttonIcon,
    this.onPressed,
    this.iconSize = 12,
    this.buttonHeight = 32,
  });

  final String title;
  final String? buttonLabel;
  final String? buttonIcon;
  final VoidCallback? onPressed;
  final double iconSize;
  final double buttonHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle = (theme.textTheme.bodyMedium ?? const TextStyle())
        .copyWith(
          fontSize: 12,
          height: 16 / 12,
          color: theme.colorScheme.onSurface,
        );

    final label = buttonLabel;
    final icon = buttonIcon;
    final action = onPressed;
    final children = <Widget>[Expanded(child: Text(title, style: titleStyle))];
    if (label != null && icon != null && action != null) {
      // Shared with GlassWidgetGrid's edit button: same lens, touch, label
      // and tint, with a finite width measured from the label.
      children.add(
        GlassPillButton(
          label: label,
          iconPath: icon,
          onTap: action,
          height: buttonHeight,
          iconSize: iconSize,
        ),
      );
    }

    return Row(spacing: 10, children: children);
  }
}
