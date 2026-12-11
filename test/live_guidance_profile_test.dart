import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/guidance_profile_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/features/guidance/presentation/live_guidance_profile_page.dart';

class _Profiles implements GuidanceProfileRepository {
  final updates = StreamController<GuidanceProfile?>.broadcast();
  GuidanceProfile? saved;
  bool fail = false;
  GuidanceProfile? initial;
  @override
  Stream<GuidanceProfile?> watch(String uid) async* {
    yield initial;
    yield* updates.stream;
  }

  @override
  Future<void> save(String uid, GuidanceProfile profile) async {
    if (fail) throw StateError('offline');
    saved = profile;
    updates.add(profile);
  }
}

void main() {
  testWidgets('guidance can save real profile and see failures', (
    tester,
  ) async {
    final old = GuidanceProfileRepository.instance;
    final repository = _Profiles();
    GuidanceProfileRepository.instance = repository;
    LiveSession.user = const AppUser(
      uid: 'g',
      email: 'g@example.com',
      role: 'guidance',
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await repository.updates.close();
      GuidanceProfileRepository.instance = old;
      LiveSession.user = null;
    });
    await tester.pumpWidget(const MaterialApp(home: LiveGuidanceProfilePage()));
    await tester.pumpAndSettle();
    expect(find.text('g@example.com'), findsNWidgets(2));
    expect(find.text('Guidance Office'), findsOneWidget);
    await tester.ensureVisible(find.text('Edit profile'));
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Alex Smith',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Employee ID'),
      'G-1',
    );
    repository.fail = true;
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save your profile'), findsOneWidget);
    repository.fail = false;
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(repository.saved!.fullName, 'Alex Smith');
    expect(repository.saved!.employeeId, 'G-1');
    expect(find.text('Alex Smith'), findsNWidgets(2));
  });

  for (final size in [
    const Size(320, 700),
    const Size(768, 1024),
    const Size(1280, 900),
  ]) {
    testWidgets('profile adapts to ${size.width.toInt()}px', (tester) async {
      final old = GuidanceProfileRepository.instance;
      final repository = _Profiles()
        ..initial = const GuidanceProfile(
          fullName: 'Alex Smith',
          employeeId: 'G-1',
          contactNumber: '09171234567',
          position: 'Counselor',
          photoBase64: '',
        );
      GuidanceProfileRepository.instance = repository;
      LiveSession.user = const AppUser(
        uid: 'g',
        email: 'g@example.com',
        role: 'guidance',
      );
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await repository.updates.close();
        GuidanceProfileRepository.instance = old;
        LiveSession.user = null;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        const MaterialApp(home: LiveGuidanceProfilePage()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alex Smith'), findsWidgets);
      expect(find.text('Personal information'), findsOneWidget);
      expect(find.text('Office & account'), findsOneWidget);
      for (final label in ['Position', 'Account status', 'Date joined']) {
        expect(find.text(label), findsNothing);
      }
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Edit profile'));
      await tester.pumpAndSettle();
      expect(find.text('Profile picture'), findsOneWidget);
      expect(find.text('Position'), findsNothing);
      await tester.ensureVisible(find.text('Save changes'));
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(repository.saved!.position, 'Counselor');
      expect(tester.takeException(), isNull);
    });
  }
}
