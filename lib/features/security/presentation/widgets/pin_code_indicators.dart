import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/features/security/presentation/widgets/pin_shake.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

/// Fixed-height slot: dots swap to the countdown without moving the keypad
/// or the Forgot-code button.
class PinCodeIndicators extends StatelessWidget {
  final int length;
  final String entered;
  final bool ready;
  final bool locked;
  final Duration remaining;
  final Animation<double> shake;

  const PinCodeIndicators({
    super.key,
    required this.length,
    required this.entered,
    required this.ready,
    required this.locked,
    required this.remaining,
    required this.shake,
  });

  @override
  Widget build(BuildContext context) {
    if (!ready) return const SizedBox(height: 40);
    final theme = Theme.of(context);
    return SizedBox(
      height: 40,
      child: Center(
        child: locked
            ? _LockoutTimer(remaining: remaining)
            : AnimatedBuilder(
                animation: shake,
                builder: (context, child) => Transform.translate(
                  offset: Offset(pinShakeOffset(shake.value), 0),
                  child: child,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    length,
                    (index) => Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: index < entered.length
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant,
                          width: 1.5,
                        ),
                        color: index < entered.length
                            ? theme.colorScheme.primary
                            : Colors.transparent,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _LockoutTimer extends StatelessWidget {
  final Duration remaining;
  const _LockoutTimer({required this.remaining});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final seconds = remaining.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final time = hours > 0
        ? '${hours.toString().padLeft(2, '0')}:$minutes:$seconds'
        : '$minutes:$seconds';
    return Text(
      l.auCodeLocked(time),
      textAlign: TextAlign.center,
      style: theme.textTheme.titleMedium?.copyWith(
        color: theme.colorScheme.primary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
