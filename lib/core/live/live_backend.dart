import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import 'environment_configuration.dart';

/// Connects the app to Firebase and the OTP service. When initialisation fails
/// (for example in widget tests) [ready] stays false and sign-in reports that
/// the service is unavailable instead of pretending to work.
abstract final class LiveBackend {
  static bool ready = false;

  static const _productionHost = 'https://lnuguide.vercel.app';
  static const _isolated = bool.fromEnvironment('LNUGUIDE_ISOLATED');
  static const _isolatedApiKey = String.fromEnvironment(
    'LNUGUIDE_ISOLATED_API_KEY',
  );

  static Uri endpoint(String name) {
    if (_isolated) {
      EnvironmentConfiguration.isolatedOptions(
        isWeb: kIsWeb,
        origin: Uri.base,
        isolatedApiKey: _isolatedApiKey,
      );
    }
    return kIsWeb
        ? Uri.base.resolve('/api/$name')
        : Uri.parse('$_productionHost/api/$name');
  }

  static Future<void> init() async {
    try {
      await Firebase.initializeApp(
        options: _isolated
            ? EnvironmentConfiguration.isolatedOptions(
                isWeb: kIsWeb,
                origin: Uri.base,
                isolatedApiKey: _isolatedApiKey,
              )
            : EnvironmentConfiguration.productionOptions(
                isWeb: kIsWeb,
                origin: Uri.base,
                defaultOptions: DefaultFirebaseOptions.currentPlatform,
              ),
      );
      ready = true;
    } catch (error) {
      debugPrint('Firebase initialisation failed: $error');
      ready = false;
    }
  }
}
