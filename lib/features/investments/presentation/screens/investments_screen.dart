import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/theme/theme_extension.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/glass_page_app_bar.dart';
import 'package:tarlan_bank/core/widgets/screen_padding.dart';
import 'package:tarlan_bank/features/investments/domain/instrument.dart';
import 'package:tarlan_bank/features/investments/domain/portfolio.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/asset_sheet.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/change_badge.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/invest_format.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/invest_ui.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/price_chart.dart';
import 'package:tarlan_bank/features/investments/providers/investments_providers.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

const _tabular = [FontFeature.tabularFigures()];

/// Investments: Overview, Market and Portfolio behind one segmented control.
/// Data comes from [investmentsProvider] (Firestore, sample data on failure).
class InvestmentsScreen extends ConsumerStatefulWidget {
  const InvestmentsScreen({super.key});

  @override
  ConsumerState<InvestmentsScreen> createState() => _InvestmentsScreenState();
}

class _InvestmentsScreenState extends ConsumerState<InvestmentsScreen> {
  int _tab = 0;
  InvestPeriod _heroPeriod = InvestPeriod.month;
  InvestPeriod _listPeriod = InvestPeriod.week;
  InstrumentType? _type;
  String _query = '';
  int? _scrub;
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  bool get _searchActive => _searchFocus.hasFocus || _query.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onSearchFocus);
  }

  void _onSearchFocus() => setState(() {});

  @override
  void dispose() {
    _searchFocus.removeListener(_onSearchFocus);
    _searchFocus.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(investmentsFeedProvider);
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final async = ref.watch(investmentsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          edgeOffset: MediaQuery.of(context).padding.top,
          onRefresh: _refresh,
          // No LiquidGlassBatch here: the switch capsules overlap their bars,
          // so they can't share a single read of the backdrop.
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context)
                .copyWith(overscroll: false),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Padding(
                padding: screenPadding.copyWith(top: 0),
                child: async.when(
                  data: _content,
                  loading: () => const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => Center(child: Text('$e')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(InvestmentsSnapshot s) {
    final l = AppLocalizations.of(context);
    final tab = switch (_tab) {
      0 => _overview(s),
      1 => _market(s),
      _ => _portfolio(s),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        SizedBox(height: 16),
        GlassSwitch(
          height: 64,
          inset: 6,
          labels: [
            l.investTabOverview,
            l.investTabMarket,
            l.investTabPortfolio,
          ],
          index: _tab,
          onChanged: (i) => setState(() {
            _tab = i;
            _scrub = null;
          }),
        ),
        if (s.isDemo)
          const Align(alignment: Alignment.centerLeft, child: DemoChip()),
        ...tab,
        Text(l.investDisclaimer, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }

  // ───────────────────────────── Overview ─────────────────────────────

  List<Widget> _overview(InvestmentsSnapshot s) {
    final stats = s.stats;
    if (stats == null) return [_noAccount(), ..._movers(s)];
    return [
      _hero(s, stats),
      _holdingsCard(s, stats, limit: 5, showAll: true),
      ..._movers(s),
    ];
  }

  Widget _hero(InvestmentsSnapshot s, PortfolioStats stats) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final hidden = ref.watch(investBalanceHiddenProvider);
    final series = s.valueSeries(_heroPeriod);
    final scrub = _scrub != null && _scrub! < series.length ? _scrub : null;
    final base = series.first;
    final shown = scrub == null
        ? stats.valueKzt
        : (series[scrub] * 100).round();
    final deltaMinor = scrub == null
        ? stats.dayKzt
        : ((series[scrub] - base) * 100).round();
    final deltaPct = scrub == null
        ? stats.dayPct
        : (base == 0 ? 0.0 : (series[scrub] - base) / base * 100);
    final deltaLabel = scrub == null
        ? l.investToday
        : l.periodLabel(_heroPeriod);
    final deltaColor = changeColor(context, deltaPct);
    final muted = theme.colorScheme.onSurfaceVariant;

    return InvestGlassCard(
      glow: changeColor(context, stats.dayPct),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.investPortfolioValue,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              ),
              IconButton(
                tooltip: hidden ? l.investShowBalance : l.investHideBalance,
                onPressed: () =>
                    ref.read(investBalanceHiddenProvider.notifier).toggle(),
                icon: Icon(
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: muted,
                ),
              ),
            ],
          ),
          Text(
            fmtMoney(shown, 'KZT', locale, hidden: hidden),
            style: theme.textTheme.displayMedium?.copyWith(
              fontFeatures: _tabular,
            ),
          ),
          Row(
            spacing: 8,
            children: [
              ChangeBadge(pct: deltaPct, semanticsSuffix: deltaLabel),
              Flexible(
                child: Text(
                  '${fmtMoney(deltaMinor, 'KZT', locale, signed: true, hidden: hidden)} $deltaLabel',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: deltaColor,
                    fontFeatures: _tabular,
                  ),
                ),
              ),
            ],
          ),
          PriceChart(
            values: series,
            color: changeColor(context, series.last - series.first),
            height: 180,
            liveDot: true,
            onScrub: (i) => setState(() => _scrub = i),
          ),
          Align(
            child: PeriodSwitch(
              period: _heroPeriod,
              onChanged: (p) => setState(() {
                _heroPeriod = p;
                _scrub = null;
              }),
            ),
          ),
          Divider(height: 8, color: muted.withValues(alpha: 0.2)),
          _kv(
            l.investResult,
            fmtMoney(stats.pnlKzt, 'KZT', locale, signed: true, hidden: hidden),
            badge: stats.pnlPct,
          ),
          _kv(
            l.investCash,
            fmtMoney(s.portfolio!.cashMinor, 'KZT', locale, hidden: hidden),
          ),
        ],
      ),
    );
  }

  Widget _kv(String label, String value, {double? badge}) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(fontFeatures: _tabular),
        ),
        if (badge != null) ...[
          const SizedBox(width: 8),
          ChangeBadge(
            pct: badge,
            semanticsSuffix: AppLocalizations.of(context).investAllTime,
          ),
        ],
      ],
    );
  }

  Widget _title(String text, {Widget? action}) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
        ?action,
      ],
    ),
  );

  Widget _list(List<Widget> rows) => Column(
    children: [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0)
          Divider(
            height: 1,
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: 0.08),
          ),
        rows[i],
      ],
    ],
  );

  Widget _holdingsCard(
    InvestmentsSnapshot s,
    PortfolioStats stats, {
    int? limit,
    bool showAll = false,
  }) {
    final l = AppLocalizations.of(context);
    final hidden = ref.watch(investBalanceHiddenProvider);
    final rows = limit == null ? stats.holdings : stats.holdings.take(limit);
    return InvestGlassCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(
            l.investMyAssets,
            action: showAll
                ? TextButton(
                    onPressed: () => setState(() => _tab = 2),
                    child: Text(l.investShowAll),
                  )
                : null,
          ),
          _list([
            for (final h in rows)
              HoldingRow(
                holding: h,
                hidden: hidden,
                onTap: () => showAssetSheet(context, h.instrument.ticker),
              ),
          ]),
        ],
      ),
    );
  }

  /// Gainers and losers over the week; the row sparkline and pill share it.
  List<Widget> _movers(InvestmentsSnapshot s) {
    final l = AppLocalizations.of(context);
    const p = InvestPeriod.week;
    final sorted = [...s.instruments]
      ..sort((a, b) => b.periodChangePct(p).compareTo(a.periodChangePct(p)));
    final gainers = sorted
        .where((i) => i.periodChangePct(p) > 0)
        .take(3)
        .toList();
    final losers = sorted.reversed
        .where((i) => i.periodChangePct(p) < 0)
        .take(3)
        .toList();

    Widget card(String title, List<Instrument> items) => InvestGlassCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title('$title \u00B7 ${l.periodLabel(p)}'),
          _list([
            for (final i in items)
              AssetRow(
                instrument: i,
                period: p,
                onTap: () => showAssetSheet(context, i.ticker),
              ),
          ]),
        ],
      ),
    );

    return [
      if (gainers.isNotEmpty) card(l.investGainers, gainers),
      if (losers.isNotEmpty) card(l.investLosers, losers),
    ];
  }

  Widget _noAccount() {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    return InvestGlassCard(
      glow: theme.colorScheme.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(l.investNoAccount, style: theme.textTheme.bodyLarge),
          FilledButton(
            onPressed: () => setState(() => _tab = 1),
            child: Text(l.investTabMarket),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────── Market ──────────────────────────────

  static String _norm(String s) =>
      s.toLowerCase().replaceAll('\u0451', '\u0435').trim();

  List<Widget> _market(InvestmentsSnapshot s) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final q = _norm(_query);
    final items = [
      for (final i in s.instruments)
        if ((_type == null || i.type == _type) &&
            (q.isEmpty ||
                _norm(i.ticker).contains(q) ||
                _norm(i.name).contains(q)))
          i,
    ];
    final types = [null, ...InstrumentType.values];

    return [
      LiquidGlassLens(
        style: themedGlassStyle(
          theme,
          shape: const LiquidGlassShape.continuousRoundedRectangle(
            cornerRadius: 40,
          ),
          blur: scrollGlassBlur,
        ),
        child: SizedBox(height: 40, child: _searchField(theme, l)),
      ),
      GlassSwitch(
        height: 48,
        inset: 4,
        labels: [
          for (final t in types) t == null ? l.investAll : l.typeLabel(t),
        ],
        index: types.indexOf(_type),
        onChanged: (i) => setState(() => _type = types[i]),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: PeriodSwitch(
          period: _listPeriod,
          onChanged: (p) => setState(() => _listPeriod = p),
        ),
      ),
      InvestGlassCard(
        padding: const EdgeInsets.all(12),
        child: items.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: Text(l.investNoResults)),
              )
            : _list([
                for (final i in items)
                  AssetRow(
                    instrument: i,
                    period: _listPeriod,
                    onTap: () => showAssetSheet(context, i.ticker),
                  ),
              ]),
      ),
    ];
  }

  Widget _searchField(ThemeData theme, AppLocalizations l) {
    final cs = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocus,
            onChanged: (v) => setState(() => _query = v),
            textAlignVertical: TextAlignVertical.center,
            textInputAction: TextInputAction.search,
            style: theme.textTheme.bodyMedium,
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: true,
              fillColor: Colors.transparent,
              hintText: l.searchHint,
              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          ),
        ),
        // Search icon sits on the right edge of the pill.
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: SvgPicture.asset(
            _searchActive ? AppIcons.searchActive : AppIcons.search,
            width: 24,
            height: 24,
            colorFilter: ColorFilter.mode(cs.onSurfaceVariant, BlendMode.srcIn),
          ),
        ),
      ],
    );
  }

  // ───────────────────────────── Portfolio ────────────────────────────

  List<Widget> _portfolio(InvestmentsSnapshot s) {
    final stats = s.stats;
    if (stats == null) return [_noAccount()];
    return [_allocation(stats), _holdingsCard(s, stats)];
  }

  Widget _allocation(PortfolioStats stats) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final extra = theme.extension<Extra>()!;

    Color colorOf(InstrumentType? t) => switch (t) {
      InstrumentType.stock => extra.purpleCardBg!,
      InstrumentType.etf => extra.yellowCardBg!,
      InstrumentType.bond => theme.colorScheme.secondary,
      null => theme.colorScheme.outline,
    };
    String labelOf(InstrumentType? t) =>
        t == null ? l.investCash : l.typeLabel(t);

    return InvestGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Text(l.investAllocation, style: theme.textTheme.titleMedium),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: Row(
                spacing: 2,
                children: [
                  for (final a in stats.allocation)
                    Expanded(
                      flex: (a.share * 1000).round().clamp(1, 1000),
                      child: ColoredBox(color: colorOf(a.type)),
                    ),
                ],
              ),
            ),
          ),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              for (final a in stats.allocation)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: colorOf(a.type),
                        shape: BoxShape.circle,
                      ),
                    ),
                    Text(
                      '${labelOf(a.type)} ${fmtShare(a.share, locale)}',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
