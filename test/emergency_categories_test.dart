import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/demo/emergency_report_demo_data.dart';
import 'package:lnu_guide/features/emergency/presentation/emergency_report_live_page.dart';
import 'package:lnu_guide/features/emergency/presentation/emergency_report_preview_page.dart';

const categories = [
  'Bullying or Cyberbullying',
  'Academic Stress or Burnout',
  'Mental Health or Emotional Crisis',
  'Family or Personal Problems',
  'Peer Conflict or Harassment',
  'Discrimination or Unfair Treatment',
  'Campus Safety Concerns',
  'Threats, Violence, or Abuse',
  'Other Urgent Student Concerns',
];

void main() {
  test('the shared category list matches the requested choices', () {
    expect(EmergencyReportDemoData.categories, categories);
  });

  for (final live in [false, true]) {
    testWidgets(
      '${live ? 'Live' : 'Demo'} dropdown shows all categories on narrow screens',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: live
                ? const EmergencyReportLivePage()
                : const EmergencyReportPreviewPage(),
          ),
        );
        final dropdown = find.byType(DropdownButtonFormField<String>);
        await tester.ensureVisible(dropdown);
        final button = tester.widget<DropdownButton<String>>(
          find.descendant(
            of: dropdown,
            matching: find.byType(DropdownButton<String>),
          ),
        );
        expect(button.items!.map((item) => item.value).toList(), categories);
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        await tester.dragUntilVisible(
          find.text(categories.last),
          find.byType(Scrollable).last,
          const Offset(0, -180),
        );
        await tester.tap(find.text(categories.last).last);
        await tester.pumpAndSettle();
        expect(find.text(categories.last), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
