import 'dart:ui' show FontFeature;

import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';
import 'package:tarlan_bank/features/investments/domain/instrument.dart';
import 'package:tarlan_bank/features/investments/domain/portfolio.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/change_badge.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/invest_format.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/price_chart.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

extension InvestPeriodL10n on AppLocalizations {
  String periodShort(InvestPeriod p) => switch (p) {
    InvestPeriod.week => investPeriodWeek,
    InvestPeriod.month => investPeriodMonth,
    InvestPeriod.quarter => investPeriodQuarter,
  };

  /// "past week", "past month": every percentage is labelled with its period.
  String periodLabel(InvestPeriod p) => switch (p) {
    InvestPeriod.week => investLabelWeek,
    InvestPeriod.month => investLabelMonth,
    InvestPeriod.quarter => investLabelQuarter,
  };

  String typeLabel(InstrumentType t) => switch (t) {
    InstrumentType.stock => investTypeStock,
    InstrumentType.etf => investTypeEtf,
    InstrumentType.bond => investTypeBond,
  };
}

/// Liquid-glass card used by every investments surface. [glow] adds the
/// under-glass light along the bottom edge (green / red by sign of change).
/// One lens per card, never per row: lists live inside a single card.
class InvestGlassCard extends StatelessWidget {
  const InvestGlassCard({
    super.key,
    required this.child,
    this.glow,
    this.radius = 28,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final Color? glow;
  final double radius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderRadius = BorderRadius.circular(radius);
    Widget content = Padding(padding: padding, child: child);
    final g = glow;
    if (g != null) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, 1.3),
            radius: 1.0,
            colors: [g.withValues(alpha: 0.22), g.withValues(alpha: 0)],
          ),
        ),
        child: content,
      );
    }
    if (onTap != null) {
      content = InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: content,
      );
    }
    // Material inside the clip so ink splashes draw above the glow.
    content = ClipRRect(
      borderRadius: borderRadius,
      child: Material(color: Colors.transparent, child: content),
    );
    return SizedBox(
      width: double.infinity,
      child: LiquidGlassLens(
        style: themedGlassStyle(
          theme,
          shape: LiquidGlassShape.squircle(cornerRadius: radius),
          blur: scrollGlassBlur,
        ),
        child: content,
      ),
    );
  }
}

/// Monogram on a coloured circle (no company logos, see the plan §7.1).
class TickerAvatar extends StatelessWidget {
  const TickerAvatar(this.ticker, {super.key, this.size = 40});

  final String ticker;
  final double size;

  @override
  Widget build(BuildContext context) {
    var hash = 0;
    for (final c in ticker.codeUnits) {
      hash = (hash * 31 + c) & 0xFFFF;
    }
    final color = HSLColor.fromAHSL(1, (hash % 360).toDouble(), 0.5, 0.42);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color.toColor(), shape: BoxShape.circle),
      child: Text(
        ticker.length > 2 ? ticker.substring(0, 2) : ticker,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.34,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Small "Demo · sample data" chip.
class DemoChip extends StatelessWidget {
  const DemoChip({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        AppLocalizations.of(context).investDemoBadge,
        style: theme.textTheme.labelSmall,
      ),
    );
  }
}

/// 1W / 1M / 3M glass switch.
class PeriodSwitch extends StatelessWidget {
  const PeriodSwitch({
    super.key,
    required this.period,
    required this.onChanged,
  });

  final InvestPeriod period;
  final ValueChanged<InvestPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const periods = InvestPeriod.values;
    return SizedBox(
      width: 180,
      child: GlassSwitch(
        labels: [for (final p in periods) l.periodShort(p)],
        semanticLabels: [for (final p in periods) l.periodLabel(p)],
        index: periods.indexOf(period),
        onChanged: (i) => onChanged(periods[i]),
        height: 40,
        inset: 4,
      ),
    );
  }
}

/// Glass bar + sliding capsule, built like the shell's GlassSelectionBar. The
/// two lenses are siblings in an unclipped Stack, so the capsule is not clipped
/// by the bar glass.
class GlassSwitch extends StatelessWidget {
  const GlassSwitch({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    required this.height,
    required this.inset,
    this.semanticLabels,
  });

  final List<String> labels;
  final List<String>? semanticLabels;
  final int index;
  final ValueChanged<int> onChanged;
  final double height;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth / labels.length;
        return SizedBox(
          width: double.infinity,
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: LiquidGlassLens(
                  style: themedGlassStyle(
                    theme,
                    shape: LiquidGlassShape.continuousRoundedRectangle(
                      cornerRadius: height,
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 340),
                curve: Curves.easeOutBack,
                left: index * itemWidth + inset,
                top: inset,
                bottom: inset,
                width: itemWidth - inset * 2,
                child: LiquidGlassLens(
                  style: themedGlassStyle(
                    theme,
                    shape: LiquidGlassShape.continuousRoundedRectangle(
                      cornerRadius: (height - inset * 2) / 2,
                    ),
                    accent: theme.colorScheme.primaryContainer,
                    blur: 0,
                    refractionIndex: capsuleGlassRefractionIndex,
                    refractionWidth: capsuleGlassRefractionWidth,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    SizedBox(
                      width: itemWidth,
                      height: height,
                      child: _item(theme, i),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _item(ThemeData theme, int i) {
    return Semantics(
      selected: i == index,
      child: LiquidPress(
        semanticLabel: semanticLabels?[i] ?? labels[i],
        onTap: () => onChanged(i),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: theme.textTheme.labelLarge!.copyWith(
                color: i == index
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.bold,
              ),
              child: Text(
                labels[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _tabular = [FontFeature.tabularFigures()];

/// Market list row: monogram, ticker + name, sparkline, price, change pill.
/// Sparkline and pill always cover the same [period].
class AssetRow extends StatelessWidget {
  const AssetRow({
    super.key,
    required this.instrument,
    required this.period,
    required this.onTap,
  });

  final Instrument instrument;
  final InvestPeriod period;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final change = instrument.periodChangePct(period);
    final color = changeColor(context, change);
    final wide = MediaQuery.textScalerOf(context).scale(1) <= 1.5;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          spacing: 12,
          children: [
            TickerAvatar(instrument.ticker),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    instrument.ticker,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    instrument.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (wide)
              Sparkline(values: instrument.series(period), color: color),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 4,
              children: [
                Text(
                  fmtMoney(instrument.priceMinor, instrument.currency, locale),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFeatures: _tabular,
                  ),
                ),
                ChangeBadge(
                  pct: change,
                  semanticsSuffix: l.periodLabel(period),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Portfolio position row: quantity, value in tenge, result since purchase.
class HoldingRow extends StatelessWidget {
  const HoldingRow({
    super.key,
    required this.holding,
    required this.hidden,
    required this.onTap,
  });

  final Holding holding;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final i = holding.instrument;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          spacing: 12,
          children: [
            TickerAvatar(i.ticker),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    i.ticker,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${holding.qty} ${l.investUnitShort} \u00B7 ${i.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 4,
              children: [
                Text(
                  fmtMoney(holding.valueKzt, 'KZT', locale, hidden: hidden),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFeatures: _tabular,
                  ),
                ),
                ChangeBadge(
                  pct: holding.pnlPct,
                  semanticsSuffix: l.investAllTime,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
