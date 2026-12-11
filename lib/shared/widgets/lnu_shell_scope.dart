import 'package:flutter/widgets.dart';

/// Tells a page that the surrounding shell already shows the page title,
/// back button and account actions, so the page can skip its own app bar.
class LnuShellScope extends InheritedWidget {
  const LnuShellScope({super.key, required super.child});

  static bool hidesAppBar(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LnuShellScope>() != null;

  @override
  bool updateShouldNotify(LnuShellScope oldWidget) => false;
}
