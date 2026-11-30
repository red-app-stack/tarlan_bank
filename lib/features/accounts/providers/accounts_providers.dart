import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tarlan_bank/features/accounts/data/firestore_accounts_repository.dart';
import 'package:tarlan_bank/features/accounts/domain/account_model.dart';
import 'package:tarlan_bank/features/accounts/domain/accounts_repository.dart';
import 'package:tarlan_bank/features/accounts/domain/card_model.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';

/// Single swap point for the accounts backend (Firestore now).
final accountsRepositoryProvider = Provider<AccountsRepository>((ref) {
  return FirestoreAccountsRepository();
});

/// Realtime accounts of the signed-in user; empty when signed out or a guest.
final accountsProvider = StreamProvider<List<Account>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null || user.isAnonymous) return Stream.value(const []);
  final repo = ref.watch(accountsRepositoryProvider);
  final backfilled = <String>{};
  return repo.watchAccounts(user.uid).map((accounts) {
    if (!backfilled.contains(user.uid)) {
      backfilled.add(user.uid);
      unawaited(repo.ensureRecipientIndexes(user.uid).catchError((_) {}));
    }
    return accounts;
  });
});

/// Realtime cards of the signed-in user; empty when signed out or a guest.
final cardsProvider = StreamProvider<List<BankCard>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null || user.isAnonymous) return Stream.value(const []);
  return ref.watch(accountsRepositoryProvider).watchCards(user.uid);
});
