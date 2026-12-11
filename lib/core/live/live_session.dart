import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../demo/communication_demo_data.dart';
import '../../demo/enrollment_verification_data.dart';
import '../../demo/guidance_dashboard_data.dart';
import '../../demo/student_dashboard_data.dart';
import 'auth_service.dart';
import 'community_repository.dart';
import 'student_repository.dart';

/// State of a real (non-demo) signed-in session. The existing verification
/// screens read from `EnrollmentVerificationDemoData`, so this class mirrors
/// the Firestore records into that store.
abstract final class LiveSession {
  static AppUser? user;
  static final roster = ValueNotifier<List<StudentRecord>>(const []);
  static final _qrCache = <String, ({String key, Uint8List bytes})>{};
  static final qrErrors = ValueNotifier<Map<String, String>>(const {});
  static final _loadCache = <String, ({String key, Uint8List bytes})>{};
  static final loadErrors = ValueNotifier<Map<String, String>>(const {});
  static int _sessionGeneration = 0;

  static final emergencyReports = ValueNotifier<List<EmergencyReport>>(
    const [],
  );
  static final feedError = ValueNotifier<String?>(null);
  static final announcementsReady = ValueNotifier<bool>(false);
  static final reportsReady = ValueNotifier<bool>(false);
  static String? _feedUid;
  static final _feedSubs = <StreamSubscription<Object?>>[];

  // Starts the real-time feeds once per signed-in account.
  static void _startFeeds(AppUser who) {
    if (_feedUid == who.uid && _feedSubs.isNotEmpty) return;
    _stopFeeds();
    CommunicationDemoData.liveMode = true;
    _feedUid = who.uid;
    feedError.value = null;
    AnnouncementStore.notifier.value = const [];
    void onError(Object e) =>
        feedError.value = 'Some live data could not load.';
    _feedSubs.add(
      AnnouncementRepository.instance
          .watch(publishedOnly: !who.isGuidance)
          .listen(
            (items) {
              AnnouncementStore.notifier.value = items;
              announcementsReady.value = true;
            },
            onError: (Object error) {
              announcementsReady.value = false;
              onError(error);
            },
          ),
    );
    final reports = who.isGuidance
        ? EmergencyReportRepository.instance.watchAll()
        : EmergencyReportRepository.instance.watchOwn(who.uid);
    _feedSubs.add(
      reports.listen(
        (r) {
          emergencyReports.value = r;
          reportsReady.value = true;
        },
        onError: (Object error) {
          reportsReady.value = false;
          onError(error);
        },
      ),
    );
  }

  static void _stopFeeds() {
    for (final s in _feedSubs) {
      s.cancel();
    }
    _feedSubs.clear();
    _feedUid = null;
    emergencyReports.value = const [];
    announcementsReady.value = false;
    reportsReady.value = false;
  }

  static bool get isLive => user != null;

  static DemoManagedStudent asManaged(StudentRecord r) => DemoManagedStudent(
    uid: r.uid,
    fullName: r.fullName,
    studentId: r.studentId,
    yearLevel: r.yearLabel,
    program: r.program,
    email: r.email,
    contactNumber: r.contactNumber,
    profileCompletion: 1,
    assessments: const [],
  );

  static String _cacheKey(StudentRecord r) =>
      '${r.submittedAt?.millisecondsSinceEpoch}-${r.qrFileName}';

  static Map<String, EnrollmentRequest> _requests(
    List<StudentRecord> records,
  ) => {
    for (final r in records)
      if (r.studentId.isNotEmpty)
        r.studentId: r.toRequest(
          qrImage: _qrCache[r.uid]?.key == _cacheKey(r)
              ? _qrCache[r.uid]!.bytes
              : null,
          loadDocument: _loadCache[r.uid]?.key == _loadKey(r)
              ? _loadCache[r.uid]!.bytes
              : null,
        ),
  };

  static void applyStudent(AppUser signedIn, StudentRecord record) {
    if (user?.uid != signedIn.uid) {
      _sessionGeneration++;
      _qrCache.clear();
      _loadCache.clear();
      loadErrors.value = const {};
      qrErrors.value = const {};
    }
    user = signedIn;
    roster.value = [record];
    if (record.status == EnrollmentStatus.verified) {
      _startFeeds(signedIn);
    } else {
      _stopFeeds();
    }
    EnrollmentVerificationDemoData.useLive(
      _requests([record]),
      record.studentId,
    );
    StudentDashboardDemoData.profileNotifier.value = DemoStudentProfile(
      firstName: record.fullName.trim().split(RegExp(r'\s+')).first,
      fullName: record.fullName,
      program: record.program,
      yearLevel: record.yearLabel,
      studentId: record.studentId,
      email: record.email,
      contactNumber: record.contactNumber,
      homeAddress: record.homeAddress,
      dateOfBirth: record.dateOfBirth,
    );
    if (record.loadFileName != null) {
      unawaited(ensureStudentLoad(record));
    }
  }

