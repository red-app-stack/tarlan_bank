import 'package:tarlan_bank/features/auth/domain/auth_user.dart';
import 'package:tarlan_bank/features/auth/domain/reauth_method.dart';

/// Auth boundary. Implementations: a temporary stub (scaffolding), then
/// `FirebaseAuthRepository` (demo), swappable to a custom-JWT impl later.
///
/// All methods throw a sealed [AppFailure] on error; they never return null to
/// signal failure. OTP / verification specifics are intentionally left to the
/// implementation so the interface survives the Firebase migration.
abstract interface class AuthRepository {
  /// Emits the current user (null when signed out). Drives the router redirect.
  Stream<AuthUser?> authStateChanges();

  /// Currently signed-in user, or null.
  AuthUser? get currentUser;

  Future<AuthUser> login({required String email, required String password});

  Future<AuthUser> register({
    required String email,
    required String password,
    required String fullName,
    required String phoneNumber,
  });

  /// Google sign-in (registered Google accounts only). Authenticates only:
  /// no `users/{uid}` read/write happens here. Profile setup is deferred to
  /// [ensureProfileAfterLogin], called once the app has confirmed the session.
  Future<AuthUser> signInWithGoogle();

  /// Creates/backfills `users/{uid}` AFTER a login flow has confirmed the
  /// session, so Firestore is never queried with a token that still belongs
  /// to the previous sign-in state.
  Future<void> ensureProfileAfterLogin();

  /// True when `users/{uid}` has every required profile field filled.
  /// Legacy/incomplete docs return false; missing docs return false.
  Future<bool> isProfileComplete(String uid);

  /// Fills or updates the profile of the current signed-in user.
  ///
  /// [email] is the Auth account's email (never editable here). When
  /// [password] is provided it also links an email/password credential, so
  /// the account can be used for email login next time. An account that
  /// already uses that email keeps its existing password.
  Future<void> completeProfile({
    required String fullName,
    required String phoneNumber,
    required String email,
    String? password,
  });

  /// Firebase anonymous session for guests: main/menu + exchange rates +
  /// notifications only. No Firestore private data (rules deny it).
  Future<AuthUser> signInAnonymously();

  /// Sends Firebase's verification email to the current user. Firebase
  /// enforces its own server-side rate limit; the UI additionally throttles
  /// resends to one per 60 seconds (EmailVerificationCooldownStore).
  Future<void> sendEmailVerification();

  /// Calls `reload()` and returns the refreshed `emailVerified` flag.
  Future<bool> refreshEmailVerification();

  /// Applies an `oobCode` from a Firebase verification App Link, then reloads
  /// the session so `emailVerified` is fresh.
  Future<void> applyEmailActionCode(String code);

  Future<void> logout();

  Future<void> deleteAccount();

  /// Providers linked to the current user, used by the reauth screen.
  Future<Set<ReauthMethod>> availableReauthMethods();

  /// Confirm the current session with an email/password credential.
  Future<void> reauthenticateWithPassword({
    required String email,
    required String password,
  });

  /// Same, using an interactive Google sign-in.
  Future<void> reauthenticateWithGoogle();
}
