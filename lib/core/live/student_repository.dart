import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../demo/enrollment_verification_data.dart';
import 'auth_service.dart';
import 'student_account_status.dart';
import 'student_load.dart';

const yearLevelLabels = [
  '1st Year',
  '2nd Year',
  '3rd Year',
  '4th Year',
  '5th Year',
];

class StudentRepositoryException implements Exception {
  const StudentRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class StudentProfileInput {
  const StudentProfileInput({
    required this.studentId,
    required this.fullName,
    required this.contactNumber,
    required this.college,
    required this.program,
    required this.yearLevel,
  });

  final String studentId;
  final String fullName;
  final String contactNumber;
  final String college;
  final String program;
  final int yearLevel;
}

class StudentRecord {
  const StudentRecord({
    required this.uid,
    required this.studentId,
    required this.fullName,
    required this.email,
    required this.contactNumber,
    required this.college,
    required this.program,
    required this.yearLevel,
    required this.status,
    this.accountStatusOverride,
    this.submittedAt,
    this.qrFileName,
    this.loadFileName,
    this.rejectionReason,
    this.reviewedBy,
    this.reviewedAt,
    this.homeAddress = '',
    this.dateOfBirth,
  });

  final String uid;
  final String studentId;
  final String fullName;
  final String email;
  final String contactNumber;
  final String college;
  final String program;
  final int yearLevel;
  final EnrollmentStatus status;
  final StudentAccountStatus? accountStatusOverride;
  StudentAccountStatus get accountStatus =>
      accountStatusOverride ??
      (status == EnrollmentStatus.verified
          ? StudentAccountStatus.active
          : StudentAccountStatus.pending);
  final DateTime? submittedAt;
  final String? qrFileName;
  final String? loadFileName;
  final String? rejectionReason;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String homeAddress;
  final DateTime? dateOfBirth;

  String get yearLabel => yearLevelLabels[(yearLevel - 1).clamp(0, 4)];

  EnrollmentRequest toRequest({Uint8List? qrImage, Uint8List? loadDocument}) =>
      EnrollmentRequest(
        studentId: studentId,
        status: status,
        submittedAt: submittedAt,
        qrImage: qrImage,
        loadDocument: loadDocument,
        loadFileName: loadFileName,
        fileName: qrFileName,
        rejectionReason: rejectionReason,
        reviewedBy: reviewedBy,
        reviewedAt: reviewedAt,
      );

  factory StudentRecord.fromMap(String uid, Map<String, dynamic> data) {
    DateTime? time(Object? value) => value is Timestamp ? value.toDate() : null;
    final statusName = data['status'] as String? ?? 'notSubmitted';
    final verificationStatus = switch (statusName) {
      'pending' => EnrollmentStatus.pending,
      'verified' => EnrollmentStatus.verified,
      'rejected' => EnrollmentStatus.rejected,
      _ => EnrollmentStatus.notSubmitted,
    };
    return StudentRecord(
      uid: uid,
      studentId: data['studentId'] as String? ?? '',
      fullName: data['fullName'] as String? ?? '',
      email: data['email'] as String? ?? '',
      contactNumber: data['contactNumber'] as String? ?? '',
      college: data['college'] as String? ?? '',
      program: data['program'] as String? ?? '',
      yearLevel: (data['yearLevel'] as num?)?.toInt() ?? 1,
      status: verificationStatus,
      accountStatusOverride: StudentAccountStatus.fromRecord(
        data,
        verificationStatus,
      ),
      submittedAt: time(data['submittedAt']),
      qrFileName: data['qrFileName'] as String?,
      loadFileName: data['loadFileName'] as String?,
      rejectionReason: data['rejectionReason'] as String?,
      reviewedBy: data['reviewedBy'] as String?,
      reviewedAt: time(data['reviewedAt']),
      homeAddress: data['homeAddress'] as String? ?? '',
      dateOfBirth: data['dateOfBirth'] is Timestamp
          ? (data['dateOfBirth'] as Timestamp).toDate().toUtc()
          : null,
    );
  }
}

abstract class StudentRepository {
  // Replaceable so tests can run without Firebase.
  static StudentRepository instance = FirestoreStudentRepository();

