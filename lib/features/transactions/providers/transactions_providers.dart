import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:tarlan_bank/app/providers/service_providers.dart';

import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/transactions/data/server_transactions_repository.dart';
import 'package:tarlan_bank/features/transactions/domain/transaction_model.dart';
import 'package:tarlan_bank/features/transactions/domain/transactions_repository.dart';

/// Single swap point for the money-moving backend (MIGRATION_PLAN.md §4):
/// demo = client Firestore transactions; production = trusted callable.
/// No consumer changes when the implementation swaps.
final transactionsRepositoryProvider = Provider<TransactionsRepository>((ref) {
  return ServerTransactionsRepository(
    dioManager: ref.watch(dioManagerProvider),
  );
});

/// Newest-first ledger history of the signed-in user, optionally narrowed to
/// one account (family argument = account number, null = all accounts).
/// Empty when signed out. Re-fetch after a transfer with
/// `ref.invalidate(transactionsHistoryProvider)`.
final transactionsHistoryProvider = FutureProvider.autoDispose
    .family<List<BankTransaction>, String?>((ref, accountNumber) async {
      final user = ref.watch(currentUserProvider);
      if (user == null) return const [];
      return ref
          .watch(transactionsRepositoryProvider)
          .fetchHistory(accountNumber: accountNumber);
    });
