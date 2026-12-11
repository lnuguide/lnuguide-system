import '../../demo/enrollment_verification_data.dart';

enum StudentAccountStatus {
  pending,
  active,
  inactive,
  graduated,
  transferred;

  String get label => switch (this) {
    pending => 'Pending',
    active => 'Active',
    inactive => 'Inactive',
    graduated => 'Graduated',
    transferred => 'Transferred',
  };

  bool get isRestricted =>
      this == inactive || this == graduated || this == transferred;

  /// Older records have only the separate enrollment verification status.
  static StudentAccountStatus fromRecord(
    Map<String, dynamic> data,
    EnrollmentStatus verificationStatus,
  ) {
    if (!data.containsKey('accountStatus')) {
      return verificationStatus == EnrollmentStatus.verified
          ? StudentAccountStatus.active
          : StudentAccountStatus.pending;
    }
    return switch (data['accountStatus']) {
      'pending' => StudentAccountStatus.pending,
      'active' => StudentAccountStatus.active,
      'inactive' => StudentAccountStatus.inactive,
      'graduated' => StudentAccountStatus.graduated,
      'transferred' => StudentAccountStatus.transferred,
      _ => throw const FormatException('Invalid student account status.'),
    };
  }
}
