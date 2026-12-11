import 'package:flutter/foundation.dart';

/// Demo-only enrollment verification state shared by Student Web, Student
/// Mobile and Guidance Web. It lives in memory, is not saved anywhere and does
/// not represent real approvals.
enum EnrollmentStatus {
  notSubmitted('Not Submitted'),
  pending('Pending Verification'),
  verified('Verified'),
  rejected('Rejected');

  const EnrollmentStatus(this.label);

  final String label;
}

class EnrollmentRequest {
  const EnrollmentRequest({
    required this.studentId,
    this.status = EnrollmentStatus.notSubmitted,
    this.submittedAt,
    this.qrImage,
    this.loadDocument,
    this.loadFileName,
    this.fileName,
    this.rejectionReason,
    this.reviewedBy,
    this.reviewedAt,
  });

  final String studentId;
  final EnrollmentStatus status;
  final DateTime? submittedAt;
  final Uint8List? qrImage;
  final Uint8List? loadDocument;
  final String? loadFileName;
  final String? fileName;
  final String? rejectionReason;
  final String? reviewedBy;
  final DateTime? reviewedAt;
}

abstract final class EnrollmentVerificationDemoData {
  /// The signed-in demo student (Alex Rivera) is matched to this directory
  /// record so a Student submission appears in Guidance Web.
  static const demoStudentId = 'DEMO-2026-001';

  /// Which student the Student screens show. Demo Mode uses [demoStudentId];
  /// a signed-in student uses their real Student ID.
  static String currentStudentId = demoStudentId;

  static final requests = ValueNotifier<Map<String, EnrollmentRequest>>(
    _seed(),
  );

  static Map<String, EnrollmentRequest> _seed() => {
    'DEMO-2026-002': EnrollmentRequest(
      studentId: 'DEMO-2026-002',
      status: EnrollmentStatus.pending,
      submittedAt: DateTime(2026, 11, 4, 14, 20),
      fileName: 'sample-student-load.png',
    ),
    'DEMO-2026-003': EnrollmentRequest(
      studentId: 'DEMO-2026-003',
      status: EnrollmentStatus.verified,
      submittedAt: DateTime(2026, 10, 28, 9, 5),
      fileName: 'sample-student-load.png',
      reviewedBy: 'Demo reviewer',
      reviewedAt: DateTime(2026, 10, 29, 10, 40),
    ),
    'DEMO-2026-004': EnrollmentRequest(
      studentId: 'DEMO-2026-004',
      status: EnrollmentStatus.rejected,
      submittedAt: DateTime(2026, 10, 30, 16, 10),
      fileName: 'sample-student-load.jpg',
      rejectionReason:
          'The document is blurred. Please upload a clearer Student Load.',
      reviewedBy: 'Demo reviewer',
      reviewedAt: DateTime(2026, 10, 31, 8, 15),
    ),
    'DEMO-2026-005': EnrollmentRequest(
      studentId: 'DEMO-2026-005',
      status: EnrollmentStatus.pending,
      submittedAt: DateTime(2026, 11, 5, 11, 45),
      fileName: 'sample-student-load.png',
    ),
  };

  static EnrollmentRequest forStudent(String studentId) =>
      requests.value[studentId] ?? EnrollmentRequest(studentId: studentId);

  static void _put(EnrollmentRequest request) {
    requests.value = {...requests.value, request.studentId: request};
  }

  /// Students can only submit when nothing is pending or approved.
  static bool submit(String studentId, Uint8List document, String fileName) {
    final status = forStudent(studentId).status;
    if (status == EnrollmentStatus.pending ||
        status == EnrollmentStatus.verified) {
      return false;
    }
    _put(
      EnrollmentRequest(
        studentId: studentId,
        status: EnrollmentStatus.pending,
        submittedAt: DateTime.now(),
        loadDocument: document,
        loadFileName: fileName,
        fileName: fileName,
      ),
    );
    return true;
  }

  /// Only a pending request can be decided, so decisions cannot conflict.
  static bool approve(String studentId, String reviewer) {
    final current = forStudent(studentId);
    if (current.status != EnrollmentStatus.pending) return false;
    _put(
      EnrollmentRequest(
        studentId: studentId,
        status: EnrollmentStatus.verified,
        submittedAt: current.submittedAt,
        qrImage: current.qrImage,
        loadDocument: current.loadDocument,
        loadFileName: current.loadFileName,
        fileName: current.fileName,
        reviewedBy: reviewer,
        reviewedAt: DateTime.now(),
      ),
    );
    return true;
  }

  static bool reject(String studentId, String reason, String reviewer) {
    final current = forStudent(studentId);
    if (current.status != EnrollmentStatus.pending) return false;
    if (reason.trim().isEmpty) return false;
    _put(
      EnrollmentRequest(
        studentId: studentId,
        status: EnrollmentStatus.rejected,
        submittedAt: current.submittedAt,
        qrImage: current.qrImage,
        loadDocument: current.loadDocument,
        loadFileName: current.loadFileName,
        fileName: current.fileName,
        rejectionReason: reason.trim(),
        reviewedBy: reviewer,
        reviewedAt: DateTime.now(),
      ),
    );
    return true;
  }

  static void reset() {
    currentStudentId = demoStudentId;
    requests.value = _seed();
  }

  /// Replaces the preview records with real records from Firestore.
  static void useLive(Map<String, EnrollmentRequest> live, String studentId) {
    currentStudentId = studentId;
    requests.value = live;
  }

  static String formatDateTime(DateTime? value) {
    if (value == null) return '—';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    final period = value.hour >= 12 ? 'PM' : 'AM';
    return '${months[value.month - 1]} ${value.day}, ${value.year} · $hour:$minute $period';
  }
}
