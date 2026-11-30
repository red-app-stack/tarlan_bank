import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// Frosted panel (backdrop blur). [floating] = free-standing rounded card;
/// otherwise only the bottom corners are rounded (docked to the top edge).
class FaceGlassPanel extends StatelessWidget {
  const FaceGlassPanel({super.key, required this.child, this.floating = true});

  final Widget child;
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: floating
          ? const BorderRadius.all(Radius.circular(24))
          : const BorderRadius.only(
              bottomLeft: Radius.circular(24),
              bottomRight: Radius.circular(24),
            ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              cs.primary.withValues(alpha: 0.04),
              cs.surface.withValues(alpha: .35),
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: cs.outlineVariant.withValues(alpha: 0.25),
            ),
          ),
          child: Padding(
            padding: floating
                ? const EdgeInsets.all(20)
                : const EdgeInsets.fromLTRB(20, 4, 8, 8),
            child: child,
          ),
        ),
      ),
    );
  }
}
