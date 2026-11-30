import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:tarlan_bank/core/errors/app_failure.dart';
import 'package:tarlan_bank/core/router/routes.dart' show Routes;
import 'package:tarlan_bank/core/utils/formatters.dart';
import 'package:tarlan_bank/core/widgets/amount_input.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/app_snack_bar.dart';
import 'package:tarlan_bank/core/widgets/custom_card.dart';
import 'package:tarlan_bank/features/accounts/domain/account_model.dart';
import 'package:tarlan_bank/features/accounts/providers/accounts_providers.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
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

class _QRScreenState extends ConsumerState<QRScreen> {
  final TransferAmountController amountCtl = TransferAmountController();
  final TextEditingController messageController = TextEditingController();
  final FocusNode messageFocusNode = FocusNode();
  final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');

  MobileScannerController? scannerController;
  bool isScanning = true;
  bool showPaymentView = false;
  Account? selectedAccount;
  bool isAccountDropdownExpanded = false;
  Map<String, dynamic>? scannedData;

  @override
  void initState() {
    super.initState();
    amountCtl.initialize();
    scannerController = MobileScannerController(
      facing: CameraFacing.back,
      torchEnabled: false,
      formats: const [BarcodeFormat.qrCode],
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handleInitialTransaction();
    });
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
  }

  @override
  void dispose() {
    amountCtl.dispose();
    messageController.dispose();
    messageFocusNode.dispose();
    scannerController?.dispose();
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
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 16),
            QrModeSwitch(
              isScanning: isScanning,
              onChanged: (value) => setState(() => isScanning = value),
              scanLabel: l.scan,
              createLabel: l.create,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: isScanning
                  ? (showPaymentView
                        ? _buildPaymentView(context, l)
                        : _buildScanner(context))
                  : _buildCreator(context, l, list),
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

  Widget _buildScanner(BuildContext context) {
    final scanArea =
        (MediaQuery.of(context).size.width < 400 ||
            MediaQuery.of(context).size.height < 400)
        ? 150.0
        : 300.0;
    final scanWindow = Rect.fromCenter(
      center: MediaQuery.sizeOf(context).center(
        Offset.fromDirection(
          -pi / 2,
          MediaQuery.of(context).size.height * 0.15,
        ),
      ),
      width: scanArea,
      height: scanArea,
    );
    final scanner = scannerController;
    if (scanner == null) return const SizedBox.shrink();

    return Stack(
      children: [
        MobileScanner(
          controller: scanner,
          scanWindow: scanWindow,
          errorBuilder: (context, error) => ScannerErrorWidget(error: error),
          onDetect: (capture) {
            final String? code = capture.barcodes.firstOrNull?.rawValue;
            if (code != null) _processScannedQR(code);
          },
        ),
        ValueListenableBuilder<MobileScannerState>(
          valueListenable: scanner,
          builder: (context, value, child) =>
              CustomPaint(painter: ScannerOverlay(scanWindow: scanWindow)),
        ),
        Positioned.fill(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    GestureDetector(
                      onTap: () async {
                        final XFile? image = await ImagePicker().pickImage(
                          source: ImageSource.gallery,
                        );
                        if (image == null) return;
                        final BarcodeCapture? barcodes = await scanner
                            .analyzeImage(image.path);
                        final String? code =
                            barcodes?.barcodes.firstOrNull?.rawValue;
                        if (code != null) _processScannedQR(code);
                      },
                      child: SvgPicture.asset(AppIcons.gallery),
                    ),
                    GestureDetector(
                      onTap: scanner.toggleTorch,
                      child: SvgPicture.asset(AppIcons.flashlight),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCreator(
    BuildContext context,
    AppLocalizations l,
    List<Account> accounts,
  ) {
    return Padding(
      padding: const EdgeInsets.all(16),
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
                      Theme.of(context).colorScheme.outline,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    l.qrHint,
                    style: Theme.of(context).textTheme.titleSmall!.copyWith(
                      color: Theme.of(context).colorScheme.outline,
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
              showDialog(
                context: context,
                builder: (context) => Dialog(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SingleChildScrollView(
                      child: PrettyQrView.data(
                        data: _generateQrData(),
                        decoration: const PrettyQrDecoration(
                          image: PrettyQrDecorationImage(
                            image: AssetImage('assets/images/app_icon.png'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
            child: Text(
              l.createQrCode,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Theme.of(context).colorScheme.onPrimary,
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
