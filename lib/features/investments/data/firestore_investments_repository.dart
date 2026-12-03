import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:tarlan_bank/core/firebase/firestore_db.dart';
import 'package:tarlan_bank/features/investments/domain/instrument.dart';
import 'package:tarlan_bank/features/investments/domain/portfolio.dart';

/// Firestore schema (all writes are trusted-server only, see firestore.rules):
///
/// * `invest_instruments/{ticker}`: `ticker`, `name`, `type`
///   (stock | etf | bond), `exchange`, `currency` (KZT | USD), `sector`,
///   `price`, `prevClose`, `history` (up to 90 daily closes, oldest first).
/// * `invest_portfolios/{uid}`: `cash` (KZT) and `positions`, a list of
///   `{ticker, qty, avgCost}`; a missing document means "no account yet".
class FirestoreInvestmentsRepository {
  FirestoreInvestmentsRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? tarlanFirestore();

  final FirebaseFirestore _db;

  /// Live market; every price change in Firestore is pushed here.
  Stream<List<Instrument>> watchInstruments() =>
      _db.collection('invest_instruments').snapshots().map((snap) {
        return [
          for (final d in snap.docs)
            ?Instrument.fromMap(d.id, d.data()),
        ];
      });

  Future<InvestmentPortfolio?> readPortfolio(String uid) async {
    final doc = await _db.collection('invest_portfolios').doc(uid).get();
    final data = doc.data();
    return data == null ? null : InvestmentPortfolio.fromMap(data);
  }
}
