import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';

Future<void> showQrDialog(
  BuildContext context, {
  required String data,
  String? title,
  String? subtitle,
}) {
  return showLiquidDialog<void>(
    context: context,
    barrierLabel: '',
    builder: (context) => _QrCard(data: data, title: title, subtitle: subtitle),
  );
}

class _QrCard extends StatelessWidget {
  const _QrCard({required this.data, this.title, this.subtitle});

  final String data;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: LiquidGlassLens(
            style: themedGlassStyle(
              theme,
              shape: const LiquidGlassShape.continuousRoundedRectangle(
                cornerRadius: 40,
              ),
              accent: cs.surface.withValues(alpha: 0.7),
              blur: 12,
            ),
            // Transparent: only gives the text a Material ancestor.
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20), // quiet zone
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              PrettyQrView.data(
                                data: data,
                                // High, so the centre logo doesn't break scanning.
                                errorCorrectLevel: QrErrorCorrectLevel.H,
                                decoration: PrettyQrDecoration(
                                  shape: PrettyQrCustomShape(
                                    PrettyQrSmoothSymbol(
                                      color: cs.tertiary,
                                      roundFactor: .5,
                                    ),
                                    finderPattern: PrettyQrSquaresSymbol(
                                      color: cs.tertiary,
                                      rounding: 0.2,
                                      unifiedFinderPattern: true,
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                width: 56, // Adjust to match your desired logo badge size
                                height: 56,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Padding(
                                  padding: const EdgeInsets.all(6), // Optional inset so the icon breathes inside the white circle
                                  child: Image.asset(
                                    'assets/images/app_icon.png',
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (title != null || subtitle != null)
                      const SizedBox(height: 16),
                    if (title != null)
                      Text(
                        title!,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: cs.onSurface,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    if (title != null || subtitle != null)
                      const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
