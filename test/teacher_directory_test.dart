import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/evaluation_draft_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/student_status_admin.dart';
import 'package:lnu_guide/core/live/teacher_directory_repository.dart';
import 'package:lnu_guide/features/guidance/presentation/teacher_directory_page.dart';
import 'package:lnu_guide/features/guidance/presentation/student_directory_page.dart';
import 'package:lnu_guide/shared/widgets/lnu_shell_scope.dart';
import 'package:lnu_guide/features/guidance/presentation/evaluation_drafts_page.dart';

import 'evaluation_drafts_test.dart' show FakeEvaluationDrafts;

class FakeTeachers implements TeacherDirectoryRepository {
  final updates = StreamController<List<DirectoryTeacher>>.broadcast();
  final teachers = <DirectoryTeacher>[
    const DirectoryTeacher(
      code: 'T01',
      name: 'Maria Santos',
      department: 'Science',
      subjects: {'M01': 'Math', 'M02': 'Statistics'},
    ),
  ];
  @override
  Stream<List<DirectoryTeacher>> watch() async* {
    yield List.of(teachers);
    yield* updates.stream;
  }

  @override
  Future<void> save(DirectoryTeacher teacher, {required bool creating}) async {
    if (creating && teachers.any((t) => t.code == teacher.code)) {
      throw TeacherAlreadyExists();
    }
    teachers.removeWhere((t) => t.code == teacher.code);
    teachers.add(teacher);
    updates.add(List.of(teachers));
  }

  @override
  Future<void> delete(String code) async {
    teachers.removeWhere((t) => t.code == code);
    updates.add(List.of(teachers));
  }
}

class FakeStudentStatusAdmin implements StudentStatusAdmin {
  @override
  Future<bool> canManageStudentStatus() async => false;

  @override
  Future<List<StudentStatusAudit>> history(String studentUid) =>
      throw UnsupportedError('Status history is not used in this test.');

  @override
  Future<void> restrict({
    required String studentUid,
    required String status,
    required String reason,
    required String verificationReference,
  }) => throw UnsupportedError('Status changes are not used in this test.');
}

