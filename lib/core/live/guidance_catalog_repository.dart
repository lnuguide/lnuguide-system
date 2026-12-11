import 'package:cloud_firestore/cloud_firestore.dart';

class TeacherAssignment {
  const TeacherAssignment({
    required this.id,
    required this.teacherName,
    required this.teacherCode,
    required this.subjectName,
    required this.subjectCode,
    required this.collegeDepartment,
    required this.program,
    required this.assignedYearLevel,
    required this.archived,
  });

  final String id;
  final String teacherName;
  final String teacherCode;
  final String subjectName;
  final String subjectCode;
  final String collegeDepartment;
  final String program;
  final int assignedYearLevel;
  final bool archived;

  factory TeacherAssignment.fromMap(String id, Map<String, dynamic> data) =>
      TeacherAssignment(
        id: id,
        teacherName: data['teacherName'] as String,
        teacherCode: data['teacherCode'] as String,
        subjectName: data['subjectName'] as String,
        subjectCode: data['subjectCode'] as String,
        collegeDepartment: data['collegeDepartment'] as String,
        program: data['program'] as String,
        assignedYearLevel: data['assignedYearLevel'] as int,
        archived: data['archived'] as bool,
      );
}

class AssessmentCategory {
  const AssessmentCategory({
    required this.id,
    required this.name,
    required this.archived,
  });

  final String id;
  final String name;
  final bool archived;
}

abstract class GuidanceCatalogRepository {
  static GuidanceCatalogRepository instance =
      FirestoreGuidanceCatalogRepository();

  Stream<List<TeacherAssignment>> watchTeachers();
  Stream<List<AssessmentCategory>> watchCategories();
  Future<void> saveTeacher(
    TeacherAssignment teacher, {
    required String authorEmail,
  });
  Future<void> archiveTeacher(String id, bool archived);
  Future<void> saveCategory(
    AssessmentCategory category, {
    required String authorEmail,
  });
  Future<void> archiveCategory(String id, bool archived);
}

class FirestoreGuidanceCatalogRepository implements GuidanceCatalogRepository {
  FirestoreGuidanceCatalogRepository({FirebaseFirestore? firestore})
    : _db = firestore;

  final FirebaseFirestore? _db;
  FirebaseFirestore get _firestore => _db ?? FirebaseFirestore.instance;

  @override
  Stream<List<TeacherAssignment>> watchTeachers() =>
      _firestore.collection('teacherAssignments').snapshots().map((snapshot) {
        final items = snapshot.docs
            .map((doc) => TeacherAssignment.fromMap(doc.id, doc.data()))
            .toList();
        items.sort(
          (a, b) => a.teacherName.toLowerCase().compareTo(
            b.teacherName.toLowerCase(),
          ),
        );
        return items;
      });

  @override
  Stream<List<AssessmentCategory>> watchCategories() =>
      _firestore.collection('assessmentCategories').snapshots().map((snapshot) {
        final items = snapshot.docs
            .map(
              (doc) => AssessmentCategory(
                id: doc.id,
                name: doc.data()['name'] as String,
                archived: doc.data()['archived'] as bool,
              ),
            )
            .toList();
        items.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        return items;
      });

  @override
  Future<void> saveTeacher(
    TeacherAssignment teacher, {
    required String authorEmail,
  }) async {
    final data = {
      'teacherName': teacher.teacherName.trim(),
      'teacherCode': teacher.teacherCode.trim(),
      'subjectName': teacher.subjectName.trim(),
      'subjectCode': teacher.subjectCode.trim(),
      'collegeDepartment': teacher.collegeDepartment.trim(),
      'program': teacher.program.trim(),
      'assignedYearLevel': teacher.assignedYearLevel,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    final collection = _firestore.collection('teacherAssignments');
    if (teacher.id.isEmpty) {
      await collection.add({
        ...data,
        'archived': false,
        'createdBy': authorEmail,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await collection.doc(teacher.id).update(data);
    }
  }

  @override
  Future<void> archiveTeacher(String id, bool archived) =>
      _firestore.collection('teacherAssignments').doc(id).update({
        'archived': archived,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> saveCategory(
    AssessmentCategory category, {
    required String authorEmail,
  }) async {
    final collection = _firestore.collection('assessmentCategories');
    final data = {
      'name': category.name.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (category.id.isEmpty) {
      await collection.add({
        ...data,
        'archived': false,
        'createdBy': authorEmail,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await collection.doc(category.id).update(data);
    }
  }

  @override
  Future<void> archiveCategory(String id, bool archived) =>
      _firestore.collection('assessmentCategories').doc(id).update({
        'archived': archived,
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
