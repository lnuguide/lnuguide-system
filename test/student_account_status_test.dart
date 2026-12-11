import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/student_account_status.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';

void main() {
  test('legacy verification records map without changing their status', () {
    for (final (raw, expectedVerification, expectedAccount) in [
      (
        'notSubmitted',
        EnrollmentStatus.notSubmitted,
        StudentAccountStatus.pending,
      ),
      ('pending', EnrollmentStatus.pending, StudentAccountStatus.pending),
      ('rejected', EnrollmentStatus.rejected, StudentAccountStatus.pending),
      ('verified', EnrollmentStatus.verified, StudentAccountStatus.active),
    ]) {
      final record = StudentRecord.fromMap('student', {'status': raw});
      expect(record.status, expectedVerification);
      expect(record.accountStatus, expectedAccount);
    }
  });

  test('explicit account status is independent of verification status', () {
    for (final status in StudentAccountStatus.values) {
      final record = StudentRecord.fromMap('student', {
        'status': 'verified',
        'accountStatus': status.name,
      });
      expect(record.status, EnrollmentStatus.verified);
      expect(record.accountStatus, status);
      expect(
        status.isRestricted,
        status == StudentAccountStatus.inactive ||
            status == StudentAccountStatus.graduated ||
            status == StudentAccountStatus.transferred,
      );
    }
  });

  test('invalid explicit account status fails validation', () {
    for (final value in [null, '', 'unknown', 123]) {
      expect(
        () => StudentRecord.fromMap('student', {
          'status': 'verified',
          'accountStatus': value,
        }),
        throwsFormatException,
      );
    }
  });
}