  static void applyRoster(AppUser signedIn, List<StudentRecord> records) {
    if (user?.uid != signedIn.uid) {
      _sessionGeneration++;
      _qrCache.clear();
      _loadCache.clear();
      loadErrors.value = const {};
      qrErrors.value = const {};
      GuidanceDashboardDemoData.profileNotifier.value = DemoGuidanceProfile(
        fullName: 'Guidance Personnel',
        role: 'Guidance Personnel',
        email: signedIn.email,
        contactNumber: '',
      );
    }

    user = signedIn;
    roster.value = records;
    _startFeeds(signedIn);
    EnrollmentVerificationDemoData.useLive(_requests(records), '');
  }

  static String _loadKey(StudentRecord r) =>
      '${r.submittedAt?.millisecondsSinceEpoch}-${r.loadFileName}';

  static Future<void> ensureStudentLoad(StudentRecord record) async {
    if (record.loadFileName == null) return;
    final key = _loadKey(record);
    if (_loadCache[record.uid]?.key == key) return;
    final generation = _sessionGeneration;
    bool isCurrent() =>
        generation == _sessionGeneration &&
        roster.value.any(
          (current) => current.uid == record.uid && _loadKey(current) == key,
        );
    if (!isCurrent()) return;
    loadErrors.value = Map.of(loadErrors.value)..remove(record.uid);
    try {
      final bytes = await StudentRepository.instance.loadStudentLoad(
        record.uid,
      );
      if (!isCurrent()) return;
      if (bytes == null) throw StateError('Student Load not found');
      final current = roster.value.firstWhere((r) => r.uid == record.uid);
      _loadCache[record.uid] = (key: key, bytes: bytes);
      EnrollmentVerificationDemoData.requests.value = {
        ...EnrollmentVerificationDemoData.requests.value,
        current.studentId: current.toRequest(loadDocument: bytes),
      };
    } catch (error) {
      if (!isCurrent()) return;
      debugPrint('Could not load Student Load: $error');
      loadErrors.value = {
        ...loadErrors.value,
        record.uid: 'Could not load the Student Load. Try again.',
      };
    }
  }

  /// Loads the QR image on demand, so lists stay light.
  static Future<void> ensureQr(StudentRecord record) async {
    final key = _cacheKey(record);
    if (_qrCache[record.uid]?.key == key) return;
    final generation = _sessionGeneration;
    bool isCurrent() =>
        generation == _sessionGeneration &&
        roster.value.any(
          (current) => current.uid == record.uid && _cacheKey(current) == key,
        );
    if (!isCurrent()) return;
    qrErrors.value = Map.of(qrErrors.value)..remove(record.uid);
    try {
      final bytes = await StudentRepository.instance.loadQr(record.uid);
      if (!isCurrent()) return;
      if (bytes == null) {
        qrErrors.value = {
          ...qrErrors.value,
          record.uid: 'No submitted QR image was found.',
        };
        return;
      }
      final current = roster.value.firstWhere((r) => r.uid == record.uid);
      _qrCache[record.uid] = (key: key, bytes: bytes);
      EnrollmentVerificationDemoData.requests.value = {
        ...EnrollmentVerificationDemoData.requests.value,
        current.studentId: current.toRequest(qrImage: bytes),
      };
    } catch (error) {
      if (!isCurrent()) return;
      debugPrint('Could not load enrollment QR: $error');
      qrErrors.value = {
        ...qrErrors.value,
        record.uid: 'Could not load the submitted QR image. Try again.',
      };
    }
  }

  static void clear() {
    _sessionGeneration++;
    _stopFeeds();
    CommunicationDemoData.liveMode = false;
    if (user != null) AnnouncementStore.reset();
    user = null;
    roster.value = const [];
    _qrCache.clear();
    _loadCache.clear();
    loadErrors.value = const {};
    qrErrors.value = const {};
    EnrollmentVerificationDemoData.reset();
    StudentDashboardDemoData.resetProfile();
    GuidanceDashboardDemoData.resetProfile();
  }

  /// Leaves every pushed screen and signs out; the session gate then shows
  /// the login page.
  static Future<void> signOut(BuildContext context) async {
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.isFirst);
    await AuthService.instance.signOut();
  }
}
