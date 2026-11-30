# Structure suggestions

## 1. What changed and why

The project was mid-migration: a legacy layer (`views/`, `services/`, `models/`, `utils/`, `generated/`) next to a newer
feature-first layer. `core/` imported 28 screens and 19 legacy services, so the "foundation" depended on everything.
This restructure **moves files and rewrites imports; it does not change logic** (verified: apart from import lines, only
two wiring files differ — see `_ready_for_deletion/MANIFEST.md`).

| Before | After | Reason |
|---|---|---|
| `views/` (by screen type: main/other/auth) | `features/<f>/presentation/screens` | Group by *business capability*, not widget type. A change to transfers touches one folder. |
| `views/shared` (46 files, mixed) | `core/widgets` (generic) + feature `presentation/widgets` | Half of it was feature code (AccountsStrip, DebitBalance, history_base…). |
| `services/`, `utils/` | `core/network`, `core/storage`, `core/platform`, or the owning feature | "services" says nothing; location now says who may use it. |
| `models/` + duplicates in `features/*/data` | `features/<f>/domain` | One model, one owner. 4 legacy duplicates quarantined. |
| `core/security/*`, PIN/face screens in `views/auth` | new `features/security` | It was a feature hiding in `core/`; it imported `features/auth`. |
| `core/router/app_router.dart` | `app/router` | The router must know every screen. Only `app/` may. |
| `generated/` + `l10n/` | `l10n/` (+ `l10n/arb/`) | One home for localization; sources separated from generated Dart. |

## 2. Why `presentation/`
It pairs with `data/` and `domain/` so each folder name states the layer, and it is the term used in clean-architecture and
Riverpod feature-first guides. Flutter's own guide says `ui/`; either is fine — consistency matters more.

## 3. The rules (enforce these in review / lint)

```
app  ──►  features  ──►  core            (arrows = "may import")
features/<f>:   presentation → providers → domain ◄── data
```
1. `core/` never imports `features/` or `app/`.
2. `features/` never import `app/` (see debts #1–#2).
3. `domain/` never imports `data/`, `presentation/` or `providers/`.
4. Screens never construct repositories; they read providers.
5. Feature A may use feature B only through B's `domain/` and `providers/`; never B's `data/` or `presentation/`.
6. A widget used by ≥2 features moves to `core/widgets`; used by one → stays in that feature.

Enforce with `import_lint` or `dart_code_linter` (path-based rules). Suggested `analysis_options.yaml` additions:
`always_use_package_imports`, `directives_ordering`. This restructure standardised on package-absolute imports (the existing majority).

## 4. Known debts (not fixed — each needs logic edits I couldn't compile-check)

| # | Debt | Evidence | Suggested fix |
|---|---|---|---|
| 1 | Features import `app/providers` (`service_providers`, `app_services`) | 15 imports | Declare infra providers in `core` as `Provider((ref) => throw UnimplementedError())` and `overrides:` them in `ProviderScope` at bootstrap. Removes the static `AppServices` locator. |
| 2 | `app/router/auth_navigation.dart` used by auth screens | 2 imports | Return the destination from a provider in `security/` and let the router redirect; screens stop calling it. |
| 3 | Cycle `auth ⇄ accounts` | auth repo provisions the first account; accounts read current user | Provision via Cloud Function / `onUserCreated` hook; expose `currentUserIdProvider` from `core`. |
| 4 | Cycle `auth ⇄ notifications` | logout calls `notificationService.stop()` | Let notifications listen to auth state (it already does) and drop manual `stop()` calls. |
| 5 | `domain/` models import `cloud_firestore` | `account_model`, `card_model`, `user_profile`, `transaction_model` | Move `fromFirestore/toFirestore` into `data/mappers/`; keep models plain Dart. |
| 6 | `UserRepository`, `UserModel` orphaned | only writer was the removed `AuthService`; `userDataRecoveryProvider` just nulls it | Delete both + the `onCleared` hook. |
| 7 | `AuthStateService` | file says "use Riverpod providers instead" | Migrate its 2 callers to `auth_providers`, delete. |
| 8 | Two backends for verification | `VerificationService` mixes Node email-code endpoints with local PIN hashing | Split: `EmailCodeService` (auth) / `PinStore` (security). |
| 9 | Unwired new-architecture seams | `AppLogger`, `AiChatRepository`, `transfer_validation` (money rounding) | Wire them: replace `debugPrint`; implement Local/Remote AI chat; call `TransferPlan` before writes. **`transfer_validation` should have unit tests.** |
| 10 | God files | `chatbot_screen` 45 KB, `code_entering_screen` 29 KB, `qr_screen` 25 KB, `face_verification_screen` 22 KB, `main.dart` 8 KB | Split into `screens/` + `widgets/` + a controller each; move `MaterialApp` out of `main.dart` into `app/app.dart`. |

Debt #10 is now addressed for the five named files: screens keep state/controller logic and delegate reusable widgets to neighbouring `presentation/widgets/` files; `MaterialApp` lives in `app/app.dart`. Debts #1–#9 remain by design.

## 5. Outside `lib/` (status: applied)
- [x] Replaced root `l10n.yaml` with the proposed config (`lib/l10n/arb` → `lib/l10n`) and ran `flutter gen-l10n`.
- [x] `test/` contained no files, so there were no test imports to migrate; `_ready_for_deletion/` is excluded from git/analyze.
- [x] Ran `dart format` on `lib/` and `dart fix --apply`; native code (`MainActivity.kt`/`AppDelegate.swift`) untouched.
- [x] Added `.gitattributes` with `* text=auto eol=lf`. `git add --renormalize` was not run, so existing index line endings were not rewritten.
- [x] Removed `project_root_changes/` after applying its `l10n.yaml`.

## 6. Growing the project
- **New feature**: copy the template `data/ domain/ providers/ presentation/{screens,widgets}/` and create only the folders you need.
- **Multi-package later**: `core/` and `l10n/` can become packages first (they import nothing above them), then pure-Dart `domain/` folders.
- **Routes**: when `app_router.dart` (18 KB) grows, have each feature export its `GoRoute` list and let `app/router` compose them.
- **Tests mirror `lib/`**: `test/features/<f>/{domain,data,providers}`. `domain/` is where unit tests are cheapest.
