import 'package:cloud_firestore/cloud_firestore.dart';

class DirectoryTeacher {
  const DirectoryTeacher({
    required this.code,
    required this.name,
    required this.department,
    required this.subjects,
    this.deleted = false,
  });

  final String code;
  final String name;
  final String department;
  final Map<String, String> subjects;
  final bool deleted;

  factory DirectoryTeacher.fromMap(String id, Map<String, dynamic> data) {
    final subjects = data['subjects'];
    if (data['code'] != id ||
        data['name'] is! String ||
        data['department'] is! String ||
        data['deleted'] is! bool ||
        subjects is! Map ||
        subjects.entries.any((e) => e.key is! String || e.value is! String)) {
      throw const FormatException('Invalid teacher record.');
    }
    return DirectoryTeacher(
      code: id,
      name: data['name'] as String,
      department: data['department'] as String,
      subjects: Map<String, String>.from(subjects),
      deleted: data['deleted'] as bool,
    );
  }
}

abstract class TeacherDirectoryRepository {
  static TeacherDirectoryRepository instance =
      FirestoreTeacherDirectoryRepository();
  Stream<List<DirectoryTeacher>> watch();
  Future<void> save(DirectoryTeacher teacher, {required bool creating});
  Future<void> delete(String code);
}

class TeacherAlreadyExists implements Exception {}

class FirestoreTeacherDirectoryRepository
    implements TeacherDirectoryRepository {
  CollectionReference<Map<String, dynamic>> get _teachers =>
      FirebaseFirestore.instance.collection('teacherDirectory');

  @override
  Stream<List<DirectoryTeacher>> watch() =>
      _teachers.snapshots().map((snapshot) {
        final teachers = snapshot.docs
            .map((doc) => DirectoryTeacher.fromMap(doc.id, doc.data()))
            .where((teacher) => !teacher.deleted)
            .toList();
        teachers.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        return teachers;
      });

  @override
  Future<void> save(DirectoryTeacher teacher, {required bool creating}) async {
    final ref = _teachers.doc(teacher.code);
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (creating && snapshot.exists) throw TeacherAlreadyExists();
      if (!creating &&
          (!snapshot.exists || snapshot.data()?['deleted'] != false)) {
        throw StateError('Teacher is no longer available.');
      }
      final fields = {
        'name': teacher.name.trim(),
        'department': teacher.department.trim(),
        'subjects': teacher.subjects,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (creating) {
        transaction.set(ref, {
          ...fields,
          'code': teacher.code,
          'deleted': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        transaction.update(ref, fields);
      }
    });
  }

  @override
  Future<void> delete(String code) => _teachers.doc(code).update({
    'deleted': true,
    'updatedAt': FieldValue.serverTimestamp(),
  });
}
