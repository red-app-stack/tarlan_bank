import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassFlex, LiquidGlassLens, LiquidGlassShape, LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/router/app_navigation.dart';
import 'package:tarlan_bank/core/router/routes.dart' show Routes;
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/generated/app_localizations.dart';
import 'package:tarlan_bank/utils/themes/glass_settings.dart';
import 'package:tarlan_bank/views/shared/liquid_motion.dart';

/// The account products a customer can open. [name] is exactly the `type`
/// the create-account route already understands (`?type=current|deposit|credit`).
enum AccountProduct {
  current,
  deposit,
  credit;

  IconData get icon => switch (this) {
    AccountProduct.current => Icons.account_balance_wallet_outlined,
    AccountProduct.deposit => Icons.savings_outlined,
    AccountProduct.credit => Icons.credit_score_outlined,
  };

  String label(AppLocalizations l) => switch (this) {
    AccountProduct.current => l.accountCurrent,
    AccountProduct.deposit => l.accountDeposit,
    AccountProduct.credit => l.accountCredit,
  };

  String tagline(AppLocalizations l) => switch (this) {
    AccountProduct.current => l.openAccountCurrentTagline,
    AccountProduct.deposit => l.openAccountDepositTagline,
    AccountProduct.credit => l.openAccountCreditTagline,
  };

  List<String> benefits(AppLocalizations l) => switch (this) {
    AccountProduct.current => [
      l.openAccountCurrentB1,
      l.openAccountCurrentB2,
      l.openAccountCurrentB3,
      l.openAccountCurrentB4,
    ],
    AccountProduct.deposit => [
      l.openAccountDepositB1,
      l.openAccountDepositB2,
      l.openAccountDepositB3,
      l.openAccountDepositB4,
    ],
    AccountProduct.credit => [
      l.openAccountCreditB1,
      l.openAccountCreditB2,
      l.openAccountCreditB3,
      l.openAccountCreditB4,
    ],
  };
}

/// The whole "open a new account" entry point. Call it from the button's
/// `onTap` with the BUTTON's own [context]: the dialog pours out of that
/// button.
///
/// Guests are sent to login (same rule as the home widgets). Otherwise it
/// shows [showOpenAccountDialog] and, if a product is chosen, opens the
/// existing create-account route with that product as its type.
Future<void> startOpenAccount(BuildContext context, WidgetRef ref) async {
  final user = ref.read(currentUserProvider);
  if (user == null || user.isAnonymous) {
    navigateTo(context, Routes.login);
    return;
  }
  final product = await showOpenAccountDialog(context);
  if (product == null || !context.mounted) return;
  navigateTo(context, Routes.createAccount, arguments: {'extra': product.name});
}

/// Shows the liquid-glass window and resolves with the product the customer
/// continued with, or `null` if they dismissed it.
Future<AccountProduct?> showOpenAccountDialog(
  BuildContext context, {
  AccountProduct initial = AccountProduct.current,
}) {
  final l = AppLocalizations.of(context);
  // Where the dialog pours out of: the centre of the widget that opened it.
  Offset? origin;
  final box = context.findRenderObject();
  if (box is RenderBox && box.attached && box.hasSize) {
    origin = box.localToGlobal(box.size.center(Offset.zero));
  }
  return showLiquidDialog<AccountProduct>(
    context: context,
    origin: origin,
    barrierLabel: l.openAccountClose,
    builder: (context) => OpenAccountDialog(initial: initial),
  );
}

/// One window, three products: a liquid selector on top, and under it what the
/// selected product offers. Comparing products is the point, so choosing
/// happens in place (the benefits swap and the window resizes) rather than
/// through a list that pushes a detail page.
class OpenAccountDialog extends StatefulWidget {
  const OpenAccountDialog({super.key, this.initial = AccountProduct.current});

  final AccountProduct initial;

  @override
  State<OpenAccountDialog> createState() => _OpenAccountDialogState();
}

class _OpenAccountDialogState extends State<OpenAccountDialog> {
  late AccountProduct _selected = widget.initial;

