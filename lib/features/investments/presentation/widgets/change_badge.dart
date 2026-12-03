import 'dart:ui' show FontFeature;

import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/theme_extension.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/invest_format.dart';

/// Colour of a market change, taken from the theme's [Extra] palette.
Color changeColor(BuildContext context, double change) {
  final theme = Theme.of(context);
  return theme.extension<Extra>()!.marketColor(
    change,
    neutral: theme.colorScheme.onSurfaceVariant,
  );
}

/// `▲ +2,10%` pill. The sign and arrow always accompany the colour.
class ChangeBadge extends StatelessWidget {
  const ChangeBadge({super.key, required this.pct, this.semanticsSuffix = ''});

  final double pct;
  final String semanticsSuffix;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final neutral = pct.abs() < 0.005;
    final color = changeColor(context, neutral ? 0 : pct);
    final arrow = neutral ? '' : (pct > 0 ? '\u25B2 ' : '\u25BC ');
    final text = '$arrow${fmtPct(neutral ? 0 : pct, locale)}';
    return Semantics(
      label: '$text $semanticsSuffix',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 12,
            height: 1.2,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
