import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassBatch, LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/core/router/app_navigation.dart';
import 'package:tarlan_bank/core/router/routes.dart' show Routes;
import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/app_snack_bar.dart';
import 'package:tarlan_bank/core/widgets/glass_widget_grid.dart';
import 'package:tarlan_bank/core/widgets/screen_padding.dart';
import 'package:tarlan_bank/core/widgets/section_header.dart';
import 'package:tarlan_bank/features/accounts/presentation/widgets/accounts_strip.dart';
import 'package:tarlan_bank/features/accounts/presentation/widgets/debit_balance.dart';
import 'package:tarlan_bank/features/accounts/presentation/widgets/open_account_dialog.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/exchange/presentation/widgets/currency_rates_card.dart';
import 'package:tarlan_bank/features/exchange/providers/exchange_providers.dart';
import 'package:tarlan_bank/features/investments/presentation/widgets/investments_home_widget.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

/// Home screen: reusable widget grid plus Firestore-backed exchange rates.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Future<void> _refresh() => ref.read(exchangeRatesProvider.notifier).refresh();

  void _open(String target) {
    final user = ref.read(currentUserProvider);
    if (user == null || user.isAnonymous) {
      navigateTo(context, Routes.login);
      return;
    }
    navigateTo(context, target);
  }

  void _openProduct(String type) {
    final user = ref.read(currentUserProvider);
    if (user == null || user.isAnonymous) {
      navigateTo(context, Routes.login);
      return;
    }
    navigateTo(context, Routes.createAccount, arguments: {'extra': type});
  }

  /// TEMP test view for AppSnackBar: one button per variant with realistic
  /// example data so each glass accent and action icon can be eyeballed on
  /// device. Remove once these strings are wired into the real flows they
  /// belong to (auth timeout, security settings, product creation, ...).
  Widget _snackbarDemo(AppLocalizations l) {
    TextButton demo(String label, void Function() onTap) =>
        TextButton(onPressed: () => onTap(), child: Text(label));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        SectionHeader(title: 'Snackbar demo'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            demo('Rates', () => AppSnackBar.info(l.exchangeRatesUpdated)),
            demo('Transfer ok', () => AppSnackBar.success(l.transferSuccess)),
            demo(
              'Debit',
              () => AppSnackBar.success(l.productCreated('Debit account')),
            ),
            demo(
              'Credit',
              () => AppSnackBar.success(l.productCreated('Credit loan')),
            ),
            demo(
              'Deposit',
              () => AppSnackBar.success(l.productCreated('Savings deposit')),
            ),
            demo('Signed out', () => AppSnackBar.info(l.signedOut)),
            demo('Timed out', () => AppSnackBar.warning(l.sessionTimedOut)),
            demo('Delete req.', () => AppSnackBar.warning(l.deleteRequestSent)),
            demo('Password', () => AppSnackBar.success(l.passwordUpdated)),
            demo('PIN', () => AppSnackBar.success(l.pinCodeUpdated)),
            demo('Confirm fail', () => AppSnackBar.error(l.confirmationFailed)),
            demo(
              'Transfer fail',
              () => AppSnackBar.error(
                l.transferFailedError(l.transferServerError),
              ),
            ),
          ],
        ),
      ],
    );
  }

  List<GlassGridItem> _widgets(AppLocalizations l) => [
    GlassGridItem(
      id: 'transfers',
      iconPath: AppIcons.transfers,
      title: l.navTransfers,
      onTap: () => _open(Routes.transfers),
    ),
    GlassGridItem(
      id: 'payments',
      iconPath: AppIcons.payments,
      title: l.navPayments,
      onTap: () => _open(Routes.payments),
    ),
    GlassGridItem(
      id: 'deposits',
      iconPath: AppIcons.deposits,
      title: l.deposits,
      onTap: () => _openProduct('deposit'),
    ),
    GlassGridItem(
      id: 'credits',
      iconPath: AppIcons.credits,
      title: l.credits,
      onTap: () => _openProduct('credit'),
    ),
    GlassGridItem(
      id: 'investments',
      iconPath: AppIcons.investments,
      title: l.investments,
      onTap: () => _open(Routes.investments),
    ),
    GlassGridItem(
      id: 'agent',
      iconPath: AppIcons.aiAgent,
      title: l.chatBotName,
      onTap: () => _open(Routes.homeChatbot),
    ),
  ];

  List<GlassGridItem> _available(AppLocalizations l) => [
    ..._widgets(l),
    GlassGridItem(
      id: 'qr',
      iconPath: AppIcons.qr,
      title: l.bankQr,
      onTap: () => _open(Routes.qr),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final ratesAsync = ref.watch(exchangeRatesProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        top: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          // One batch for the whole page: every lens below shares a single
          // read of the backdrop. Members sit side by side and never overlap.
          // The shell's chrome (top bar, bottom nav) is outside this batch on
          // purpose: it refracts the page, glass cards included.
          child: LiquidGlassBatch(
            // Android's stretch overscroll renders the scrollable into its own
            // texture, which turns a lens inside it black at the scroll edges.
            // RefreshIndicator reads scroll notifications, not this indicator.
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context)
                  .copyWith(overscroll: false),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: screenPadding.copyWith(
                    top: shellTopBarExtraTop,
                    bottom: kBottomNavigationBarHeight * 2,
                  ),
                  child: Column(
                    spacing: 24,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const DebitBalance(),
                      AccountsStrip(onOpenNew: () => startOpenAccount),
                      GlassWidgetGrid(
                        title: l.widgetsTitle,
                        editLabel: l.widgetsEdit,
                        addLabel: l.widgetsAdd,
                        items: _widgets(l),
                        availableItems: _available(l),
                        rows: 2,
                      ),
                      InvestmentsHomeWidget(
                        onOpen: () => _open(Routes.investments),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 10,
                        children: [
                          SectionHeader(title: l.exchangeRates),
                          SizedBox(
                            width: double.infinity,
                            child: LiquidGlassLens(
                              style: themedGlassStyle(
                                theme,
                                shape: const LiquidGlassShape.squircle(
                                  cornerRadius: 28,
                                ),
                                blur: scrollGlassBlur,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: AnimatedSize(
                                  duration: const Duration(milliseconds: 560),
                                  curve: Curves.easeOutBack,
                                  alignment: Alignment.topCenter,
                                  child: ratesAsync.when(
                                    data: (snapshot) => CurrencyRatesCard(
                                      exchangeRates: snapshot.nested,
                                      isLoading: snapshot.isRefreshing,
                                    ),
                                    loading: () => const CurrencyRatesCard(
                                      exchangeRates: {},
                                      isLoading: true,
                                    ),
                                    error: (_, _) => const CurrencyRatesCard(
                                      exchangeRates: {},
                                      isLoading: true,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      _snackbarDemo(l),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
