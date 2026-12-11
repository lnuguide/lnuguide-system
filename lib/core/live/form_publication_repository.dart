import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'live_backend.dart';
import 'form_submission_counts.dart';

class FormPublication {
  const FormPublication({
    required this.version,
    required this.published,
    this.updatedAt,
    this.status,
  });
  final int version;
  final bool published;
  final DateTime? updatedAt;
  final String? status;
}

abstract class FormPublicationRepository {
  static FormPublicationRepository instance =
      FirebaseFormPublicationRepository();

  Stream<Map<String, FormPublication>> watch();
  Stream<int> watchSubmissionCount(String formId);
  Future<void> changeState({
    required String kind,
    required String draftId,
    required int expectedVersion,
    required String action,
  });
  Future<void> publish({
    required String kind,
    required String draftId,
    required int expectedVersion,
    required List<int> eligibleYears,
    required DateTime deadline,
  });

  Future<void> updateDeadline({
    required String kind,
    required String draftId,
    required int expectedVersion,
    required DateTime deadline,
  });
}

class FirebaseFormPublicationRepository implements FormPublicationRepository {
  @override
  Future<void> updateDeadline({
    required String kind,
    required String draftId,
    required int expectedVersion,
    required DateTime deadline,
  }) async {
    final milliseconds = deadline.millisecondsSinceEpoch;
    final body = await _request({
      'kind': kind,
      'draftId': draftId,
      'expectedVersion': expectedVersion,
      'deadlineAt': milliseconds,
      'action': 'deadline',
    });
    if (body['formId'] != '${kind == 'assessment' ? 'a' : 'e'}_$draftId' ||
        body['version'] != expectedVersion ||
        body['action'] != 'deadline' ||
        body['deadlineAt'] != milliseconds) {
      throw const FormatException('Invalid deadline confirmation.');
    }
  }

  @override
  Stream<Map<String, FormPublication>> watch() => FirebaseFirestore.instance
      .collection('forms')
      .snapshots()
      .map((snapshot) {
        final result = <String, FormPublication>{};
        for (final doc in snapshot.docs) {
          final data = doc.data();
          if (!(doc.id.startsWith('a_') || doc.id.startsWith('e_'))) continue;
          final version = data['version'];
          final published = data['published'];
          if (version is! int || version < 1 || published is! bool) {
            throw const FormatException('Invalid form publication status.');
          }
          result[doc.id] = FormPublication(
            version: version,
            published: published,
            updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
            status: data['status'] as String?,
          );
        }
        return result;
      });

  @override
  Stream<int> watchSubmissionCount(String formId) {
    final versions = FirebaseFirestore.instance
        .collection('forms')
        .doc(formId)
        .collection('versions');
    return watchFormSubmissionTotals(
      versions.snapshots().map(
        (snapshot) => snapshot.docs.map((doc) => doc.id).toList(),
      ),
      (id) => versions
          .doc(id)
          .collection('responses')
          .where('status', isEqualTo: 'submitted')
          .snapshots()
          .map((snapshot) => snapshot.size),
    );
  }

  @override
  Future<void> changeState({
    required String kind,
    required String draftId,
    required int expectedVersion,
    required String action,
  }) async {
    final body = await _request({
      'kind': kind,
      'draftId': draftId,
      'expectedVersion': expectedVersion,
      'action': action,
    });
    if (body['formId'] != '${kind == 'assessment' ? 'a' : 'e'}_$draftId' ||
        body['version'] != expectedVersion ||
        body['action'] != action) {
      throw const FormatException('Invalid form action confirmation.');
    }
  }

  @override
  Future<void> publish({
    required String kind,
    required String draftId,
    required int expectedVersion,
    required List<int> eligibleYears,
    required DateTime deadline,
  }) async {
    final body = await _request({
      'kind': kind,
      'draftId': draftId,
      'expectedVersion': expectedVersion,
      'eligibleYears': eligibleYears,
      'startAt': DateTime.now()
          .subtract(const Duration(minutes: 1))
          .millisecondsSinceEpoch,
      'deadlineAt': deadline.millisecondsSinceEpoch,
    });
    if (body['formId'] != '${kind == 'assessment' ? 'a' : 'e'}_$draftId' ||
        body['version'] != expectedVersion + 1) {
      throw const FormatException('Invalid publication confirmation.');
    }
  }

  Future<Map<String, dynamic>> _request(Map<String, Object> request) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null || token.isEmpty) {
      throw Exception('Please sign in again.');
    }
    final response = await http
        .post(
          LiveBackend.endpoint('form-publication'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(request),
        )
        .timeout(const Duration(seconds: 20));
    final Object? body = jsonDecode(response.body);
    if (body is! Map<String, dynamic>) {
      throw const FormatException('Invalid server response.');
    }
    if (response.statusCode != 200) {
      final message = body['message'];
      throw Exception(
        message is String ? message : 'Could not publish the form.',
      );
    }
    return body;
  }
}
