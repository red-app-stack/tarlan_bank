import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:tarlan_bank/core/errors/app_failure.dart';
import 'package:tarlan_bank/core/router/routes.dart' show Routes;
import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/utils/formatters.dart';
import 'package:tarlan_bank/core/widgets/amount_input.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/app_snack_bar.dart';
import 'package:tarlan_bank/core/widgets/custom_card.dart';
import 'package:tarlan_bank/core/widgets/glass_icon_button.dart';
import 'package:tarlan_bank/features/accounts/domain/account_model.dart';
import 'package:tarlan_bank/features/accounts/providers/accounts_providers.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/qr/presentation/widgets/qr_dialog.dart';
import 'package:tarlan_bank/features/qr/presentation/widgets/qr_mode_switch.dart';
import 'package:tarlan_bank/features/qr/presentation/widgets/scanner_error_widget.dart';
import 'package:tarlan_bank/features/qr/presentation/widgets/scanner_overlay.dart';
import 'package:tarlan_bank/features/transactions/domain/transaction_model.dart';
import 'package:tarlan_bank/features/transactions/presentation/widgets/account_dropdown.dart';
import 'package:tarlan_bank/features/transactions/presentation/widgets/transfer_amount_controller.dart';
import 'package:tarlan_bank/features/transactions/presentation/widgets/transfer_error_message.dart';
import 'package:tarlan_bank/features/transactions/providers/transactions_providers.dart';
import 'package:tarlan_bank/features/transactions/providers/transfer_ui_providers.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

class QRScreen extends ConsumerStatefulWidget {
  const QRScreen({super.key, this.transaction});

  /// Optional prefill; null is handled gracefully.
  final BankTransaction? transaction;

  @override
  ConsumerState<QRScreen> createState() => _QRScreenState();
}

