import 'package:flutter_test/flutter_test.dart';
import 'package:tarlan_bank/features/investments/data/sample_investments.dart';
import 'package:tarlan_bank/features/investments/domain/instrument.dart';
import 'package:tarlan_bank/features/investments/domain/portfolio.dart';

void main() {
  test('sample market is deterministic and has gainers and losers', () {
    final a = sampleInstruments();
    final b = sampleInstruments();
    expect(a.map((i) => i.history.last), b.map((i) => i.history.last));
    expect(a.every((i) => i.history.length == 90), isTrue);
    expect(a.every((i) => i.history.every((v) => v > 0)), isTrue);
    expect(a.any((i) => i.dayChangePct > 0), isTrue);
    expect(a.any((i) => i.dayChangePct < 0), isTrue);
  });

  test('series ends at the live price', () {
    final i = sampleInstruments().first;
    final live = i.withPrice(i.priceMinor + 500);
    expect(live.series(InvestPeriod.month).last, live.price);
    expect(live.series(InvestPeriod.week).length, InvestPeriod.week.points);
  });

  test('portfolio stats are consistent', () {
    final s = InvestmentsSnapshot(
      instruments: sampleInstruments(),
      portfolio: samplePortfolio(),
      isDemo: true,
    );
    final stats = s.stats!;
    final held = stats.holdings.fold<int>(0, (a, h) => a + h.valueKzt);
    expect(stats.valueKzt, held + s.portfolio!.cashMinor);
    final shares = stats.allocation.fold<double>(0, (a, x) => a + x.share);
    expect(shares, closeTo(1, 1e-9));
    final series = s.valueSeries(InvestPeriod.month);
    expect(series.last * 100, closeTo(stats.valueKzt, stats.holdings.length));
  });

  test('instrument parsing skips unusable documents', () {
    expect(Instrument.fromMap('X', {'price': 0}), isNull);
    final i = Instrument.fromMap('X', {
      'price': 10.5,
      'history': [10, 10.2, 10.5],
      'currency': 'USD',
    })!;
    expect(i.priceMinor, 1050);
    expect(i.prevCloseMinor, 1020);
    expect(i.currency, 'USD');
  });
}
