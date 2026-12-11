import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/theme/app_colors.dart';
import 'package:lnu_guide/core/theme/app_theme.dart';
import 'package:lnu_guide/demo/guidance_dashboard_data.dart';
import 'package:lnu_guide/features/guidance/presentation/guidance_dashboard_page.dart';
import 'package:lnu_guide/features/guidance/presentation/web/guidance_web_header.dart';
import 'package:lnu_guide/features/guidance/presentation/web/guidance_web_home.dart';
import 'package:lnu_guide/features/student/presentation/web/student_web_top_bar.dart';

const _metrics = [
  DemoGuidanceMetric(
    title: 'Registered students',
    value: '2',
    description: 'Verified students',
    icon: Icons.people_outline,
    color: Colors.red,
    milestone: 'UI-M5',
  ),
  DemoGuidanceMetric(
    title: 'Unverified students',
    value: '1',
    description: 'Students not verified',
    icon: Icons.person_search_outlined,
    color: Colors.red,
    milestone: 'UI-M5',
  ),
  DemoGuidanceMetric(
    title: 'Assessment submissions',
    value: '2',
    description: 'Submitted responses',
    icon: Icons.assignment_outlined,
    color: Colors.blue,
    milestone: 'UI-M6',
  ),
  DemoGuidanceMetric(
    title: 'Teacher evaluation submissions',
    value: '2',
    description: 'Submitted responses',
    icon: Icons.assignment_outlined,
    color: Colors.blue,
    milestone: 'UI-M6',
  ),
  DemoGuidanceMetric(
    title: 'Unread messages',
    value: '0',
    description: 'Messages awaiting reading',
    icon: Icons.message_outlined,
    color: Colors.orange,
    milestone: 'UI-M7',
  ),
  DemoGuidanceMetric(
    title: 'Published announcements',
    value: '4',
    description: 'Published items',
    icon: Icons.campaign_outlined,
    color: Colors.green,
    milestone: 'UI-M8',
  ),
  DemoGuidanceMetric(
    title: 'Emergency Support',
    value: '2',
    description: 'Reports received',
    icon: Icons.health_and_safety_outlined,
    color: Colors.red,
    milestone: 'UI-M10',
  ),
];

