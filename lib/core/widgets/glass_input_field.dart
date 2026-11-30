import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';

/// A text field that owns its glass surface.
///
/// `liquid_glass_easy` has no built-in input widget — only the lens primitives.
/// This is the project's shared seam: the same capsule recipe as ShellTopBar's
/// search field, usable anywhere a field must sit on liquid glass.
class GlassInputField extends StatelessWidget {
  const GlassInputField({
    super.key,
    required this.controller,
    required this.hint,
    this.focusNode,
    this.enabled = true,
    this.maxLines = 1,
    this.textInputAction,
    this.onSubmitted,
    this.onTap,
  });

  final TextEditingController controller;
  final String hint;
  final FocusNode? focusNode;
  final bool enabled;
  final int maxLines;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;

  static const double height = 40;
  static const _shape = LiquidGlassShape.continuousRoundedRectangle(
    cornerRadius: 40,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return LiquidGlassLens(
      style: themedGlassStyle(theme, shape: _shape),
      child: SizedBox(
        height: height,
        child: Center(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            maxLines: maxLines,
            minLines: 1,
            textAlignVertical: TextAlignVertical.center,
            textInputAction: textInputAction,
            onSubmitted: onSubmitted,
            onTap: onTap,
            style: theme.textTheme.bodyMedium,
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              filled: true,
              fillColor: Colors.transparent,
              hintText: hint,
              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          ),
        ),
      ),
    );
  }
}
