import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tarlan_bank/features/accounts/data/account_model.dart';
import 'package:tarlan_bank/features/accounts/data/accounts_repository.dart';
import 'package:tarlan_bank/features/accounts/data/card_model.dart';
import 'package:tarlan_bank/features/accounts/providers/accounts_providers.dart';
import 'package:tarlan_bank/features/auth/data/auth_user.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';

class _SpyAccountsRepository implements AccountsRepository {
  int accountWatchCalls = 0;
  int cardWatchCalls = 0;
  int backfillCalls = 0;

  @override
  Stream<List<Account>> watchAccounts(String ownerId) {
    accountWatchCalls++;
    return Stream.value(const []);
  }

  @override
  Stream<List<BankCard>> watchCards(String ownerId) {
    cardWatchCalls++;
    return Stream.value(const []);
  }

  @override
  Future<void> ensureRecipientIndexes(String ownerId) async {
    backfillCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

ProviderContainer _containerFor(AuthUser? user, _SpyAccountsRepository repo) {
  return ProviderContainer(
    overrides: [
      currentUserProvider.overrideWithValue(user),
      accountsRepositoryProvider.overrideWithValue(repo),
    ],
  );
}

void main() {
  test('guest session never opens accounts or cards listeners', () async {
    final repo = _SpyAccountsRepository();
    final container = _containerFor(
      const AuthUser(uid: 'guest-uid', isAnonymous: true),
      repo,
    );
    addTearDown(container.dispose);

    container.listen(accountsProvider, (_, _) {});
    container.listen(cardsProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    expect(container.read(accountsProvider).value, isEmpty);
    expect(container.read(cardsProvider).value, isEmpty);
    expect(repo.accountWatchCalls, 0);
    expect(repo.cardWatchCalls, 0);
    expect(repo.backfillCalls, 0);
  });

  test('registered user still opens both listeners', () async {
    final repo = _SpyAccountsRepository();
    final container = _containerFor(
      const AuthUser(uid: 'real-uid', email: 'a@b.c'),
      repo,
    );
    addTearDown(container.dispose);

    container.listen(accountsProvider, (_, _) {});
    container.listen(cardsProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    expect(container.read(accountsProvider).value, isEmpty);
    expect(container.read(cardsProvider).value, isEmpty);
    expect(repo.accountWatchCalls, 1);
    expect(repo.cardWatchCalls, 1);
  });
}
