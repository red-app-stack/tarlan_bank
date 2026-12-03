import 'package:tarlan_bank/features/investments/domain/instrument.dart';

class Position {
  const Position({
    required this.ticker,
    required this.qty,
    required this.avgCostMinor,
  });

  final String ticker;
  final int qty;

  /// Average purchase price in the instrument's own currency.
  final int avgCostMinor;
}

class InvestmentPortfolio {
  const InvestmentPortfolio({required this.cashMinor, required this.positions});

  /// Free cash in tenge (minor units).
  final int cashMinor;
  final List<Position> positions;

  static InvestmentPortfolio fromMap(Map<String, dynamic> map) {
    final cash = map['cash'];
    final raw = map['positions'];
    final positions = <Position>[];
    if (raw is List) {
      for (final p in raw) {
        if (p is! Map) continue;
        final ticker = p['ticker'];
        final qty = p['qty'];
        final avg = p['avgCost'];
        if (ticker is String && qty is num && qty > 0 && avg is num) {
          positions.add(
            Position(
              ticker: ticker,
              qty: qty.toInt(),
              avgCostMinor: (avg * 100).round(),
            ),
          );
        }
      }
    }
    return InvestmentPortfolio(
      cashMinor: cash is num ? (cash * 100).round() : 0,
      positions: positions,
    );
  }
}

/// One held position, valued in tenge.
class Holding {
  const Holding({
    required this.instrument,
    required this.qty,
    required this.valueKzt,
    required this.pnlKzt,
    required this.pnlPct,
    required this.dayKzt,
    required this.share,
  });

  final Instrument instrument;
  final int qty;
  final int valueKzt;
  final int pnlKzt;
  final double pnlPct;
  final int dayKzt;

  /// Share of the whole portfolio, 0..1.
  final double share;
}

/// Share of the portfolio held in one asset class; a null [type] is cash.
class AllocationSlice {
  const AllocationSlice(this.type, this.valueKzt, this.share);

  final InstrumentType? type;
  final int valueKzt;
  final double share;
}

class PortfolioStats {
  const PortfolioStats({
    required this.valueKzt,
    required this.dayKzt,
    required this.dayPct,
    required this.pnlKzt,
    required this.pnlPct,
    required this.holdings,
    required this.allocation,
  });

  final int valueKzt;
  final int dayKzt;
  final double dayPct;
  final int pnlKzt;
  final double pnlPct;
  final List<Holding> holdings;
  final List<AllocationSlice> allocation;
}

typedef _Row = ({Instrument i, int qty, int value, int pnl, int day, int cost});

/// Everything the investment UI renders, from one source of truth: the home
/// widget and the screen both read this, never their own copy.
class InvestmentsSnapshot {
  InvestmentsSnapshot({
    required this.instruments,
    required this.portfolio,
    required this.isDemo,
    this.usdKzt = defaultUsdKzt,
  });

  static const double defaultUsdKzt = 505;

  final List<Instrument> instruments;

  /// Null when the user has no investment account yet.
  final InvestmentPortfolio? portfolio;

  /// True when the numbers are built-in sample data, not Firestore.
  final bool isDemo;
  final double usdKzt;

  InvestmentsSnapshot copyWith({
    List<Instrument>? instruments,
    double? usdKzt,
  }) => InvestmentsSnapshot(
    instruments: instruments ?? this.instruments,
    portfolio: portfolio,
    isDemo: isDemo,
    usdKzt: usdKzt ?? this.usdKzt,
  );

  Instrument? find(String ticker) {
    for (final i in instruments) {
      if (i.ticker == ticker) return i;
    }
    return null;
  }

  int toKzt(int minor, String currency) =>
      currency == 'USD' ? (minor * usdKzt).round() : minor;

  late final PortfolioStats? stats = _computeStats();

  PortfolioStats? _computeStats() {
    final p = portfolio;
    if (p == null) return null;
    final rows = <_Row>[];
    for (final pos in p.positions) {
      final i = find(pos.ticker);
      if (i == null) continue;
      final value = toKzt(pos.qty * i.priceMinor, i.currency);
      final cost = toKzt(pos.qty * pos.avgCostMinor, i.currency);
      rows.add((
        i: i,
        qty: pos.qty,
        value: value,
        pnl: value - cost,
        day: toKzt(pos.qty * i.dayChangeMinor, i.currency),
        cost: cost,
      ));
    }
    final invested = rows.fold<int>(0, (s, r) => s + r.value);
    final total = invested + p.cashMinor;
    final day = rows.fold<int>(0, (s, r) => s + r.day);
    final pnl = rows.fold<int>(0, (s, r) => s + r.pnl);
    final cost = rows.fold<int>(0, (s, r) => s + r.cost);
    final holdings = [
      for (final r in rows)
        Holding(
          instrument: r.i,
          qty: r.qty,
          valueKzt: r.value,
          pnlKzt: r.pnl,
          pnlPct: r.cost == 0 ? 0 : r.pnl / r.cost * 100,
          dayKzt: r.day,
          share: total == 0 ? 0 : r.value / total,
        ),
    ]..sort((a, b) => b.valueKzt.compareTo(a.valueKzt));

    final byType = <InstrumentType, int>{};
    for (final r in rows) {
      byType.update(r.i.type, (v) => v + r.value, ifAbsent: () => r.value);
    }
    final allocation = [
      for (final e in byType.entries)
        AllocationSlice(e.key, e.value, total == 0 ? 0 : e.value / total),
      if (p.cashMinor > 0)
        AllocationSlice(
          null,
          p.cashMinor,
          total == 0 ? 0 : p.cashMinor / total,
        ),
    ]..sort((a, b) => b.valueKzt.compareTo(a.valueKzt));

    final base = total - day;
    return PortfolioStats(
      valueKzt: total,
      dayKzt: day,
      dayPct: base == 0 ? 0 : day / base * 100,
      pnlKzt: pnl,
      pnlPct: cost == 0 ? 0 : pnl / cost * 100,
      holdings: holdings,
      allocation: allocation,
    );
  }

  /// Portfolio value in tenge (major units) per day for [period]. Quantities
  /// are treated as constant over the window; the last point is the live value.
  List<double> valueSeries(InvestPeriod period) {
    final p = portfolio;
    if (p == null) return const [];
    final n = period.points;
    final out = List<double>.filled(n, p.cashMinor / 100);
    for (final pos in p.positions) {
      final i = find(pos.ticker);
      if (i == null) continue;
      final s = i.series(period);
      final fx = i.currency == 'USD' ? usdKzt : 1.0;
      for (var k = 0; k < n; k++) {
        // Align from the end; a shorter history repeats its first close.
        final idx = s.length - n + k;
        out[k] += pos.qty * s[idx < 0 ? 0 : idx] * fx;
      }
    }
    return out;
  }
}
