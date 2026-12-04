import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/features/investments/domain/instrument.dart';
import 'package:tarlan_bank/features/investments/domain/portfolio.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/asset_sheet.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/change_badge.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/invest_format.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/invest_ui.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/price_chart.dart';
import 'package:tarlan_bank/features/investments/providers/investments_providers.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

/// Home-screen investments widget. Two states, one source of truth
/// ([investmentsProvider], the same data the Investments screen shows):
///
/// * no account: a promo with an "Open account" button;
/// * account: the live portfolio, compact (M) or with a chart (L). The size is
///   toggled in place and remembered.
///
/// Any tap sends the user to the Investments screen through [onOpen].
class InvestmentsHomeWidget extends ConsumerWidget {
  const InvestmentsHomeWidget({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(investmentsProvider);
    return AnimatedSize(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: async.when(
        data: (s) => s.stats == null
            ? _Promo(snapshot: s, onOpen: onOpen)
            : _Live(snapshot: s, stats: s.stats!, onOpen: onOpen),
        loading: () => const InvestGlassCard(
          child: SizedBox(
            height: 96,
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
        error: (_, _) => _Promo(snapshot: null, onOpen: onOpen),
      ),
    );
  }
}

class _Promo extends StatelessWidget {
  const _Promo({required this.snapshot, required this.onOpen});

  final InvestmentsSnapshot? snapshot;
  final VoidCallback onOpen;

  static const _fallback = [1.0, 1.1, 1.05, 1.22, 1.15, 1.34, 1.3, 1.46];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final first = snapshot?.instruments.firstOrNull;
    return InvestGlassCard(
      glow: theme.colorScheme.primary,
      onTap: onOpen,
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(
                  l.investments,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                Text(
                  l.investPromoSubtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                FilledButton(
                  onPressed: onOpen,
                  child: Text(l.investOpenAccount),
                ),
              ],
            ),
          ),
          Sparkline(
            values: first?.series(InvestPeriod.month) ?? _fallback,
            color: theme.colorScheme.primary,
            width: 96,
            height: 72,
          ),
        ],
      ),
    );
  }
}

class _Live extends ConsumerStatefulWidget {
  const _Live({
    required this.snapshot,
    required this.stats,
    required this.onOpen,
  });

  final InvestmentsSnapshot snapshot;
  final PortfolioStats stats;
  final VoidCallback onOpen;

  @override
  ConsumerState<_Live> createState() => _LiveState();
}

class _LiveState extends ConsumerState<_Live> {
  InvestPeriod _period = InvestPeriod.month;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final stats = widget.stats;
    final large = ref.watch(investWidgetSizeProvider) == InvestWidgetSize.large;
    final hidden = ref.watch(investBalanceHiddenProvider);
    final dayColor = changeColor(context, stats.dayPct);
    final period = large ? _period : InvestPeriod.week;
    final series = widget.snapshot.valueSeries(period);
    final seriesColor = changeColor(context, series.last - series.first);
    final muted = theme.colorScheme.onSurface;

    Widget iconButton(IconData icon, String tip, VoidCallback onTap) =>
        IconButton(
          tooltip: tip,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          onPressed: onTap,
          icon: Icon(icon, size: 18, color: muted),
        );

    return InvestGlassCard(
      glow: dayColor,
      onTap: widget.onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.investments,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ),
              ChangeBadge(pct: stats.dayPct, semanticsSuffix: l.investToday),
              iconButton(
                hidden
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                hidden ? l.investShowBalance : l.investHideBalance,
                () => ref.read(investBalanceHiddenProvider.notifier).toggle(),
              ),
              iconButton(
                large ? Icons.unfold_less : Icons.unfold_more,
                large ? l.investCollapse : l.investExpand,
                () => ref
                    .read(investWidgetSizeProvider.notifier)
                    .set(
                      large ? InvestWidgetSize.medium : InvestWidgetSize.large,
                    ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fmtMoney(stats.valueKzt, 'KZT', locale, hidden: hidden),
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '${fmtMoney(stats.dayKzt, 'KZT', locale, signed: true, hidden: hidden)} ${l.investToday}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: dayColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (!large)
                Sparkline(
                  values: series,
                  color: seriesColor,
                  width: 104,
                  height: 44,
                ),
            ],
          ),
          if (!large)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final h in stats.holdings.take(3))
                  _TickerChip(instrument: h.instrument),
              ],
            )
          else ...[
            PriceChart(
              values: series,
              color: seriesColor,
              height: 120,
              interactive: false,
              liveDot: true,
            ),
            Align(
              child: PeriodSwitch(
                period: _period,
                onChanged: (p) => setState(() => _period = p),
              ),
            ),
            for (final h in stats.holdings.take(3))
              AssetRow(
                instrument: h.instrument,
                period: _period,
                onTap: () => showAssetSheet(context, h.instrument.ticker),
              ),
          ],
        ],
      ),
    );
  }
}

/// `KSPI ▲ +2,10%` for today's move of one holding.
class _TickerChip extends StatelessWidget {
  const _TickerChip({required this.instrument});

  final Instrument instrument;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    final pct = instrument.dayChangePct;
    final color = changeColor(context, pct);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        '${instrument.ticker} ${pct > 0 ? '\u25B2' : (pct < 0 ? '\u25BC' : '')} ${fmtPct(pct, locale)}',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
