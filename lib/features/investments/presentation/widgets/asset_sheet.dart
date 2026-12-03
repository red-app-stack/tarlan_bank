import 'dart:ui' show FontFeature;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/features/investments/domain/instrument.dart';
import 'package:tarlan_bank/features/investments/providers/investments_providers.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/change_badge.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/invest_format.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/invest_ui.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/price_chart.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

Future<void> showAssetSheet(BuildContext context, String ticker) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AssetSheet(ticker: ticker),
    );

/// Asset card: live price, chart with scrubbing, and the user's position.
class AssetSheet extends ConsumerStatefulWidget {
  const AssetSheet({super.key, required this.ticker});

  final String ticker;

  @override
  ConsumerState<AssetSheet> createState() => _AssetSheetState();
}

class _AssetSheetState extends ConsumerState<AssetSheet> {
  InvestPeriod _period = InvestPeriod.month;
  int? _scrub;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final snapshot = ref.watch(investmentsProvider).value;
    final asset = snapshot?.find(widget.ticker);
    if (asset == null) return const SizedBox.shrink();

    final series = asset.series(_period);
    final shown = _scrub == null ? series.last : series[_scrub!];
    final change = series.first == 0
        ? 0.0
        : (shown - series.first) / series.first * 100;
    final color = changeColor(context, series.last - series.first);
    final hidden = ref.watch(investBalanceHiddenProvider);

    final position = snapshot?.portfolio?.positions
        .where((p) => p.ticker == asset.ticker)
        .firstOrNull;

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                spacing: 12,
                children: [
                  TickerAvatar(asset.ticker, size: 44),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          asset.ticker,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          asset.name,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (snapshot?.isDemo ?? false) const DemoChip(),
                ],
              ),
              Text(
                fmtMoney((shown * 100).round(), asset.currency, locale),
                style: theme.textTheme.displayMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Row(
                spacing: 8,
                children: [
                  ChangeBadge(
                    pct: change,
                    semanticsSuffix: l.periodLabel(_period),
                  ),
                  Text(
                    l.periodLabel(_period),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              PriceChart(
                values: series,
                color: color,
                height: 200,
                liveDot: true,
                onScrub: (i) => setState(() => _scrub = i),
              ),
              Align(
                child: PeriodSwitch(
                  period: _period,
                  onChanged: (p) => setState(() {
                    _period = p;
                    _scrub = null;
                  }),
                ),
              ),
              const Divider(height: 8),
              row(l.investExchange, asset.exchange),
              row(l.investType, l.typeLabel(asset.type)),
              if (position != null) ...[
                const SizedBox(height: 4),
                Text(
                  l.investYourPosition,
                  style: theme.textTheme.titleMedium,
                ),
                row(l.investQuantity, '${position.qty} ${l.investUnitShort}'),
                row(
                  l.investAvgPrice,
                  fmtMoney(position.avgCostMinor, asset.currency, locale),
                ),
                row(
                  l.investResult,
                  fmtMoney(
                    (asset.priceMinor - position.avgCostMinor) * position.qty,
                    asset.currency,
                    locale,
                    signed: true,
                    hidden: hidden,
                  ),
                ),
              ],
              Text(l.investDisclaimer, style: theme.textTheme.labelSmall),
            ],
          ),
        ),
      ),
    );
  }
}
