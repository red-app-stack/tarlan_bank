import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tarlan_bank/core/logging/app_logger.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/exchange/providers/exchange_providers.dart';
import 'package:tarlan_bank/features/investments/data/firestore_investments_repository.dart';
import 'package:tarlan_bank/features/investments/data/sample_investments.dart';
import 'package:tarlan_bank/features/investments/domain/portfolio.dart';

const _log = AppLogger('Investments');

final investmentsRepositoryProvider = Provider<FirestoreInvestmentsRepository>(
  (ref) => FirestoreInvestmentsRepository(),
);

/// Firestore first; sample data whenever Firestore is empty, denies access or
/// fails, so the UI never shows a dead screen. Disposed with its last listener
/// (the sample feed ticks, so it must not run in the background).
final investmentsFeedProvider = StreamProvider.autoDispose<InvestmentsSnapshot>(
  (ref) async* {
    final user = ref.watch(currentUserProvider);
    if (user != null && !user.isAnonymous) {
      try {
        final repo = ref.read(investmentsRepositoryProvider);
        final portfolio = await repo.readPortfolio(user.uid);
        await for (final items in repo.watchInstruments()) {
          if (items.isEmpty) break; // empty collection: use the demo market
          yield InvestmentsSnapshot(
            instruments: items,
            portfolio: portfolio,
            isDemo: false,
          );
        }
      } catch (e) {
        _log.warning('Firestore unavailable, using sample data', e);
      }
    }
    yield* sampleFeed();
  },
);

/// The one source of truth for the investments screen and the home widget.
/// The USD/KZT rate comes from the app's existing exchange-rate provider.
final investmentsProvider = Provider.autoDispose<AsyncValue<InvestmentsSnapshot>>(
  (ref) {
    final feed = ref.watch(investmentsFeedProvider);
    final usdKzt = ref.watch(
      exchangeRatesProvider.select(
        (r) => r.value?.nested['USD']?['KZT']?.rate,
      ),
    );
    if (usdKzt == null) return feed;
    return feed.whenData((s) => s.copyWith(usdKzt: usdKzt));
  },
);

/// Whether the home widget is shown as M (compact) or L (with chart).
enum InvestWidgetSize { medium, large }

final investWidgetSizeProvider =
    NotifierProvider<InvestWidgetSizeNotifier, InvestWidgetSize>(
      InvestWidgetSizeNotifier.new,
    );

class InvestWidgetSizeNotifier extends Notifier<InvestWidgetSize> {
  static const _key = 'home.investments.size.v1';

  @override
  InvestWidgetSize build() {
    SharedPreferences.getInstance().then((prefs) {
      final saved = InvestWidgetSize.values.asNameMap()[prefs.getString(_key)];
      if (saved != null && saved != state) state = saved;
    });
    return InvestWidgetSize.medium;
  }

  Future<void> set(InvestWidgetSize size) async {
    state = size;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, size.name);
  }
}

/// Privacy toggle: masks amounts (percentages and charts stay visible).
final investBalanceHiddenProvider =
    NotifierProvider<InvestBalanceHiddenNotifier, bool>(
      InvestBalanceHiddenNotifier.new,
    );

class InvestBalanceHiddenNotifier extends Notifier<bool> {
  static const _key = 'invest.balanceHidden.v1';

  @override
  bool build() {
    SharedPreferences.getInstance().then((prefs) {
      final saved = prefs.getBool(_key);
      if (saved != null && saved != state) state = saved;
    });
    return false;
  }

  Future<void> toggle() async {
    state = !state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, state);
  }
}
