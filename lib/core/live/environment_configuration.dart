import 'package:firebase_core/firebase_core.dart';

abstract final class EnvironmentConfiguration {
  static const isolatedProject = 'lnuguide-invite-test-ad16f2';
  static const isolatedHost = 'lnuguide-invitation-isolated.vercel.app';
  static const isolatedAppId = '1:507296052463:web:1a206d97f5d9a9bb3c971a';
  static const isolatedSenderId = '507296052463';
  static const isolatedWebApiKey = 'AIzaSyAPIBrjJfVBih0oLC-9Br1Ew3Z6a0mwEDk';

  static FirebaseOptions isolatedOptions({
    required bool isWeb,
    required Uri origin,
    required String isolatedApiKey,
  }) {
    if (!isWeb ||
        origin.scheme != 'https' ||
        origin.host.toLowerCase() != isolatedHost ||
        origin.hasPort ||
        isolatedApiKey != isolatedWebApiKey) {
      throw StateError('Invalid isolated web environment configuration.');
    }
    return FirebaseOptions(
      apiKey: isolatedApiKey,
      appId: isolatedAppId,
      messagingSenderId: isolatedSenderId,
      projectId: isolatedProject,
      authDomain: '$isolatedProject.firebaseapp.com',
      storageBucket: '$isolatedProject.firebasestorage.app',
    );
  }

  static FirebaseOptions productionOptions({
    required bool isWeb,
    required Uri origin,
    required FirebaseOptions defaultOptions,
  }) {
    if (isWeb && origin.host.toLowerCase() == isolatedHost) {
      throw StateError('The isolated site requires an isolated build.');
    }
    return defaultOptions;
  }
}
