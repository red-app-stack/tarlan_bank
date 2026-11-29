import 'dart:ui';

import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/utils/themes/glass_settings.dart';

/// Glass title bar for pages that live inside the shell but are not a branch
/// root. The shell's own bar is hidden for those paths; this one keeps the
/// same silhouette and blur strip, with the page title in the glass.
class GlassPageAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassPageAppBar({super.key, required this.title});

  final String title;

  static const _shape = LiquidGlassShape.continuousRoundedRectangle(
    cornerRadius: 40,
  );

  // Matches ShellTopBar: 40 control + 2*12 lens padding + 2*4 outer padding.
  @override
  Size get preferredSize => const Size.fromHeight(88);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
            child: ColoredBox(
              color: theme.colorScheme.surface.withValues(alpha: .5),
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SizedBox(
                height: 40,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