  Stream<StudentRecord?> watchOwn(String uid);
  Stream<List<StudentRecord>> watchAll();
  Future<void> saveProfile(
    AppUser user,
    StudentProfileInput input, {
    String? previousStudentId,
  });
  Future<void> submitQr(AppUser user, Uint8List bytes, String fileName);
  Future<Uint8List?> loadQr(String uid);
  Future<void> submitStudentLoad(
    AppUser user,
    Uint8List bytes,
    String fileName,
  );
  Future<Uint8List?> loadStudentLoad(String uid);
  Future<void> decide({
    required String uid,
    required bool approve,
    String? reason,
    required String reviewerEmail,
  });
}

class FirestoreStudentRepository implements StudentRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  StudentRepositoryException _friendly(Object error) {
    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return const StudentRepositoryException(
          'This action was not allowed. The Student ID may already be registered, or the request was already decided.',
        );
      }
      if (error.code == 'unavailable') {
        return const StudentRepositoryException(
          'No connection. Check your internet and try again.',
        );
      }
    }
    if (error is StudentRepositoryException) return error;
    return const StudentRepositoryException(
      'Something went wrong. Please try again.',
    );
  }

  @override
  Stream<StudentRecord?> watchOwn(String uid) => _db
      .collection('students')
      .doc(uid)
      .snapshots()
      .map(
        (snap) => snap.exists ? StudentRecord.fromMap(uid, snap.data()!) : null,
      );

  @override
  Stream<List<StudentRecord>> watchAll() => _db
      .collection('students')
      .snapshots()
      .map(
        (snap) =>
            snap.docs
                .map((doc) => StudentRecord.fromMap(doc.id, doc.data()))
                .toList()
              ..sort(
                (a, b) => a.fullName.toLowerCase().compareTo(
                  b.fullName.toLowerCase(),
                ),
              ),
      );

  @override
  Future<void> saveProfile(
    AppUser user,
    StudentProfileInput input, {
    String? previousStudentId,
  }) async {
    final studentId = input.studentId.trim();
    final batch = _db.batch();
    final studentRef = _db.collection('students').doc(user.uid);
    final profile = {
      'studentId': studentId,
      'fullName': input.fullName.trim(),
      'contactNumber': input.contactNumber.trim(),
      'college': input.college,
      'program': input.program.trim(),
      'yearLevel': input.yearLevel,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (previousStudentId != studentId) {
      if (previousStudentId != null) {
        batch.delete(_db.collection('studentIds').doc(previousStudentId));
      }
      batch.set(_db.collection('studentIds').doc(studentId), {'uid': user.uid});
    }
    if (previousStudentId == null) {
      batch.set(studentRef, {
        ...profile,
        'email': user.email,
        'status': 'notSubmitted',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      batch.update(studentRef, profile);
    }
    try {
      await batch.commit();
    } catch (error) {
      throw _friendly(error);
    }
  }

  @override
  Future<void> submitStudentLoad(
    AppUser user,
    Uint8List bytes,
    String fileName,
  ) async {
    final problem = validateStudentLoad(fileName, bytes);
    if (problem != null) throw StudentRepositoryException(problem);
    final batch = _db.batch();
    final ref = _db.collection('studentLoads').doc(user.uid);
    final encoded = base64Encode(bytes);
    final count =
        (encoded.length + studentLoadChunkSize - 1) ~/ studentLoadChunkSize;
    for (var i = 0; i < studentLoadMaxChunks; i++) {
      final chunk = ref.collection('chunks').doc('$i');
      if (i < count) {
        final start = i * studentLoadChunkSize;
        final end = (start + studentLoadChunkSize).clamp(0, encoded.length);
        batch.set(chunk, {
          'dataBase64': encoded.substring(start, end),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        batch.delete(chunk);
      }
    }
    batch.set(ref, {
      'chunkCount': count,
      'encodedLength': encoded.length,
      'sizeBytes': bytes.length,
      'fileName': fileName,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_db.collection('students').doc(user.uid), {
      'status': 'pending',
      'submittedAt': FieldValue.serverTimestamp(),
      'loadFileName': fileName,
      'updatedAt': FieldValue.serverTimestamp(),
      'rejectionReason': FieldValue.delete(),
      'reviewedBy': FieldValue.delete(),
      'reviewedAt': FieldValue.delete(),
    });
    try {
      await batch.commit();
    } catch (error) {
      throw _friendly(error);
    }
  }

  @override
  Future<Uint8List?> loadStudentLoad(String uid) async {
    try {
      final data = (await _db.collection('studentLoads').doc(uid).get()).data();
      if (data == null) return null;
      if (data['dataBase64'] is String) {
        return base64Decode(data['dataBase64'] as String);
      }
      final count = data['chunkCount'];
      final encodedLength = data['encodedLength'];
      final size = data['sizeBytes'];
      if (count is! int ||
          count < 1 ||
          count > studentLoadMaxChunks ||
          encodedLength is! int ||
          size is! int ||
          size < 1 ||
          size > studentLoadMaxBytes) {
        throw const FormatException('Invalid Student Load metadata');
      }
      final ref = _db.collection('studentLoads').doc(uid).collection('chunks');
      final chunks = await Future.wait([
        for (var i = 0; i < count; i++) ref.doc('$i').get(),
      ]);
      final buffer = StringBuffer();
      for (final chunk in chunks) {
        final content = chunk.data()?['dataBase64'];
        if (content is! String ||
            content.isEmpty ||
            chunk.data()?['updatedAt'] != data['updatedAt']) {
          throw const FormatException('Missing Student Load data');
        }
        buffer.write(content);
      }
      final encoded = buffer.toString();
      if (encoded.length != encodedLength) {
        throw const FormatException('Incomplete Student Load data');
      }
      final bytes = base64Decode(encoded);
      if (bytes.length != size) {
        throw const FormatException('Invalid Student Load size');
      }
      return bytes;
    } catch (error) {
      throw _friendly(error);
    }
  }

  @override
  Future<void> submitQr(AppUser user, Uint8List bytes, String fileName) async {
    throw const StudentRepositoryException(
      'QR uploads are no longer supported.',
    );
  }

  @override
  Future<Uint8List?> loadQr(String uid) async {
    try {
      final snap = await _db.collection('qrUploads').doc(uid).get();
      final data = snap.data();
      if (data == null) return null;
      return base64Decode(data['imageBase64'] as String);
    } catch (error) {
      throw _friendly(error);
    }
  }

  @override
  Future<void> decide({
    required String uid,
    required bool approve,
    String? reason,
    required String reviewerEmail,
  }) async {
    try {
      await _db.collection('students').doc(uid).update({
        'status': approve ? 'verified' : 'rejected',
        if (!approve) 'rejectionReason': reason!.trim(),
        'reviewedBy': reviewerEmail,
        'reviewedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw _friendly(error);
    }
  }
}
