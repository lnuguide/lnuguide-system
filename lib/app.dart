import 'package:flutter/material.dart';

import 'core/settings/app_settings.dart';
import 'core/theme/app_theme.dart';
import 'core/live/live_backend.dart';
import 'features/auth/presentation/login_page.dart';
import 'features/auth/presentation/session_gate.dart';

class LnuGuideApp extends StatelessWidget {
  const LnuGuideApp({super.key, this.settings, this.home});

  // Tests can pass their own settings; the app uses the shared instance.
  final AppSettings? settings;

  // Tests can open a specific screen instead of the login page.
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    final appSettings = settings ?? AppSettings.instance;

    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => MaterialApp(
        title: 'LNUGuide',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.light,
        theme: AppTheme.build(
          highContrast: appSettings.highContrast,
          largerTargets: appSettings.largerTargets,
        ),
        darkTheme: AppTheme.build(
          brightness: Brightness.dark,
          highContrast: appSettings.highContrast,
          largerTargets: appSettings.largerTargets,
        ),
        builder: (context, child) {
          final media = MediaQuery.of(context);
          // Multiplies the device's own text size by the in-app choice.
          final systemScale = media.textScaler.scale(14) / 14;
          return MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(
                systemScale * appSettings.textSize.scale,
              ),
            ),
            child: child!,
          );
        },
        home:
            home ??
            (LiveBackend.ready ? const SessionGate() : const LoginPage()),
      ),
    );
  }
}
