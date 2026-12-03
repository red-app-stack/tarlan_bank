import 'package:intl/intl.dart';

import 'package:tarlan_bank/core/utils/formatters.dart';

const String _minus = '\u2212';

String _num(double v, String locale, int digits) => NumberFormat.decimalPatternDigits(
  locale: locale,
  decimalDigits: digits,
).format(v);

/// `1 248 300 ₸` / `$241,30`. [hidden] masks the amount (privacy toggle).
String fmtMoney(
  int minor,
  String currency,
  String locale, {
  bool hidden = false,
  bool signed = false,
}) {
  final symbol = getCurrencySymbol(currency);
  final sign = signed ? (minor > 0 ? '+' : (minor < 0 ? _minus : '')) : (minor < 0 ? _minus : '');
  if (hidden) return '\u2022\u2022\u2022\u2022\u2022 $symbol';
  final major = minor.abs() / 100;
  if (currency == 'USD') return '$sign$symbol${_num(major, locale, 2)}';
  // Tenge: whole units for big amounts, tiyn for prices below 1 000.
  return '$sign${_num(major, locale, major >= 1000 ? 0 : 2)} $symbol';
}

/// `+2,10%` with a real minus sign.
String fmtPct(double v, String locale) {
  final abs = v.abs();
  final sign = v > 0 ? '+' : (v < 0 ? _minus : '');
  return '$sign${_num(abs, locale, abs >= 100 ? 1 : 2)}%';
}

/// Chart axis values: `18 450` / `241,30`.
String fmtPlain(double v, String locale) =>
    _num(v, locale, v.abs() >= 1000 ? 0 : 2);

/// Portfolio share (0..1) as `62%`.
String fmtShare(double fraction, String locale) =>
    '${_num(fraction * 100, locale, 0)}%';
