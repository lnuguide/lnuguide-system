import 'package:cloud_firestore/cloud_firestore.dart';

import 'published_form_repository.dart';

class FormSubmission {
  const FormSubmission({
    required this.studentUid,
    required this.response,
    required this.submittedAt,
  });

  final String studentUid;
  final SavedFormResponse response;
  final DateTime? submittedAt;
}

abstract class FormResultsRepository {
  static FormResultsRepository instance = FirestoreFormResultsRepository();

  Stream<List<PublishedForm>> watchVersions(
    String formId,
    PublishedFormKind kind,
  );
  Stream<List<FormSubmission>> watchSubmissions(String formId, int version);
}

class FirestoreFormResultsRepository implements FormResultsRepository {
  @override
  Stream<List<PublishedForm>> watchVersions(
    String formId,
    PublishedFormKind kind,
  ) => FirebaseFirestore.instance
      .collection('forms')
      .doc(formId)
      .collection('versions')
      .snapshots()
      .map((snapshot) {
        final forms = snapshot.docs.map((doc) {
          final version = int.tryParse(doc.id);
          if (version == null ||
              version < 1 ||
              doc.data()['number'] != version) {
            throw const FormatException('Invalid form version.');
          }
          return PublishedForm.fromMap(formId, {
            ...doc.data(),
            'kind': kind.name,
            'published': true,
          });
        }).toList();
        forms.sort((a, b) => b.version.compareTo(a.version));
        return forms;
      });

  @override
  Stream<List<FormSubmission>> watchSubmissions(String formId, int version) =>
      FirebaseFirestore.instance
          .collection('forms')
          .doc(formId)
          .collection('versions')
          .doc('$version')
          .collection('responses')
          .where('status', isEqualTo: 'submitted')
          .snapshots()
          .map((snapshot) {
            final submissions = snapshot.docs.map((doc) {
              final data = doc.data();
              if (data['studentUid'] != doc.id ||
                  (data['submittedAt'] != null &&
                      data['submittedAt'] is! Timestamp)) {
                throw const FormatException('Invalid student submission.');
              }
              return FormSubmission(
                studentUid: doc.id,
                response: SavedFormResponse.fromMap(data),
                submittedAt: (data['submittedAt'] as Timestamp?)?.toDate(),
              );
            }).toList();
            submissions.sort((a, b) {
              final aTime = a.submittedAt;
              final bTime = b.submittedAt;
              final order = aTime == null
                  ? (bTime == null ? 0 : 1)
                  : (bTime == null ? -1 : bTime.compareTo(aTime));
              return order != 0 ? order : a.studentUid.compareTo(b.studentUid);
            });
            return submissions;
          });
}
