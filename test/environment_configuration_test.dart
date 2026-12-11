import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/environment_configuration.dart';
import 'package:lnu_guide/firebase_options.dart';

void main() {
  final isolatedOrigin = Uri.parse(
    'https://lnuguide-invitation-isolated.vercel.app/',
  );
  final productionOrigin = Uri.parse('https://lnuguide.vercel.app/');

  test('isolated web uses only the fixed isolated Firebase project', () {
    final options = EnvironmentConfiguration.isolatedOptions(
      isWeb: true,
      origin: isolatedOrigin,
      isolatedApiKey: EnvironmentConfiguration.isolatedWebApiKey,
    );
    expect(options.projectId, EnvironmentConfiguration.isolatedProject);
    expect(options.appId, EnvironmentConfiguration.isolatedAppId);
    expect(options.apiKey, EnvironmentConfiguration.isolatedWebApiKey);
    expect(options.messagingSenderId, EnvironmentConfiguration.isolatedSenderId);
    expect(options.authDomain, 'lnuguide-invite-test-ad16f2.firebaseapp.com');
    expect(
      options.storageBucket,
      'lnuguide-invite-test-ad16f2.firebasestorage.app',
    );
  });

  test('isolated configuration rejects wrong origins, platforms and keys', () {
    for (final (web, origin, key) in [
      (true, productionOrigin, EnvironmentConfiguration.isolatedWebApiKey),
      (
        true,
        Uri.parse('http://lnuguide-invitation-isolated.vercel.app/'),
        EnvironmentConfiguration.isolatedWebApiKey,
      ),
      (
        true,
        Uri.parse('https://lnuguide-invitation-isolated.vercel.app:444/'),
        EnvironmentConfiguration.isolatedWebApiKey,
      ),
      (false, isolatedOrigin, EnvironmentConfiguration.isolatedWebApiKey),
      (true, isolatedOrigin, ''),
      (true, isolatedOrigin, 'wrong-key'),
      (true, isolatedOrigin, DefaultFirebaseOptions.web.apiKey),
    ]) {
      expect(
        () => EnvironmentConfiguration.isolatedOptions(
          isWeb: web,
          origin: origin,
          isolatedApiKey: key,
        ),
        throwsStateError,
      );
    }
  });

  test('ordinary web build cannot initialize on the isolated site', () {
    expect(
      () => EnvironmentConfiguration.productionOptions(
        isWeb: true,
        origin: isolatedOrigin,
        defaultOptions: DefaultFirebaseOptions.web,
      ),
      throwsStateError,
    );
    expect(
      EnvironmentConfiguration.productionOptions(
        isWeb: true,
        origin: productionOrigin,
        defaultOptions: DefaultFirebaseOptions.web,
      ),
      DefaultFirebaseOptions.web,
    );
    expect(
      EnvironmentConfiguration.productionOptions(
        isWeb: false,
        origin: productionOrigin,
        defaultOptions: DefaultFirebaseOptions.android,
      ),
      DefaultFirebaseOptions.android,
    );
  });
}
