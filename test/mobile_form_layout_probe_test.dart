import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/demo/student_assessment_data.dart';
import 'package:lnu_guide/features/student/presentation/assessment_preview_page.dart';

void main() {
  testWidgets('assessment form fits phone widths', (tester) async {
    for (final width in [320.0, 390.0]) {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          home: AssessmentPreviewPage(
            assessment: StudentAssessmentDemoData.byId('interest'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'overview $width');

      await tester.tap(find.textContaining('Start').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'questions $width');
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('evaluation form fits phone widths', (tester) async {
    final evaluation = StudentAssessmentDemoData.evaluationsFor('3rd Year').first;
    for (final width in [320.0, 390.0]) {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(home: AssessmentPreviewPage(assessment: evaluation)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'eval overview $width');

      await tester.tap(find.textContaining('Start').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'eval questions $width');
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
