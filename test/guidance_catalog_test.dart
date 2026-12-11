import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/guidance_catalog_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/features/guidance/presentation/guidance_catalog_page.dart';

class FakeCatalog implements GuidanceCatalogRepository {
  final teachers = <TeacherAssignment>[];
  final categories = <AssessmentCategory>[];
  final teacherUpdates = StreamController<List<TeacherAssignment>>.broadcast();
  final categoryUpdates =
      StreamController<List<AssessmentCategory>>.broadcast();
  bool failSave = false;

  @override
  Stream<List<TeacherAssignment>> watchTeachers() async* {
    yield List.of(teachers);
    yield* teacherUpdates.stream;
  }

  @override
  Stream<List<AssessmentCategory>> watchCategories() async* {
    yield List.of(categories);
    yield* categoryUpdates.stream;
  }

  @override
  Future<void> saveTeacher(
    TeacherAssignment teacher, {
    required String authorEmail,
  }) async {
    if (failSave) throw StateError('offline');
    final item = TeacherAssignment(
      id: teacher.id.isEmpty ? 'one' : teacher.id,
      teacherName: teacher.teacherName,
      teacherCode: teacher.teacherCode,
      subjectName: teacher.subjectName,
      subjectCode: teacher.subjectCode,
      collegeDepartment: teacher.collegeDepartment,
      program: teacher.program,
      assignedYearLevel: teacher.assignedYearLevel,
      archived: teacher.archived,
    );
    teachers.removeWhere((value) => value.id == item.id);
    teachers.add(item);
    teacherUpdates.add(List.of(teachers));
  }

  @override
  Future<void> archiveTeacher(String id, bool archived) async {
    final teacher = teachers.singleWhere((value) => value.id == id);
    await saveTeacher(
      TeacherAssignment(
        id: teacher.id,
        teacherName: teacher.teacherName,
        teacherCode: teacher.teacherCode,
        subjectName: teacher.subjectName,
        subjectCode: teacher.subjectCode,
        collegeDepartment: teacher.collegeDepartment,
        program: teacher.program,
        assignedYearLevel: teacher.assignedYearLevel,
        archived: archived,
      ),
      authorEmail: '',
    );
  }

  @override
  Future<void> saveCategory(
    AssessmentCategory category, {
    required String authorEmail,
  }) async {
    if (failSave) throw StateError('offline');
    final item = AssessmentCategory(
      id: category.id.isEmpty ? 'one' : category.id,
      name: category.name,
      archived: category.archived,
    );
    categories.removeWhere((value) => value.id == item.id);
    categories.add(item);
    categoryUpdates.add(List.of(categories));
  }

  @override
  Future<void> archiveCategory(String id, bool archived) async {
    final item = categories.singleWhere((value) => value.id == id);
    await saveCategory(
      AssessmentCategory(id: id, name: item.name, archived: archived),
      authorEmail: '',
    );
  }
}

void main() {
  final original = GuidanceCatalogRepository.instance;
  late FakeCatalog fake;

  setUp(() {
    fake = FakeCatalog();
    GuidanceCatalogRepository.instance = fake;
    LiveSession.user = const AppUser(
      uid: 'g',
      email: 'g@gmail.com',
      role: 'guidance',
    );
  });

  tearDown(() {
    GuidanceCatalogRepository.instance = original;
    LiveSession.clear();
    fake.teacherUpdates.close();
    fake.categoryUpdates.close();
  });

  testWidgets('creates and archives a teacher assignment', (tester) async {
    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: GuidanceCatalogPage(teachers: true)),
    );
    await tester.pumpAndSettle();
    expect(find.text('No teacher assignments yet.'), findsOneWidget);
    await tester.tap(find.text('Add teacher assignment'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Select a year level.'), findsOneWidget);
    for (final (index, value) in [
      'Teacher',
      'T01',
      'Subject',
      'S01',
      'College',
      'Program',
    ].indexed) {
      await tester.enterText(find.byType(TextFormField).at(index), value);
    }
    await tester.ensureVisible(find.text('Assigned year level'));
    await tester.tap(find.text('Assigned year level'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Year 3').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(fake.teachers.single.assignedYearLevel, 3);
    expect(fake.teachers.single.subjectCode, 'S01');
    expect(find.text('Teacher'), findsOneWidget);
    await tester.tap(find.byTooltip('Teacher actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    expect(fake.teachers.single.archived, isTrue);
    expect(find.textContaining('Archived'), findsOneWidget);
  });

  testWidgets('category creation and save errors are visible', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: GuidanceCatalogPage(teachers: false)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Interest');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(fake.categories.single.name, 'Interest');
    expect(find.text('Interest'), findsOneWidget);
    fake.failSave = true;
    await tester.tap(find.text('Create category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Other');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not update records. Please try again.'),
      findsOneWidget,
    );
    expect(fake.categories.length, 1);
  });
}
