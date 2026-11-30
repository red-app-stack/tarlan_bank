import 'package:material_ui/material_ui.dart';

class QrModeSwitch extends StatelessWidget {
  final bool isScanning;
  final ValueChanged<bool> onChanged;
  final String scanLabel;
  final String createLabel;

  const QrModeSwitch({
    super.key,
    required this.isScanning,
    required this.onChanged,
    required this.scanLabel,
    required this.createLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.inverseSurface
              .withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(
          children: [
            AnimatedAlign(
              alignment: isScanning
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                child: Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => onChanged(true),
                    behavior: HitTestBehavior.opaque,
                    child: _option(context, scanLabel, isScanning),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => onChanged(false),
                    behavior: HitTestBehavior.opaque,
                    child: _option(context, createLabel, !isScanning),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _option(BuildContext context, String title, bool isSelected) {
    return AnimatedDefaultTextStyle(
      style: TextStyle(
        color: isSelected
            ? Theme.of(context).colorScheme.onPrimary
            : Theme.of(context).colorScheme.outline,
        fontWeight: FontWeight.bold,
      ),
      duration: const Duration(milliseconds: 200),
      child: Center(child: Text(title)),
    );
  }
}
