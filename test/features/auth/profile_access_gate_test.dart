import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/features/auth/data/auth_user.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';

/// Mirrors the boot listener in TarlanBankApp.initState: listenManual is the
/// only ref.listen* call legal outside build.
class _BootHarness extends ConsumerStatefulWidget {
  const _BootHarness();

  @override
  ConsumerState<_BootHarness> createState() => _BootHarnessState();
}

class _BootHarnessState extends ConsumerState<_BootHarness> {
  ProviderSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = ref.listenManual(authStateProvider, (previous, next) {
      if (next is! AsyncData) return;
      final user = next.value;
      if (user != null && !user.isAnonymous) {
        ref.read(profileSessionUidProvider.notifier).confirm(user.uid);
      }
    });
  }

  @override
  void dispose() {
    _sub?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  test(
    'profile stream never opens Firestore before the session is confirmed',
    () {
      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWithValue(
            const AuthUser(uid: 'uid-1', email: 'a@b.c'),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Mid-login: auth state may already expose the user, but the login flow
      // has not confirmed it. No users/{uid} listener may open (it would be
      // denied with the previous session's token and show "Access denied").
      expect(container.read(userProfileProvider).value, isNull);

      // A different uid must not unlock this user's profile either.
      container.read(profileSessionUidProvider.notifier).confirm('uid-2');
      expect(container.read(userProfileProvider).value, isNull);

      // Guests never unlock profile reads.
      final guest = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWithValue(
            const AuthUser(uid: 'guest', isAnonymous: true),
          ),
        ],
      );
      addTearDown(guest.dispose);
      guest.read(profileSessionUidProvider.notifier).confirm('guest');
      expect(guest.read(userProfileProvider).value, isNull);
    },
  );

  testWidgets('boot session listener works from initState', (tester) async {
    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream.value(const AuthUser(uid: 'boot-uid')),
          ),
        ],
        child: Builder(
          builder: (context) {
            container = ProviderScope.containerOf(context);
            return const _BootHarness();
          },
        ),
      ),
    );
    await tester.pump();

    // No debugDoingBuild assertion, and the confirmed uid is set exactly once.
    expect(container.read(profileSessionUidProvider), 'boot-uid');
  });
}