class _QRScreenState extends ConsumerState<QRScreen>
    with WidgetsBindingObserver {
  final TransferAmountController amountCtl = TransferAmountController();
  final TextEditingController messageController = TextEditingController();
  final FocusNode messageFocusNode = FocusNode();
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');

  MobileScannerController? scannerController;

  /// The shell keeps every branch mounted (the Stack in app_router), so a
  /// mounted MobileScanner would hold the camera open after a tab switch.
  /// The camera is driven by "is the QR branch the visible route" instead.
  GoRouter? _router;
  String? _location;

  bool isScanning = true;
  bool showPaymentView = false;
  Account? selectedAccount;
  bool isAccountDropdownExpanded = false;
  Map<String, dynamic>? scannedData;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    amountCtl.initialize();
    scannerController = MobileScannerController(
      // Off until this screen knows it is the visible scanner.
      autoStart: false,
      facing: CameraFacing.back,
      torchEnabled: false,
      formats: const [BarcodeFormat.qrCode],
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handleInitialTransaction();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindRouter();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A backgrounded app loses the camera; the externally owned controller is
    // not restarted by the MobileScanner widget.
    if (state == AppLifecycleState.resumed) _syncCamera();
  }

  void _bindRouter() {
    final router = GoRouter.maybeOf(context);
    if (identical(router, _router)) return;
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _router = router;
    _location = router?.routerDelegate.currentConfiguration.uri.path;
    router?.routerDelegate.addListener(_onRouteChanged);
    _syncCamera();
  }

  void _onRouteChanged() {
    if (!mounted) return;
    final path = _router?.routerDelegate.currentConfiguration.uri.path;
    if (path == _location) return;
    _location = path;
    _syncCamera();
  }

  /// Camera runs only while the QR tab is on screen, in scan mode, with no
  /// payment form and no pushed route (profile, card details, transfers) over it.
  bool get _cameraShouldRun =>
      isScanning && !showPaymentView && _isQrBranchVisible();

  bool _isQrBranchVisible() {
    final path = _location;
    if (path == null) return false;
    return ModalRoute.of(context)?.isCurrent == true &&
        (path == Routes.qr || path.startsWith('${Routes.qr}/'));
  }

  void _syncCamera() {
    final scanner = scannerController;
    if (scanner == null || !mounted) return;
    // start() and stop() are both idempotent, so re-syncing is always safe.
    if (_cameraShouldRun) {
      unawaited(_startScanner(scanner));
    } else {
      unawaited(scanner.stop().catchError((Object _) {}));
    }
  }

  Future<void> _startScanner(MobileScannerController scanner) async {
    try {
      await scanner.start();
    } on MobileScannerException {
      // Permission denied / camera busy: MobileScanner renders the error.
    } on Object {
      // Never leak a failed start as an unhandled async error.
    }
  }

  void _handleInitialTransaction() {
    final initial = widget.transaction ?? ref.read(selectedTransactionProvider);
    ref.read(selectedTransactionProvider.notifier).clear();
    if (initial == null) return;
    scannedData = {
      'fullName': '',
      'accountNumber': initial.toAccountId ?? '',
      'currency': initial.currency,
      'amount': initial.amount.toString(),
      'message': initial.message ?? '',
    };
    if (initial.amount > 0) {
      amountCtl.update(initial.amount.toString(), () {});
      amountCtl.text.text = initial.amount.toString();
    }
    if (initial.message != null && initial.message!.isNotEmpty) {
      messageController.text = initial.message!;
    }
    showPaymentView = true;
    _syncCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router?.routerDelegate.removeListener(_onRouteChanged);
    amountCtl.dispose();
    messageController.dispose();
    messageFocusNode.dispose();
    final scanner = scannerController;
    scannerController = null;
    if (scanner != null) {
      // stop() first: it releases the platform camera session right away,
      // while dispose() also waits for a start that may still be in flight.
      unawaited(
        scanner
            .stop()
            .catchError((Object _) {})
            .whenComplete(() => scanner.dispose()),
      );
    }
    super.dispose();
  }

  List<Account> _accounts(List<Account> all) {
    final spendable =
        all
            .where(
              (a) =>
                  a.type == AccountType.debit &&
                  a.status == AccountStatus.active,
            )
            .toList()
          ..sort((a, b) => b.balance.compareTo(a.balance));
    return spendable;
  }

  void _syncSelection(List<Account> accounts) {
    final list = _accounts(accounts);
    if (list.isEmpty) {
      if (selectedAccount != null) setState(() => selectedAccount = null);
      return;
    }
    if (selectedAccount == null ||
        !list.any((a) => a.number == selectedAccount!.number)) {
      setState(() => selectedAccount = list.first);
    }
  }

  String _generateQrData() {
    final user = ref.read(currentUserProvider);
    final profile = ref.read(userProfileProvider).value;
    final acc = selectedAccount;
    if (acc == null) return '';
    return jsonEncode({
      'fullName': profile?.fullName ?? user?.email ?? '',
      'accountNumber': acc.number,
      'currency': acc.currency,
      'amount': amountCtl.amount,
      'message': messageController.text,
    });
  }

  void _processScannedQR(String? rawData) {
    if (rawData == null) return;
    try {
      final data = jsonDecode(rawData) as Map<String, dynamic>;
      if (data['accountNumber'] != null && data['currency'] != null) {
        setState(() {
          scannedData = data;
          showPaymentView = true;
        });
        // The payment form replaces the preview; release the camera.
        _syncCamera();
        final rawAmount = data['amount']?.toString() ?? '';
        if (rawAmount.isNotEmpty && (int.tryParse(rawAmount) ?? 0) > 0) {
          amountCtl.update(rawAmount, () {});
          amountCtl.text.text = rawAmount;
        }
        if (data['message'] != null) {
          messageController.text = data['message'].toString();
        }
      }
    } on Object {
      // Invalid QR payloads are ignored (no crash, no snackbar spam).
    }
  }

  Future<void> _submit(AppLocalizations l) async {
    if (selectedAccount == null) {
      showAppSnackBar(
        context,
        endPositionOffset: 1,
        title: l.error,
        message: l.errorSelectCard,
      );
      return;
    }
    if (amountCtl.isEmpty) {
      showAppSnackBar(
        context,
        endPositionOffset: 1,
        title: l.error,
        message: l.errorEnterAmount,
      );
      return;
    }
    final target = scannedData?['accountNumber']?.toString();
    if (target == null || target.isEmpty) {
      showAppSnackBar(
        context,
        endPositionOffset: 1,
        title: l.error,
        message: l.recipientNotFound,
      );
      return;
    }

    try {
      final tx = await ref
          .read(transactionsRepositoryProvider)
          .createTransaction(
            fromAccountId: selectedAccount!.number,
            toAccountId: target,
            amount: amountCtl.parsed,
            currency: selectedAccount!.currency,
            type: TransactionType.qrTransfer,
            message: messageController.text.trim().isEmpty
                ? null
                : messageController.text.trim(),
          );
      ref.read(selectedTransactionProvider.notifier).select(tx);
      ref.invalidate(transactionsHistoryProvider);
      ref.invalidate(accountsProvider);
      if (mounted) context.go(Routes.transfersDetails);
      if (mounted) {
        showAppSnackBar(
          context,
          fromTop: true,
          endPositionOffset: 1,
          title: l.success,
          message: l.transferSuccess,
        );
      }
    } on AppFailure catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          fromTop: true,
          endPositionOffset: 1,
          title: l.error,
          message: transferErrorMessage(e, l),
        );
      }
    } on Object {
      if (mounted) {
        showAppSnackBar(
          context,
          fromTop: true,
          endPositionOffset: 1,
          title: l.error,
          message: l.transferFailed,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    final list = _accounts(accounts);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncSelection(accounts);
    });

    // Shell branch: no appBar of its own — MainShell supplies the shared top
    // bar and scaffold. Transparent so the mesh backdrop stays visible.
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            QrModeSwitch(
              isScanning: isScanning,
              onChanged: (value) {
                setState(() {
                  isScanning = value;
                  if (value) {
                    // Returning to scan mode: the payment view is never
                    // cleared on its own and it blocks the camera, so
                    // release it here (it only ever gets set true).
                    showPaymentView = false;
                    scannedData = null;
                  }
                });
                _syncCamera();
              },
              scanLabel: l.scan,
              createLabel: l.create,
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Always mounted; _syncCamera() decides whether the camera runs.
                  Offstage(
                    offstage: !isScanning || showPaymentView,
                    child: _buildScanner(context, l),
                  ),
                  if (isScanning && showPaymentView)
                    _buildPaymentView(context, l),
                  if (!isScanning) _buildCreator(context, l, list),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentView(BuildContext context, AppLocalizations l) {
    final data = scannedData ?? const <String, dynamic>{};
    final amount = amountCtl.parsed;
    final formattedAmount = amount
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]} ',
        );

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildCardSelector(context, l, l.from, selectedAccount),
                  const SizedBox(height: 16),
                  _buildAmountInput(context, l, readOnly: amount != 0),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${l.recipient}: ${data['fullName'] ?? ''}'),
                            if ((data['message']?.toString().isNotEmpty ??
                                false))
                              Text('${l.message}: ${data['message']}'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => _submit(l),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
              ),
              child: Text(
                '${l.transferVerb} ${formattedAmount.replaceAll('.', ',')} ${getCurrencySymbol(selectedAccount?.currency)}',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: MediaQuery.of(context).size.height * 0.02),
      ],
    );
  }

  Widget _buildScanner(BuildContext context, AppLocalizations l) {
    final scanner = scannerController;
    if (scanner == null) return const SizedBox.shrink();

    const radius = 32.0;

    // Outline only: no tint, no blur.
    final glassOutline = themedGlassStyle(
      Theme.of(context),
      shape: const LiquidGlassShape.roundedRectangle(cornerRadius: radius),
      accent: Colors.transparent,
      blur: 0,
      specular: const LiquidGlassLight.specular(
        angle: diagonalGlassLightAngle,
        spread: .6,
        oppositeIntensity: 1,
        intensity: 6,
      ),
    );
    final outline = IgnorePointer(
      child: LiquidGlassLens(
        style: glassOutline,
        child: const SizedBox.expand(),
      ),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        32,
        0,
        32,
        MediaQuery.paddingOf(context).bottom + 8,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final side = min(300.0, size.shortestSide * 0.9);
          final scanWindow = Rect.fromCenter(
            center: size.center(Offset.zero),
            width: side,
            height: side,
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(
                      controller: scanner,
                      scanWindow: scanWindow,
                      errorBuilder: (context, error) =>
                          ScannerErrorWidget(error: error),
                      onDetect: (capture) {
                        final code = capture.barcodes.firstOrNull?.rawValue;
                        if (code != null) _processScannedQR(code);
                      },
                    ),
                    CustomPaint(
                      painter: ScannerOverlay(
                        scanWindow: scanWindow,
                        borderRadius: radius,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned.fromRect(rect: scanWindow, child: outline),
              outline, // around the whole camera view
              // Buttons go last so the glass doesn't bend them.
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GlassIconButton(
                      size: 40,
                      iconPath: AppIcons.gallery,
                      tooltip: l.gallery,
                      onTap: () async {
                        final image = await ImagePicker().pickImage(
                          source: ImageSource.gallery,
                        );
                        if (image == null) return;
                        final barcodes = await scanner.analyzeImage(image.path);
                        final code = barcodes?.barcodes.firstOrNull?.rawValue;
                        if (code != null) _processScannedQR(code);
                      },
                    ),
                    ValueListenableBuilder<MobileScannerState>(
                      valueListenable: scanner,
                      builder: (context, state, _) => GlassIconButton(
                        iconPath: AppIcons.flashlight,
                        // activeIconPath: AppIcons.flashlightOn, // TODO add icon
                        tooltip: l.flashlight,
                        isActive: state.torchState == TorchState.on,
                        onTap: state.torchState == TorchState.unavailable
                            ? null
                            : scanner.toggleTorch,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCreator(
    BuildContext context,
    AppLocalizations l,
    List<Account> accounts,
  ) {
    ThemeData theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        32,
        0,
        32,
        MediaQuery.paddingOf(context).bottom + 8,
      ),
      child: Column(
        children: [
          _buildCardSelector(context, l, l.to, selectedAccount),
          const SizedBox(height: 16),
          _buildAmountInput(context, l, readOnly: false),
          const SizedBox(height: 16),
          _buildMessageInput(context, l),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: SvgPicture.asset(
                    AppIcons.attention,
                    width: 24,
                    height: 24,
                    colorFilter: ColorFilter.mode(
                      theme.colorScheme.outline,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    l.qrHint,
                    style: theme.textTheme.titleSmall!.copyWith(
                      color: theme.colorScheme.outline,
                      fontSize: 12,
                    ),
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () {
              final data = _generateQrData();
              if (data.isEmpty) {
                showAppSnackBar(
                  context,
                  endPositionOffset: 1,
                  title: l.error,
                  message: l.errorSelectCard,
                );
                return;
              }
              final message = messageController.text.trim();
              showQrDialog(
                context,
                data: data,
                title: amountCtl.isEmpty
                    ? null
                    : '${amountCtl.parsed.toStringAsFixed(0)} '
                          '${getCurrencySymbol(selectedAccount?.currency)}',
                subtitle: message.isEmpty ? null : message,
              );
            },
            child: Text(
              l.createQrCode,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          SizedBox(height: MediaQuery.of(context).size.height * 0.02),
        ],
      ),
    );
  }

  Widget _buildAmountInput(
    BuildContext context,
    AppLocalizations l, {
    required bool readOnly,
  }) {
    final theme = Theme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: amountCtl.focusEnd,
      child: CustomCard(
        label: l.amount,
        labelStyle: theme.textTheme.titleLarge,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            AmountNumber(
              theme: theme,
              enabled: !readOnly,
              currency: selectedAccount?.currency ?? 'KZT',
              controller: amountCtl.text,
              focusNode: amountCtl.focus,
              onChanged: (value) =>
                  amountCtl.update(value, () => setState(() {})),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInput(BuildContext context, AppLocalizations l) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () {
        messageController.selection = TextSelection.fromPosition(
          TextPosition(offset: messageController.text.length),
        );
        messageFocusNode.requestFocus();
      },
      child: CustomCard(
        child: TextField(
          focusNode: messageFocusNode,
          controller: messageController,
          keyboardType: TextInputType.text,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          style: theme.textTheme.titleLarge,
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: l.messageHint,
            hintStyle: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            contentPadding: EdgeInsets.zero,
            filled: false,
          ),
        ),
      ),
    );
  }

  Widget _buildCardSelector(
    BuildContext context,
    AppLocalizations l,
    String label,
    Account? selected,
  ) {
    final accounts = _accounts(
      ref.watch(accountsProvider).value ?? const <Account>[],
    );
    if (accounts.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            l.noAccounts,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      );
    }
    return TransferAccountDropdown(
      accounts: accounts,
      label: label,
      selectedAccount: selected,
      isExpanded: isAccountDropdownExpanded,
      onAccountSelected: (account) => setState(() {
        selectedAccount = account;
        isAccountDropdownExpanded = false;
      }),
      onToggle: () => setState(
        () => isAccountDropdownExpanded = !isAccountDropdownExpanded,
      ),
    );
  }
}
