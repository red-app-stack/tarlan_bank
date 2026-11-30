import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/features/transactions/presentation/widgets/lookup_identity_row.dart';
import 'package:tarlan_bank/features/transactions/providers/transfer_ui_providers.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

class RecipientIdentity extends StatelessWidget {
  const RecipientIdentity({super.key, required this.state, required this.show});

  final TransferLookupState state;
  final bool show;

  @override
  Widget build(BuildContext context) {
    if (!show) {
      return const LookupIdentityRow(
        phase: LookupPhase.empty,
        fallbackText: '',
      );
    }
    final l = AppLocalizations.of(context);
    final recipient = state.recipient;

    if (state.pending) {
      return const LookupIdentityRow(
        phase: LookupPhase.loading,
        fallbackText: '',
      );
    }
    if (state.blocked || recipient == null) {
      return LookupIdentityRow(
        phase: LookupPhase.notFound,
        fallbackText: l.recipientLookupLimited,
      );
    }
    return LookupIdentityRow(
      phase: LookupPhase.found,
      fullName: recipient.fullName,
      initials: recipient.initials,
      fallbackText: '',
    );
  }
}
