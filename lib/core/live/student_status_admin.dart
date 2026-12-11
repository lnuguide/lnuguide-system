import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'live_backend.dart';

class StudentStatusAdminException implements Exception {
  const StudentStatusAdminException(this.message);
  final String message;
}

class StudentStatusAudit {
  const StudentStatusAudit({
    required this.actorEmail,
    required this.actorUid,
    required this.previousStatus,
    required this.newStatus,
    required this.reason,
    required this.verificationReference,
    required this.createdAt,
    required this.revocationStatus,
  });

  final String actorEmail, actorUid, previousStatus, newStatus, reason;
  final String? verificationReference, revocationStatus;
  final DateTime createdAt;
}

abstract class StudentStatusAdmin {
  static StudentStatusAdmin instance = HttpStudentStatusAdmin();

  Future<bool> canManageStudentStatus();
  Future<List<StudentStatusAudit>> history(String studentUid);
  Future<void> restrict({
    required String studentUid,
    required String status,
    required String reason,
    required String verificationReference,
  });
}

class HttpStudentStatusAdmin implements StudentStatusAdmin {
  final http.Client _client = http.Client();

  Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, Object> body,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const StudentStatusAdminException('Please sign in again.');
    }
    final token = await user.getIdToken();
    final http.Response response;
    try {
      response = await _client
          .post(
            LiveBackend.endpoint(endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const StudentStatusAdminException(
        'The request timed out. Check the student status before retrying.',
      );
    } on http.ClientException {
      throw const StudentStatusAdminException(
        'Could not connect. Check the student status before retrying.',
      );
    }
    final Object? data;
    try {
      data = jsonDecode(response.body);
    } on FormatException {
      throw const StudentStatusAdminException(
        'The server returned an invalid response.',
      );
    }
    if (data is! Map<String, dynamic>) {
      throw const StudentStatusAdminException(
        'The server returned an invalid response.',
      );
    }
    if (response.statusCode != 200) {
      throw StudentStatusAdminException(
        data['message'] is String
            ? data['message'] as String
            : 'Could not complete the request.',
      );
    }
    return data;
  }

  @override
  Future<bool> canManageStudentStatus() async {
    final result = await _post('guidance-access', {});
    if (result['canManageStudentStatus'] is! bool) {
      throw const StudentStatusAdminException(
        'The server returned invalid permissions.',
      );
    }
    return result['canManageStudentStatus'] as bool;
  }

  @override
  Future<List<StudentStatusAudit>> history(String studentUid) async {
    final result = await _post('student-restriction', {
      'action': 'history',
      'studentUid': studentUid,
    });
    final events = result['events'];
    if (events is! List) {
      throw const StudentStatusAdminException(
        'The server returned invalid status history.',
      );
    }
    final records = <StudentStatusAudit>[];
    for (final event in events) {
      if (event is! Map<String, dynamic> ||
          event['actorEmail'] is! String ||
          event['actorUid'] is! String ||
          event['previousStatus'] is! String ||
          event['newStatus'] is! String ||
          event['reason'] is! String ||
          event['createdAt'] is! num ||
          (event['verificationReference'] != null &&
              event['verificationReference'] is! String) ||
          (event['revocationStatus'] != null &&
              event['revocationStatus'] is! String)) {
        throw const StudentStatusAdminException(
          'The server returned invalid status history.',
        );
      }
      records.add(
        StudentStatusAudit(
          actorEmail: event['actorEmail'] as String,
          actorUid: event['actorUid'] as String,
          previousStatus: event['previousStatus'] as String,
          newStatus: event['newStatus'] as String,
          reason: event['reason'] as String,
          verificationReference: event['verificationReference'] as String?,
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            (event['createdAt'] as num).toInt(),
          ).toLocal(),
          revocationStatus: event['revocationStatus'] as String?,
        ),
      );
    }
    return records;
  }

  @override
  Future<void> restrict({
    required String studentUid,
    required String status,
    required String reason,
    required String verificationReference,
  }) async {
    await _post('student-restriction', {
      'studentUid': studentUid,
      'status': status,
      'reason': reason,
      'verificationReference': verificationReference,
      'recordsVerified': true,
    });
  }
}
