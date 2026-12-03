import 'dart:math';

import 'package:tarlan_bank/features/investments/domain/instrument.dart';
import 'package:tarlan_bank/features/investments/domain/portfolio.dart';

/// Built-in demo market, shown while Firestore is empty or unreachable.
/// Prices are fictional. History is a seeded random walk (seed = ticker), so
/// every launch draws the same chart; the last day's move is pinned so the
/// market always shows both gainers and losers.
typedef _Seed = ({
  String ticker,
  String name,
  InstrumentType type,
  String exchange,
  String currency,
  String sector,
  double price,
  double dayPct,
  double drift,
  double vol,
});

const List<_Seed> _seeds = [
  (ticker: 'KSPI', name: 'Kaspi.kz', type: InstrumentType.stock, exchange: 'KASE', currency: 'KZT', sector: 'finance', price: 18450, dayPct: 2.10, drift: 0.14, vol: 0.014),
  (ticker: 'HSBK', name: 'Halyk Bank', type: InstrumentType.stock, exchange: 'KASE', currency: 'KZT', sector: 'finance', price: 268.4, dayPct: -0.42, drift: 0.06, vol: 0.011),
  (ticker: 'KZAP', name: 'Kazatomprom', type: InstrumentType.stock, exchange: 'KASE', currency: 'KZT', sector: 'uranium', price: 24010, dayPct: -0.80, drift: 0.18, vol: 0.017),
  (ticker: 'KMGZ', name: 'KazMunayGas', type: InstrumentType.stock, exchange: 'KASE', currency: 'KZT', sector: 'energy', price: 15620, dayPct: 0.64, drift: -0.05, vol: 0.012),
  (ticker: 'KZTK', name: 'Kazakhtelecom', type: InstrumentType.stock, exchange: 'KASE', currency: 'KZT', sector: 'telecom', price: 41200, dayPct: -1.24, drift: -0.08, vol: 0.010),
  (ticker: 'AAPL', name: 'Apple Inc.', type: InstrumentType.stock, exchange: 'NASDAQ', currency: 'USD', sector: 'tech', price: 241.30, dayPct: 0.41, drift: 0.09, vol: 0.013),
  (ticker: 'NVDA', name: 'NVIDIA', type: InstrumentType.stock, exchange: 'NASDAQ', currency: 'USD', sector: 'tech', price: 188.52, dayPct: 1.93, drift: 0.22, vol: 0.022),
  (ticker: 'MSFT', name: 'Microsoft', type: InstrumentType.stock, exchange: 'NASDAQ', currency: 'USD', sector: 'tech', price: 512.40, dayPct: -0.53, drift: 0.05, vol: 0.011),
  (ticker: 'TSLA', name: 'Tesla', type: InstrumentType.stock, exchange: 'NASDAQ', currency: 'USD', sector: 'auto', price: 436.20, dayPct: -2.31, drift: -0.12, vol: 0.026),
  (ticker: 'SPY', name: 'SPDR S&P 500 ETF', type: InstrumentType.etf, exchange: 'NYSE', currency: 'USD', sector: 'index', price: 681.50, dayPct: 0.28, drift: 0.07, vol: 0.007),
  (ticker: 'GLD', name: 'SPDR Gold Shares', type: InstrumentType.etf, exchange: 'NYSE', currency: 'USD', sector: 'gold', price: 392.10, dayPct: -0.19, drift: 0.04, vol: 0.008),
  (ticker: 'MEUKAM', name: 'MEUKAM-120', type: InstrumentType.bond, exchange: 'KASE', currency: 'KZT', sector: 'gov', price: 9850, dayPct: 0.05, drift: 0.01, vol: 0.002),
];

/// FNV-1a: String.hashCode is not guaranteed stable between runs.
int _seedOf(String s) {
  var h = 0x811C9DC5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0x7FFFFFFF;
  }
  return h;
}

List<double> _walk(_Seed s, {int days = 90}) {
  final rng = Random(_seedOf(s.ticker));
  double gauss() =>
      sqrt(-2 * log(1 - rng.nextDouble())) * cos(2 * pi * rng.nextDouble());
  final raw = <double>[1];
  for (var i = 1; i < days - 1; i++) {
    raw.add(raw.last * exp(s.drift / days + s.vol * gauss()));
  }
  // Pin the last day: yesterday's close and today's price give dayPct exactly.
  final yesterday = s.price / (1 + s.dayPct / 100);
  final k = yesterday / raw.last;
  return [for (final v in raw) v * k, s.price];
}

List<Instrument> sampleInstruments() => [
  for (final s in _seeds)
    () {
      final h = _walk(s);
      return Instrument(
        ticker: s.ticker,
        name: s.name,
        type: s.type,
        exchange: s.exchange,
        currency: s.currency,
        priceMinor: (s.price * 100).round(),
        prevCloseMinor: (h[h.length - 2] * 100).round(),
        history: h,
        sector: s.sector,
      );
    }(),
];

InvestmentPortfolio samplePortfolio() => const InvestmentPortfolio(
  cashMinor: 12000000,
  positions: [
    Position(ticker: 'KSPI', qty: 12, avgCostMinor: 1720000),
    Position(ticker: 'KZAP', qty: 10, avgCostMinor: 2480000),
    Position(ticker: 'AAPL', qty: 2, avgCostMinor: 22000),
    Position(ticker: 'SPY', qty: 1, avgCostMinor: 63000),
    Position(ticker: 'MEUKAM', qty: 5, avgCostMinor: 985000),
  ],
);

/// Endless demo feed: the sample market with a small random walk on every
/// price each [every], bounded to ±8% around yesterday's close.
Stream<InvestmentsSnapshot> sampleFeed({
  Duration every = const Duration(seconds: 2),
}) async* {
  final portfolio = samplePortfolio();
  var instruments = sampleInstruments();
  yield InvestmentsSnapshot(
    instruments: instruments,
    portfolio: portfolio,
    isDemo: true,
  );
  final rng = Random();
  await for (final _ in Stream<void>.periodic(every)) {
    instruments = [
      for (final i in instruments)
        i.withPrice(
          (i.priceMinor * (1 + (rng.nextDouble() - 0.5) * 0.004))
              .clamp(i.prevCloseMinor * 0.92, i.prevCloseMinor * 1.08)
              .round(),
        ),
    ];
    yield InvestmentsSnapshot(
      instruments: instruments,
      portfolio: portfolio,
      isDemo: true,
    );
  }
}