  static const _panelShape = LiquidGlassShape.squircle(cornerRadius: 32);
  static const _barShape = LiquidGlassShape.continuousRoundedRectangle(
    cornerRadius: 28,
  );
  static const _capsuleShape = LiquidGlassShape.continuousRoundedRectangle(
    cornerRadius: 22,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;

    return Align(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 400, maxHeight: maxHeight),
          child: LiquidGlassLens(
            style: themedGlassStyle(theme, shape: _panelShape),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(theme, l),
                  const SizedBox(height: 16),
                  LiquidSelectionBar(
                    selected: _selected.index,
                    count: AccountProduct.values.length,
                    height: 64,
                    inset: 6,
                    barStyle: themedGlassStyle(
                      theme,
                      shape: _barShape,
                      blur: 0,
                    ),
                    capsuleStyle: themedGlassStyle(
                      theme,
                      shape: _capsuleShape,
                      blur: 0,
                    ),
                    itemBuilder: (context, index) =>
                        _productItem(theme, l, AccountProduct.values[index]),
                  ),
                  const SizedBox(height: 14),
                  // The only part that scrolls, so a short screen never
                  // pushes the Continue button out of reach.
                  Flexible(
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context)
                          .copyWith(overscroll: false, scrollbars: false),
                      child: SingleChildScrollView(
                        child: AnimatedSize(
                          // The window grows and shrinks like liquid when
                          // the benefits change length.
                          duration: const Duration(milliseconds: 520),
                          curve: Curves.easeOutBack,
                          alignment: Alignment.topCenter,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 320),
                            switchInCurve: Curves.easeOut,
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.06),
                                      end: Offset.zero,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                ),
                            layoutBuilder: (current, previous) => Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                ...previous,
                                if (current != null) current,
                              ],
                            ),
                            child: _Benefits(
                              key: ValueKey(_selected),
                              product: _selected,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _continueButton(theme, l),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(ThemeData theme, AppLocalizations l) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.openAccountTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 2),
              Text(
                l.openAccountSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        LiquidPress(
          semanticLabel: l.openAccountClose,
          onTap: () => Navigator.of(context).maybePop(),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              Icons.close_rounded,
              size: 22,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _productItem(
    ThemeData theme,
    AppLocalizations l,
    AccountProduct product,
  ) {
    final selected = product == _selected;
    final color = selected
        ? theme.colorScheme.onPrimaryContainer
        : theme.colorScheme.onSurfaceVariant;
    return LiquidPress(
      semanticLabel: product.label(l),
      onTap: () => setState(() => _selected = product),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 2,
        children: [
          Icon(product.icon, size: 22, color: color),
          Text(
            product.label(l),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(color: color),
          ),
        ],
      ),
    );
  }

  Widget _continueButton(ThemeData theme, AppLocalizations l) {
    return SizedBox(
      height: 54,
      child: LiquidGlassLens(
        // The one strongly tinted surface in the window: it is the action.
        style: themedGlassStyle(
          theme,
          shape: const LiquidGlassShape.continuousRoundedRectangle(
            cornerRadius: 27,
          ),
          accent: theme.colorScheme.primary.withValues(alpha: 0.78),
          blur: 0,
        ),
        // Full soft-body response: it squashes under the finger and springs
        // back, the way the rest of the app's glass answers a touch.
        touch: const LiquidGlassTouch.flexing(LiquidGlassFlex()),
        child: Semantics(
          button: true,
          label: l.openAccountContinue,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(_selected),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Text(
                    l.openAccountContinue,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 20,
                    color: theme.colorScheme.onPrimary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the selected product offers: its one-line pitch and the benefits.
class _Benefits extends StatelessWidget {
  const _Benefits({super.key, required this.product});

  final AccountProduct product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(product.tagline(l), style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        Text(
          l.openAccountBenefits,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        for (final benefit in product.benefits(l))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  margin: const EdgeInsets.only(top: 1),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.primaryContainer,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(benefit, style: theme.textTheme.bodyMedium),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
