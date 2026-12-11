import 'package:flutter/material.dart';

/// Standard page margins for LNUGuide.
///
/// Phones get tighter, denser margins than larger screens so long forms and
/// lists fit at a 1:1 scale without horizontal clipping. The breakpoint uses
/// the space this widget is actually given, so a page nested inside the mobile
/// shell measures correctly.
class LnuPageLayout extends StatelessWidget {
  const LnuPageLayout({super.key, required this.child, this.maxWidth = 1120});

  final Widget child;
  final double maxWidth;

  /// Below this width the layout uses the phone margins.
  static const compactBreakpoint = 600.0;

  static const compactHorizontalPadding = 16.0;
  static const expandedHorizontalPadding = 32.0;
  static const compactVerticalPadding = 18.0;
  static const expandedVerticalPadding = 28.0;

  static bool isCompact(double width) => width < compactBreakpoint;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = isCompact(constraints.maxWidth);
        final horizontal = compact
            ? compactHorizontalPadding
            : expandedHorizontalPadding;
        final vertical = compact
            ? compactVerticalPadding
            : expandedVerticalPadding;
        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  vertical,
                  horizontal,
                  vertical + bottomInset,
                ),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}
