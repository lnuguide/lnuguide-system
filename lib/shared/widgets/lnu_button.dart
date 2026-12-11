import 'package:flutter/material.dart';

enum LnuButtonVariant { primary, secondary, text }

class LnuButton extends StatelessWidget {
  const LnuButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = LnuButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final LnuButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final child = isLoading
        ? Semantics(
            label: 'Loading preview',
            child: const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        : icon == null
        ? Text(label)
        : Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [Icon(icon, size: 18), Text(label)],
          );
    final effectiveOnPressed = isLoading ? null : onPressed;

    final button = switch (variant) {
      LnuButtonVariant.primary => FilledButton(
        onPressed: effectiveOnPressed,
        child: child,
      ),
      LnuButtonVariant.secondary => OutlinedButton(
        onPressed: effectiveOnPressed,
        child: child,
      ),
      LnuButtonVariant.text => TextButton(
        onPressed: effectiveOnPressed,
        child: child,
      ),
    };

    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
