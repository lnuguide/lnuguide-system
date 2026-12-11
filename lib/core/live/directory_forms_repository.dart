import 'package:cloud_firestore/cloud_firestore.dart';

import 'published_form_repository.dart';

class DirectoryForm {
  const DirectoryForm(this.id, this.kind);
  final String id;
  final PublishedFormKind kind;
}

abstract class DirectoryFormsRepository {
  static DirectoryFormsRepository instance =
      FirestoreDirectoryFormsRepository();
  Stream<List<DirectoryForm>> watchForms();
}

class FirestoreDirectoryFormsRepository implements DirectoryFormsRepository {
  @override
  Stream<List<DirectoryForm>> watchForms() => FirebaseFirestore.instance
      .collection('forms')
      .snapshots()
      .map((snapshot) {
        return snapshot.docs.map((doc) {
          final kind = PublishedFormKind.values
              .where((value) => value.name == doc.data()['kind'])
              .firstOrNull;
          if (kind == null) throw const FormatException('Unknown form kind.');
          return DirectoryForm(doc.id, kind);
        }).toList();
      });
}