void main() {
  final original = TeacherDirectoryRepository.instance;
  final originalStatusAdmin = StudentStatusAdmin.instance;
  late FakeTeachers fake;
  setUp(() {
    fake = FakeTeachers();
    TeacherDirectoryRepository.instance = fake;
    StudentStatusAdmin.instance = FakeStudentStatusAdmin();
    LiveSession.user = const AppUser(
      uid: 'g',
      email: 'g@example.com',
      role: 'guidance',
    );
  });
  tearDown(() {
    TeacherDirectoryRepository.instance = original;
    StudentStatusAdmin.instance = originalStatusAdmin;
    LiveSession.clear();
    fake.updates.close();
  });

  testWidgets('search, details, edit, duplicate and delete', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TeacherDirectoryPage()));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search teachers'),
      'statistics',
    );
    await tester.pump();
    expect(find.text('Maria Santos'), findsOneWidget);
    await tester.tap(find.text('Maria Santos'));
    await tester.pumpAndSettle();
    expect(find.text('M02 · Statistics'), findsWidgets);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Teacher actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Teacher actions'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(PopupMenuItem<String>),
        matching: find.text('View Details'),
      ),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextButton, 'View Details'), findsNothing);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Edit').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Teacher Name'),
      'Updated Teacher',
    );
    await tester.ensureVisible(find.text('Save Teacher'));
    await tester.tap(find.text('Save Teacher'));
    await tester.pumpAndSettle();
    expect(fake.teachers.single.name, 'Updated Teacher');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.tap(find.text('Add Teacher'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Teacher Name'),
      'Other Teacher',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Teacher Code/ID'),
      't01',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Department'),
      'Science',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject'),
      'Math',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject Code'),
      'M01',
    );
    await tester.ensureVisible(find.text('Save Teacher'));
    await tester.tap(find.text('Save Teacher'));
    await tester.pumpAndSettle();
    expect(
      find.text('This teacher code is already in use or reserved.'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Teacher actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Teacher actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('No teachers added yet.'), findsOneWidget);
  });

  testWidgets('selecting a subject fills evaluation teacher fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: EvaluationDraftEditorPage()),
    );
    await tester.tap(find.text('Select from Teacher Directory'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('M02 · Statistics'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(
            find.widgetWithText(TextFormField, 'Teacher name'),
          )
          .controller!
          .text,
      'Maria Santos',
    );
    expect(
      tester
          .widget<TextFormField>(
            find.widgetWithText(TextFormField, 'Teacher code/ID'),
          )
          .controller!
          .text,
      'T01',
    );
    expect(
      tester
          .widget<TextFormField>(find.widgetWithText(TextFormField, 'Subject'))
          .controller!
          .text,
      'Statistics',
    );
    expect(
      tester
          .widget<TextFormField>(
            find.widgetWithText(TextFormField, 'Subject code'),
          )
          .controller!
          .text,
      'M02',
    );
    expect(
      tester
          .widget<TextFormField>(
            find.widgetWithText(TextFormField, "Teacher's department"),
          )
          .controller!
          .text,
      'Science',
    );
  });

  testWidgets('teacher selection searches every identity field on mobile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: EvaluationDraftEditorPage()),
    );
    await tester.tap(find.text('Select from Teacher Directory'));
    await tester.pumpAndSettle();
    final search = find.widgetWithText(
      TextField,
      'Search teachers or subjects',
    );
    for (final term in ['maria', 't01', 'statistics', 'm02']) {
      await tester.enterText(search, term);
      await tester.pumpAndSettle();
      expect(find.text('Maria Santos'), findsWidgets);
    }
    await tester.enterText(search, 'no match');
    await tester.pumpAndSettle();
    expect(
      find.text('No teachers or subjects match your search.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('adds a teacher with multiple unique subjects', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TeacherDirectoryPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Teacher'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Teacher Name'),
      'New Teacher',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Teacher Code/ID'),
      't02',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Department'),
      'Humanities',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject'),
      'History',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject Code'),
      'h01',
    );
    await tester.tap(find.text('Add subject'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject').last,
      'Literature',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject Code').last,
      'h01',
    );
    await tester.ensureVisible(find.text('Save Teacher'));
    await tester.tap(find.text('Save Teacher'));
    await tester.pumpAndSettle();
    expect(find.text('Each subject code must be unique.'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject Code').last,
      'h02',
    );
    await tester.tap(find.text('Save Teacher'));
    await tester.pumpAndSettle();
    expect(fake.teachers.last.code, 'T02');
    expect(fake.teachers.last.subjects, {
      'H01': 'History',
      'H02': 'Literature',
    });
  });

  testWidgets('selected teacher and subject persist in evaluation draft', (
    tester,
  ) async {
    final oldDrafts = EvaluationDraftRepository.instance;
    final drafts = FakeEvaluationDrafts();
    EvaluationDraftRepository.instance = drafts;
    addTearDown(() {
      EvaluationDraftRepository.instance = oldDrafts;
      drafts.updates.close();
    });
    await tester.pumpWidget(
      const MaterialApp(home: EvaluationDraftEditorPage()),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Evaluation title'),
      'Teacher review',
    );
    await tester.tap(find.text('Select from Teacher Directory'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('M02 · Statistics'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save draft'));
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(drafts.drafts.single.teacherCode, 'T01');
    expect(drafts.drafts.single.subjectCode, 'M02');
    expect(drafts.drafts.single.instructor, 'Maria Santos');
  });

  testWidgets('teacher directory fits a narrow screen', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: TeacherDirectoryPage()));
    await tester.pumpAndSettle();
    expect(find.text('Maria Santos'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final scrollbar = tester.widget<Scrollbar>(find.byType(Scrollbar));
    expect(scrollbar.thumbVisibility, isTrue);
    expect(scrollbar.controller!.position.maxScrollExtent, greaterThan(0));
    await tester.drag(
      find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal &&
            widget.controller == scrollbar.controller,
      ),
      const Offset(-250, 0),
    );
    await tester.pumpAndSettle();
    expect(scrollbar.controller!.offset, greaterThan(0));
  });

  testWidgets('desktop directory has a paginated table', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (var i = 0; i < 10; i++) {
      fake.teachers.add(
        DirectoryTeacher(
          code: 'T${i + 2}',
          name: 'Teacher $i',
          department: 'Science',
          subjects: const {'M01': 'Math'},
        ),
      );
    }
    await tester.pumpWidget(const MaterialApp(home: TeacherDirectoryPage()));
    await tester.pumpAndSettle();
    expect(find.text('Teacher Code/ID'), findsOneWidget);
    expect(find.text('1–5 of 11'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    expect(find.text('6–10 of 11'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    expect(find.text('11–11 of 11'), findsOneWidget);
    expect(find.text('Teacher 9'), findsOneWidget);
  });

  testWidgets('directory tabs switch in place without losing student filters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: LnuShellScope(child: StudentDirectoryPage())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Student and Teacher Directory'), findsOneWidget);
    expect(find.text('Verify Enrollment'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Search students'),
      'example',
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Teacher Directory'));
    await tester.pumpAndSettle();
    expect(find.text('Maria Santos'), findsOneWidget);
    expect(find.text('Verify Enrollment'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Search students'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextField, 'Search teachers'),
      'statistics',
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Student Directory'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Search students'))
          .controller!
          .text,
      'example',
    );
    expect(find.text('Maria Santos'), findsNothing);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Teacher Directory'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Search teachers'))
          .controller!
          .text,
      'statistics',
    );
  });

  testWidgets('directory tabs are usable on mobile', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: StudentDirectoryPage()));
    await tester.pumpAndSettle();
    expect(find.text('Verify Enrollment'), findsOneWidget);
    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, 'Teacher Directory'),
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Teacher Directory'));
    await tester.pumpAndSettle();
    expect(find.text('Maria Santos'), findsOneWidget);
    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, 'Student Directory'),
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Student Directory'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Search students'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