void main() {
  testWidgets(
    'Guidance profile menu uses neutral styling and retains actions',
    (tester) async {
      LiveSession.clear();
      addTearDown(LiveSession.clear);
      final unread = ValueNotifier<int>(0);
      addTearDown(unread.dispose);
      final selected = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: GuidanceWebHeader(
              selectedDestination: 0,
              messageUnread: unread,
              notificationUnread: unread,
              onNavigate: (_) {},
              onMessages: () {},
              onBell: () {},
              onProfile: () => selected.add('profile'),
              onSettings: () => selected.add('settings'),
              onExit: () => selected.add('exit'),
            ),
          ),
        ),
      );
      final popup = tester.widget<PopupMenuButton<String>>(
        find.byType(PopupMenuButton<String>),
      );
      expect(popup.color, Colors.white);
      expect(popup.surfaceTintColor, Colors.transparent);
      expect(popup.elevation, 6);
      expect(
        (popup.shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(14),
      );

      for (final label in ['Profile', 'Settings', 'Exit demo']) {
        await tester.tap(find.byTooltip('Profile menu'));
        await tester.pumpAndSettle();
        final item = find.text(label);
        expect(item, findsOneWidget);
        final itemContext = tester.element(item);
        expect(
          Theme.of(itemContext).hoverColor,
          LnuPalette.light.text.withValues(alpha: 0.06),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: tester.getCenter(item));
        await mouse.moveTo(tester.getCenter(item));
        await tester.pumpAndSettle();
        await mouse.removePointer();
        await tester.tap(item);
        await tester.pumpAndSettle();
      }
      expect(selected, ['profile', 'settings', 'exit']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Guidance cards fall back to one column when necessary', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(250, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GuidanceWebHome(
            profile: GuidanceDashboardDemoData.defaultProfile,
            metrics: _metrics,
            onMetric: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text(_metrics[1].title)).dy,
      greaterThan(tester.getTopLeft(find.text(_metrics[0].title)).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Guidance cards and welcome text wrap at larger text sizes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const profile = DemoGuidanceProfile(
      fullName: 'Alexandra Catherine Santos Rivera',
      role: 'Guidance Personnel',
      email: 'alex@example.edu',
      contactNumber: '',
    );
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
        home: Scaffold(
          body: GuidanceWebHome(
            profile: profile,
            metrics: _metrics,
            onMetric: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final label in [
      'Good day, ${profile.fullName}',
      ..._metrics.map((metric) => metric.title),
    ]) {
      final text = find.text(label);
      await tester.ensureVisible(text);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(text).maxLines, isNull);
      expect(
        tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
        isFalse,
      );
    }
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 375.0, 390.0, 430.0]) {
    testWidgets('Guidance cards fit and remain actionable at $width px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final selected = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GuidanceWebHome(
              profile: GuidanceDashboardDemoData.defaultProfile,
              metrics: _metrics,
              onMetric: (metric) => selected.add(metric.title),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final first = find.text(_metrics[0].title);
      final second = find.text(_metrics[1].title);
      expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
      expect(
        tester.getTopLeft(second).dx,
        greaterThan(tester.getTopLeft(first).dx),
      );

      for (final metric in _metrics) {
        final title = find.text(metric.title);
        final description = find.text(metric.description).first;
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        final titleWidget = tester.widget<Text>(title);
        expect(titleWidget.maxLines, isNull);
        expect(
          tester.renderObject<RenderParagraph>(title).didExceedMaxLines,
          isFalse,
        );
        final descriptionWidget = tester.widget<Text>(description);
        expect(descriptionWidget.maxLines, isNull);
        expect(
          tester.renderObject<RenderParagraph>(description).didExceedMaxLines,
          isFalse,
        );
        await tester.tap(title);
        await tester.pump();
      }
      expect(selected, _metrics.map((metric) => metric.title));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Guidance uses one mobile navigation at $width px', (
      tester,
    ) async {
      LiveSession.clear();
      addTearDown(LiveSession.clear);
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
      await tester.pumpAndSettle();
      expect(find.byType(GuidanceWebHeader), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byTooltip('Inbox'), findsOneWidget);
      expect(find.byTooltip('Notifications'), findsOneWidget);
      expect(find.byTooltip('Student and Teacher Directory'), findsOneWidget);
      final brand = tester.getRect(find.byType(LnuWebBrand));
      final messages = tester.getRect(find.byTooltip('Inbox'));
      final notifications = tester.getRect(find.byTooltip('Notifications'));
      final profile = tester.getRect(find.byTooltip('Profile menu'));
      expect(brand.left, closeTo(12, 0.1));
      expect(profile.right, closeTo(width - 12, 0.1));
      expect(messages.center.dy, closeTo(profile.center.dy, 0.1));
      expect(notifications.center.dy, closeTo(profile.center.dy, 0.1));
      expect(brand.right, lessThan(messages.left));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Profile menu'));
      await tester.pumpAndSettle();
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(
        tester.getRect(find.text('Settings')).right,
        lessThanOrEqualTo(width),
      );
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(5, 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Student and Teacher Directory'));
      await tester.pumpAndSettle();
      expect(find.byType(GuidanceWebHeader), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      final directoryTitle = find.text('Student and Teacher Directory');
      expect(directoryTitle, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(directoryTitle).didExceedMaxLines,
        isFalse,
      );
      final titleBounds = tester.getRect(directoryTitle);
      final appBarBounds = tester.getRect(find.byType(AppBar).last);
      expect(titleBounds.top, greaterThanOrEqualTo(appBarBounds.top));
      expect(titleBounds.bottom, lessThanOrEqualTo(appBarBounds.bottom));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Manage Assessments and Evaluations'));
      await tester.pumpAndSettle();
      final assessmentTitle = find.text('Manage Assessments and Evaluations');
      expect(assessmentTitle, findsOneWidget);
      final assessmentBounds = tester.getRect(assessmentTitle);
      final assessmentAppBar = tester.getRect(find.byType(AppBar).last);
      expect(assessmentBounds.top, greaterThanOrEqualTo(assessmentAppBar.top));
      expect(
        assessmentBounds.bottom,
        lessThanOrEqualTo(assessmentAppBar.bottom),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
