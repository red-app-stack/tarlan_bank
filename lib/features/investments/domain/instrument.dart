/// Pure Dart (no Flutter): instruments and the arithmetic on them.
///
/// Money is stored in minor units (tiyn / cents) as `int`; `double` is used
/// only for chart series and percentages.
enum InstrumentType { stock, etf, bond }

/// Chart window. [points] is the number of daily closes it spans.
enum InvestPeriod {
  week(8),
  month(31),
  quarter(90);

  const InvestPeriod(this.points);
  final int points;
}

class Instrument {
  const Instrument({
    required this.ticker,
    required this.name,
    required this.type,
    required this.exchange,
    required this.currency,
    required this.priceMinor,
    required this.prevCloseMinor,
    required this.history,
    this.sector = '',
  });

  final String ticker;
  final String name;
  final InstrumentType type;
  final String exchange;

  /// 'KZT' or 'USD'.
  final String currency;
  final int priceMinor;
  final int prevCloseMinor;

  /// Daily closes in major units, oldest first. The last value is "today".
  final List<double> history;
  final String sector;

  double get price => priceMinor / 100;
  int get dayChangeMinor => priceMinor - prevCloseMinor;
  double get dayChangePct =>
      prevCloseMinor == 0 ? 0 : dayChangeMinor / prevCloseMinor * 100;

  /// Closes for [period]; the final point is always the live price.
  List<double> series(InvestPeriod period) {
    if (history.isEmpty) return [price, price];
    final from = history.length > period.points
        ? history.length - period.points
        : 0;
    final out = history.sublist(from);
    out[out.length - 1] = price;
    return out.length < 2 ? [out.first, out.first] : out;
  }

  double periodChangePct(InvestPeriod period) {
    final s = series(period);
    return s.first == 0 ? 0 : (s.last - s.first) / s.first * 100;
  }

  Instrument withPrice(int minor) => Instrument(
    ticker: ticker,
    name: name,
    type: type,
    exchange: exchange,
    currency: currency,
    priceMinor: minor,
    prevCloseMinor: prevCloseMinor,
    history: history,
    sector: sector,
  );

  /// Parses a Firestore document map; returns null when it is unusable so one
  /// bad document never hides the rest of the market.
  static Instrument? fromMap(String id, Map<String, dynamic> map) {
    final price = map['price'];
    if (price is! num || price <= 0) return null;
    final prev = map['prevClose'];
    final rawHistory = map['history'];
    final history = rawHistory is List
        ? [
            for (final v in rawHistory)
              if (v is num) v.toDouble(),
          ]
        : <double>[];
    final prevMinor = prev is num && prev > 0
        ? (prev * 100).round()
        : history.length > 1
        ? (history[history.length - 2] * 100).round()
        : (price * 100).round();
    final type = InstrumentType.values.asNameMap()[map['type']];
    final currency = map['currency'];
    return Instrument(
      ticker: (map['ticker'] as String?) ?? id,
      name: (map['name'] as String?) ?? id,
      type: type ?? InstrumentType.stock,
      exchange: (map['exchange'] as String?) ?? '',
      currency: currency == 'USD' ? 'USD' : 'KZT',
      priceMinor: (price * 100).round(),
      prevCloseMinor: prevMinor,
      history: history,
      sector: (map['sector'] as String?) ?? '',
    );
  }
}
