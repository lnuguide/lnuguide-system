import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/features/communications/presentation/guidance_announcements_page.dart';
import 'package:lnu_guide/features/guidance/presentation/assessment_management_preview_page.dart';
import 'package:lnu_guide/features/guidance/presentation/emergency_reports_live_page.dart';
import 'package:lnu_guide/features/guidance/presentation/emergency_reports_preview_page.dart';

void main() {
  for (final width in [320.0, 375.0, 390.0, 430.0]) {
    testWidgets('Guidance page headers match at $width px', (tester) async {
      LiveSession.clear();
      addTearDown(LiveSession.clear);
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Future<(double, double?)> header(
        Widget page,
        String title,
      ) async {
        await tester.pumpWidget(MaterialApp(home: page));
        await tester.pumpAndSettle();
        final bar = tester.widget<AppBar>(find.byType(AppBar).first);
        final text = bar.title! as Text;
        expect(text.data, title);
        final titleFinder = find.descendant(
          of: find.byType(AppBar).first,
          matching: find.text(title),
        );
        final bounds = tester.getRect(titleFinder);
        final barBounds = tester.getRect(find.byType(AppBar).first);
        expect(bounds.top, greaterThanOrEqualTo(barBounds.top));
        expect(bounds.bottom, lessThanOrEqualTo(barBounds.bottom));
        expect(
          tester.renderObject<RenderParagraph>(titleFinder).didExceedMaxLines,
          isFalse,
        );
        expect(tester.takeException(), isNull);
        return (bar.toolbarHeight!, text.style?.fontSize);
      }

      final reference = await header(
        const AssessmentManagementPreviewPage(),
        'Manage Assessments and Evaluations',
      );
      expect(
        await header(const GuidanceAnnouncementsPage(), 'Announcements'),
        reference,
      );
      expect(
        await header(const EmergencyReportsPreviewPage(), 'Emergency Support'),
        reference,
      );
      expect(
        await header(const EmergencyReportsLivePage(), 'Emergency Support'),
        reference,
      );
    });
  }
}
