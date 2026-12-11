import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/app.dart';
import 'package:lnu_guide/core/theme/app_theme.dart';
import 'package:lnu_guide/features/auth/presentation/login_page.dart';
import 'package:lnu_guide/core/settings/app_settings.dart';
import 'package:lnu_guide/features/settings/presentation/settings_page.dart';
import 'package:lnu_guide/demo/student_assessment_data.dart';
import 'package:lnu_guide/demo/messaging_demo_data.dart';
import 'package:lnu_guide/demo/communication_demo_data.dart';
import 'package:lnu_guide/demo/guidance_dashboard_data.dart';
import 'package:lnu_guide/shared/utils/external_link.dart';
import 'package:lnu_guide/features/guidance/presentation/guidance_dashboard_page.dart';
import 'package:lnu_guide/features/guidance/presentation/assessment_management_preview_page.dart';
import 'package:lnu_guide/features/guidance/presentation/emergency_reports_preview_page.dart';
import 'package:lnu_guide/features/guidance/presentation/guidance_profile_preview_page.dart';
import 'package:lnu_guide/features/guidance/presentation/student_directory_page.dart';
import 'package:lnu_guide/features/messaging/presentation/messaging_page.dart';
import 'package:lnu_guide/features/communications/presentation/guidance_announcements_page.dart';
import 'package:lnu_guide/features/communications/presentation/notifications_page.dart';
import 'package:lnu_guide/features/communications/presentation/student_announcements_page.dart';
import 'package:lnu_guide/features/student/presentation/assessment_preview_page.dart';
import 'package:lnu_guide/features/student/presentation/student_dashboard_page.dart';
import 'package:lnu_guide/features/student/presentation/student_profile_page.dart';
import 'package:lnu_guide/demo/student_dashboard_data.dart';
import 'package:lnu_guide/features/emergency/presentation/emergency_report_preview_page.dart';
import 'package:lnu_guide/shared/widgets/lnu_hover_navigation.dart';
import 'package:lnu_guide/features/student/presentation/web/student_web_home.dart';
import 'package:lnu_guide/shared/widgets/lnu_likert_scale.dart';
import 'package:material_symbols_icons/symbols.dart';

const _tinyPng = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0xF8,
  0xFF,
  0xFF,
  0x3F,
  0x00,
  0x05,
  0xFE,
  0x02,
  0xFE,
  0xA7,
  0x35,
  0x81,
  0x84,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

void main() {
  testWidgets('login page shows branding and email sign-in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const LnuGuideApp());

    expect(find.text('LNUGuide'), findsOneWidget);
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Student Demo'), findsNothing);
    expect(find.text('Guidance Personnel Demo'), findsNothing);
  });

  testWidgets('guidance mobile header opens staff messages', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    expect(find.byType(Drawer), findsNothing);
    expect(find.text('Student and Teacher Directory'), findsNothing);
    expect(find.byTooltip('Student and Teacher Directory'), findsOneWidget);
    expect(find.byTooltip('Notifications'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.byTooltip('Inbox'));
    await tester.pumpAndSettle();

    // Phones call the conversation list "Inbox" and show no separate title bar.
    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('Student conversations'), findsNothing);
    expect(find.byTooltip('Student and Teacher Directory'), findsOneWidget);
    await tester.tap(find.byTooltip('Dashboard'));
    await tester.pumpAndSettle();

    expect(find.text('Registered students'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidance desktop has icon nav row and no sidebar', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.pumpAndSettle();
    expect(find.byType(LnuHoverNavigation), findsNothing);
    expect(find.byTooltip('Expand navigation'), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    for (final tip in [
      'Dashboard',
      'Student and Teacher Directory',
      'Manage Assessments and Evaluations',
      'Announcements',
      'Emergency Support',
      'Inbox',
      'Notifications',
    ]) {
      expect(find.byTooltip(tip), findsOneWidget, reason: tip);
    }

    await tester.tap(find.byTooltip('Student and Teacher Directory'));
    await tester.pumpAndSettle();
    expect(find.text('Alex Rivera'), findsOneWidget);
    await tester.tap(find.byTooltip('Dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Registered students'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidance mobile notifications occupy a full route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.byTooltip('Inbox'), findsNothing);
    expect(find.byType(NotificationsPage), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Inbox'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidance bell panel opens and marks notifications read', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.textContaining('new)'), findsOneWidget);
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(find.textContaining('new)'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('read receipts show Seen on latest outgoing message only', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Inbox'));
    await tester.pumpAndSettle();
    expect(find.text('Conversations'), findsWidgets);
    expect(find.textContaining('Seen'), findsOneWidget);
    expect(find.textContaining('Delivered'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('login layout fits a phone-width viewport', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [const Size(320, 740), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(const LnuGuideApp());
      await tester.pumpAndSettle();

      expect(find.text('Welcome Back'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Viewport $size');
    }
  });

  testWidgets('login layout fits a desktop-width viewport', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final width in [900.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(const LnuGuideApp());
      await tester.pumpAndSettle();

      expect(find.text('Welcome Back'), findsOneWidget);
      expect(
        find.text(
          'A welcoming space to explore student wellbeing and guidance resources.',
        ),
        findsNothing,
      );
      expect(find.text('Student-centered support'), findsNothing);
      expect(find.text('A private and supportive experience'), findsNothing);
      // The form sits in the right-hand panel beside the illustrated panel.
      expect(
        tester.getCenter(find.byType(Card).first).dx,
        greaterThan(width * 0.55),
      );
      expect(find.text('Download for Android'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('student mobile header holds the web actions and no bottom bar', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byTooltip('Emergency Support'), findsOneWidget);
    for (final tab in [
      'Dashboard',
      'Direct Messaging',
      'Notifications',
      'Profile',
    ]) {
      expect(find.byTooltip(tab), findsOneWidget);
    }
    expect(find.byTooltip('Profile menu'), findsNothing);
    expect(find.text('Emergency Support'), findsNothing);
    expect(find.text('Recent announcements'), findsNothing);
    expect(find.text('Guidance & support'), findsNothing);

    await tester.tap(find.byTooltip('Emergency Support'));
    await tester.pumpAndSettle();
    expect(find.text('Emergency Support'), findsWidgets);
    await tester.tap(find.byTooltip('Back to dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back, Alex'), findsOneWidget);

    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    // The shell bar is the only page title on phones.
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Your profile'), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.byTooltip('Dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back, Alex'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student mobile bell shows combined updates and filters', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.byTooltip('Direct Messaging'), findsNothing);
    expect(find.text('Updates'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Mark all as read'), findsOneWidget);
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Direct Messaging'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student mobile all notifications stays full screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All notifications'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsPage), findsOneWidget);
    expect(find.byTooltip('Direct Messaging'), findsNothing);
    expect(find.text('Notifications'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Direct Messaging'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student mobile guidance assistant is FAQ-only and floats', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('chatbot'), findsNothing);
    await tester.tap(find.byTooltip('Guidance Assistant'));
    await tester.pumpAndSettle();
    expect(find.text('Guidance FAQs · Demo content'), findsOneWidget);
    await tester.tap(find.text('How do the assessments work?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sample assessments'), findsOneWidget);
    await tester.tap(find.byTooltip('Close assistant'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Guidance Assistant'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student web navigation rail and profile menu are available', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byTooltip('Guidance chatbot'), findsNothing);
    await tester.tap(find.byTooltip('Profile menu'));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Notifications'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Alex Rivera'), findsOneWidget);
    expect(find.text('Profile completion'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back, Alex'), findsOneWidget);
    await tester.tap(find.byTooltip('Direct Messaging'));
    await tester.pumpAndSettle();
    expect(find.text('Conversations'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back, Alex'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student desktop has one header row, brand and no sidebar', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    expect(find.text('Dashboard'), findsNothing);
    expect(find.text('Messages'), findsNothing);
    expect(find.byTooltip('Direct Messaging'), findsOneWidget);
    expect(find.text('Message guidance'), findsNothing);
    expect(find.text('Emergency Support'), findsOneWidget);
    expect(find.byTooltip('Emergency support'), findsNothing);
    expect(find.byTooltip('Announcements and notifications'), findsOneWidget);
    expect(find.byTooltip('Profile menu'), findsOneWidget);
    expect(find.text('LNU'), findsNothing);
    expect(find.byTooltip('Expand menu'), findsNothing);
    expect(find.text('Assessments'), findsOneWidget);
    expect(find.text('Guidance & Support'), findsNothing);
    expect(find.text('Your four guidance assessments.'), findsNothing);

    final titles = [
      'Student Interest Assessment',
      'Personality Self-Reflection Assessment',
      'Aptitude Assessment',
      'Achievement Assessment',
    ];
    var lastTop = -1.0;
    for (final title in titles) {
      final top = tester.getTopLeft(find.text(title)).dy;
      expect(top, greaterThan(lastTop), reason: title);
      lastTop = top;
    }
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('View results'), findsNWidgets(2));
    expect(find.text('Start'), findsNWidgets(3));

    final button = tester.getTopRight(find.byType(FilledButton).first);
    final bannerRight = tester.getTopRight(find.byType(StudentWebHome)).dx;
    expect(bannerRight - button.dx, closeTo(106, 1));

    await tester.tap(find.byTooltip('Direct Messaging'));
    await tester.pumpAndSettle();
    expect(find.text('Conversations'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back, Alex'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student dashboard fits phone and tablet layouts', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [
      const Size(320, 740),
      const Size(390, 844),
      const Size(900, 900),
      const Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
      await tester.pumpAndSettle();

      if (size.width >= 1000) {
        expect(find.text('Welcome back, Alex'), findsOneWidget);
        expect(find.text('Assessments'), findsOneWidget);
        expect(find.text('Recent announcements'), findsNothing);
        expect(find.byTooltip('Direct Messaging'), findsOneWidget);
      } else {
        expect(find.text('Welcome back, Alex'), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byTooltip('Emergency Support'), findsOneWidget);
        expect(find.byTooltip('Guidance Assistant'), findsOneWidget);
      }
      final exception = tester.takeException();
      expect(exception, isNull, reason: 'Viewport $size');
    }
  });

  testWidgets('student desktop dashboard fits common screens and settings', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.5]) {
        for (final size in [
          const Size(1000, 700),
          const Size(1280, 720),
          const Size(1366, 768),
          const Size(1920, 1080),
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.build(
                brightness: dark ? Brightness.dark : Brightness.light,
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const StudentDashboardPage(),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Viewport $size dark=$dark scale=$scale',
          );
          await tester.tap(find.byIcon(Symbols.chat_rounded));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Messages $size dark=$dark scale=$scale',
          );
        }
      }
    }
  });

  testWidgets('student desktop bell opens combined updates panel', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    expect(find.text('Recent announcements'), findsNothing);

    await tester.tap(find.byTooltip('Announcements and notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Updates'), findsOneWidget);
    expect(find.text('Mark all as read'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.textContaining('Announcements'), findsWidgets);

    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('student desktop guidance assistant opens, minimizes, closes', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('chatbot'), findsNothing);

    await tester.tap(find.byTooltip('Guidance Assistant'));
    await tester.pumpAndSettle();
    expect(find.text('Guidance FAQs · Demo content'), findsOneWidget);
    expect(find.text('Popular questions'), findsOneWidget);

    await tester.tap(find.text('How do the assessments work?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sample assessments'), findsOneWidget);

    await tester.tap(find.byTooltip('Minimize assistant'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Guidance Assistant'), findsOneWidget);
    await tester.tap(find.byTooltip('Guidance Assistant'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sample assessments'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.textContaining('No FAQ matches'), findsOneWidget);

    await tester.tap(find.byTooltip('Close assistant'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Guidance Assistant'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sample assessments'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student quick action opens its local messaging preview', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Direct Messaging'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Demo Mode: messages and replies stay on this screen and are not sent or saved.',
      ),
      findsOneWidget,
    );
    expect(find.text('Conversations'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidance dashboard fits phone, tablet, and desktop widths', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [
      const Size(320, 740),
      const Size(390, 844),
      const Size(768, 900),
      const Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
      await tester.pumpAndSettle();

      expect(
        find.text(
          size.width >= 1000 ? 'Registered students' : 'Dashboard overview',
        ),
        findsOneWidget,
      );
      expect(find.text('Emergency Support'), findsWidgets);
      if (size.width < 560) {
        expect(find.text('Inbox focus'), findsOneWidget);
      } else if (size.width >= 1000) {
        expect(find.byTooltip('Direct Messaging'), findsOneWidget);
      }
      if (size.width < 1000) {
        expect(find.byType(Drawer), findsNothing);
        expect(find.byTooltip('Student and Teacher Directory'), findsOneWidget);
        expect(find.byTooltip('Expand navigation'), findsOneWidget);
      } else {
        expect(find.byTooltip('Student and Teacher Directory'), findsOneWidget);
      }
      final layoutException = tester.takeException();
      expect(layoutException, isNull, reason: 'Viewport $size');
    }
  });

  testWidgets('student mobile next step opens the sample assessment', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.tap(find.textContaining(RegExp('^(Start|Continue) ')).first);
    await tester.pumpAndSettle();

    expect(find.text('Assessment overview'), findsOneWidget);
    expect(find.text('Start assessment preview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidance mobile inbox focus opens the sample conversations', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.tap(find.text('Inbox focus'));
    await tester.pumpAndSettle();

    expect(find.text('Inbox'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student system back returns to dashboard and resets selection', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.tap(find.byTooltip('Direct Messaging'));
    await tester.pumpAndSettle();
    expect(find.text('Inbox'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Welcome back, Alex'), findsOneWidget);
    expect(find.byTooltip('Back to dashboard'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidance mobile sidebar expands on hover and collapses after', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    expect(find.text('Student and Teacher Directory'), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(500, 500));
    await mouse.moveTo(const Offset(30, 300));
    await tester.pumpAndSettle();
    expect(find.text('Student and Teacher Directory'), findsOneWidget);
    await mouse.moveTo(const Offset(380, 500));
    await tester.pumpAndSettle();
    expect(find.text('Student and Teacher Directory'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'guidance system back returns to dashboard and resets selection',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
      await tester.tap(find.byTooltip('Student and Teacher Directory'));
      await tester.pumpAndSettle();
      expect(find.text('Student and Teacher Directory'), findsWidgets);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Dashboard overview'), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mobile navigation exposes descriptive accessible labels', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));

    expect(find.text('Welcome back, Alex'), findsOneWidget);
    expect(find.byTooltip('Emergency Support'), findsOneWidget);
    expect(find.byTooltip('Direct Messaging'), findsOneWidget);
    expect(find.byTooltip('Notifications'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    expect(
      find.bySemanticsLabel('Open messages, 4 fictional unread conversations'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('header actions support keyboard focus traversal', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));

    var reachedHeaderAction = false;
    for (var attempt = 0; attempt < 12; attempt++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focus = FocusManager.instance.primaryFocus?.context;
      if (focus?.findAncestorWidgetOfExactType<InkResponse>() != null) {
        reachedHeaderAction = true;
        break;
      }
    }
    expect(reachedHeaderAction, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidance unread metric opens staff messaging preview', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Unread messages'));
    await tester.pumpAndSettle();

    expect(find.text('Conversations'), findsWidgets);
    expect(find.byTooltip('Inbox'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('registered students metric opens the fictional directory', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registered students'));
    await tester.pumpAndSettle();

    expect(find.text('Student and Teacher Directory'), findsOneWidget);
    expect(find.text('Alex Rivera'), findsOneWidget);
    expect(find.text('Morgan Lee'), findsOneWidget);
    expect(find.text('Verify Enrollment'), findsOneWidget);
  });

  testWidgets('assessment submissions opens fictional module responses', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.tap(find.text('Assessment submissions'));
    await tester.pumpAndSettle();

    expect(find.text('Manage Assessments and Evaluations'), findsWidgets);
    expect(find.text('Student Interest Assessment'), findsOneWidget);
    expect(find.text('Personality Self-Reflection Assessment'), findsOneWidget);
    expect(find.text('Aptitude Assessment'), findsOneWidget);
    expect(find.text('Achievement Assessment'), findsOneWidget);

    await tester.tap(find.text('View Responses').first);
    await tester.pumpAndSettle();
    expect(find.text('Student responses'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('emergency metric opens inactive fictional reports and notes', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.ensureVisible(find.text('Emergency Support').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Emergency Support').last);
    await tester.pumpAndSettle();

    expect(find.text('Emergency Support'), findsWidgets);
    expect(find.textContaining('no report was received'), findsOneWidget);
    await tester.tap(find.text('Alex Rivera').last);
    await tester.pumpAndSettle();
    expect(find.text('Emergency Support'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).last,
      'Sample follow-up text',
    );
    await tester.tap(find.text('Add note'));
    await tester.pumpAndSettle();

    expect(find.text('Sample follow-up text'), findsWidgets);
    expect(find.textContaining('Nothing was sent'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidance profile can be edited and stays local', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(GuidanceDashboardDemoData.resetProfile);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.tap(find.byTooltip('Profile menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.byType(GuidanceProfilePreviewPage), findsOneWidget);
    expect(find.text('jamie.santos@example.edu'), findsOneWidget);
    expect(find.text('Account settings preview'), findsNothing);

    await tester.ensureVisible(find.text('Edit profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Jamie Cruz',
    );
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Jamie Cruz'), findsWidgets);
    expect(GuidanceDashboardDemoData.profile.fullName, 'Jamie Cruz');
    expect(tester.takeException(), isNull);
  });

  testWidgets('remaining guidance previews fit phone and desktop layouts', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [
      const Size(320, 740),
      const Size(390, 844),
      const Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        const MaterialApp(home: AssessmentManagementPreviewPage()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Manage Assessments and Evaluations'), findsWidgets);
      expect(
        tester.takeException(),
        isNull,
        reason: 'Assessment viewport $size',
      );

      await tester.pumpWidget(
        const MaterialApp(home: EmergencyReportsPreviewPage()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Reports'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Reports viewport $size');

      await tester.pumpWidget(
        const MaterialApp(home: GuidanceProfilePreviewPage()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit profile'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Profile viewport $size');
    }
  });

  testWidgets('student directory search and year filter use local examples', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: StudentDirectoryPage()));

    expect(find.text('5 students'), findsOneWidget);
    await tester.tap(find.text('2nd Year'));
    await tester.pumpAndSettle();
    expect(find.text('2 students'), findsOneWidget);
    expect(find.text('Morgan Lee'), findsOneWidget);
    expect(find.text('Casey Lim'), findsOneWidget);
    expect(find.text('Alex Rivera'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'casey');
    await tester.pumpAndSettle();
    expect(find.text('1 student'), findsOneWidget);
    expect(find.text('Casey Lim'), findsOneWidget);
    expect(find.text('Morgan Lee'), findsNothing);
  });

  testWidgets(
    'student profile shows sample records and non-clinical disclaimer',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: StudentDirectoryPage()));
      await tester.tap(find.text('Alex Rivera'));
      await tester.pumpAndSettle();

      expect(find.text('Student profile'), findsOneWidget);
      expect(find.text('DEMO-2026-001'), findsOneWidget);
      expect(find.text('alex.rivera@example.edu'), findsOneWidget);
      expect(find.text('Profile completion'), findsOneWidget);
      expect(find.text('Assessment records'), findsOneWidget);
      expect(
        find.textContaining('not validated psychological interpretations'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Student Interest Assessment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Student Interest Assessment'));
      await tester.pumpAndSettle();
      expect(find.text('Read-only'), findsWidgets);
      expect(
        find.textContaining('not validated psychological interpretations'),
        findsOneWidget,
      );
    },
  );

  testWidgets('student directory and profile fit a phone viewport', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [const Size(320, 740), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(home: StudentDirectoryPage(key: ValueKey(size))),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Directory at $size');

      await tester.ensureVisible(find.text('Alex Rivera'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alex Rivera'));
      await tester.pumpAndSettle();
      expect(find.text('Assessment records'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Profile at $size');
    }
  });

  test('each assessment has ten sample questions', () {
    expect(StudentAssessmentDemoData.assessments, hasLength(4));
    for (final assessment in StudentAssessmentDemoData.assessments) {
      expect(assessment.questions, hasLength(10), reason: assessment.title);
      expect(
        assessment.questions.every((question) => question.options.length == 4),
        isTrue,
        reason: assessment.title,
      );
    }
  });

  testWidgets('student dashboard assessment card opens its overview', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));

    await tester.ensureVisible(find.text('Student Interest Assessment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Student Interest Assessment'));
    await tester.pumpAndSettle();

    expect(find.text('Assessment overview'), findsOneWidget);
    expect(find.text('Instructions'), findsOneWidget);
    expect(find.text('10 sample questions'), findsOneWidget);
    expect(find.text('Start assessment preview'), findsOneWidget);
  });

  testWidgets('personality uses a 7-point scale on desktop only', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final assessment = StudentAssessmentDemoData.byId('personality');
    await tester.pumpWidget(
      MaterialApp(home: AssessmentPreviewPage(assessment: assessment)),
    );
    await tester.tap(find.text('Start assessment preview'));
    await tester.pumpAndSettle();

    expect(find.text(assessment.questions.first.prompt), findsOneWidget);
    for (final label in LnuLikertScale.options) {
      expect(find.byTooltip(label), findsOneWidget, reason: label);
    }
    expect(find.text('Rarely'), findsNothing);
    expect(find.byIcon(Symbols.check_rounded), findsNothing);

    await tester.tap(find.byTooltip('Slightly Agree'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget);
    await tester.tap(find.byTooltip('Disagree'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Question 2 of 10'), findsOneWidget);
    expect(find.byIcon(Symbols.check_rounded), findsNothing);
    await tester.tap(find.text('Previous'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Symbols.check_rounded), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Neutral'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'likert scale fits narrow widths and other modules keep options',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: LnuLikertScale(selected: 'Agree', onChanged: (_) {}),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final id in ['interest', 'aptitude', 'achievement']) {
        final assessment = StudentAssessmentDemoData.byId(id);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          MaterialApp(home: AssessmentPreviewPage(assessment: assessment)),
        );
        await tester.tap(find.text('Start assessment preview'));
        await tester.pumpAndSettle();
        expect(
          find.text(assessment.questions.first.options.first),
          findsOneWidget,
        );
        expect(find.byType(LnuLikertScale), findsNothing, reason: id);
      }
    },
  );

  testWidgets('assessment navigation and progress show the question count', (
    WidgetTester tester,
  ) async {
    final assessment = StudentAssessmentDemoData.byId('aptitude');
    await tester.pumpWidget(
      MaterialApp(home: AssessmentPreviewPage(assessment: assessment)),
    );

    await tester.ensureVisible(find.text('Start assessment preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start assessment preview'));
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 10'), findsOneWidget);
    expect(find.textContaining('10%'), findsOneWidget);

    await tester.ensureVisible(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Question 2 of 10'), findsOneWidget);

    await tester.ensureVisible(find.text('Previous'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Previous'));
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 10'), findsOneWidget);
    expect(find.text(assessment.questions.first.prompt), findsOneWidget);
  });

  testWidgets('assessment review can edit and confirm local sample answers', (
    WidgetTester tester,
  ) async {
    final assessment = StudentAssessmentDemoData.byId('interest');
    await tester.pumpWidget(
      MaterialApp(home: AssessmentPreviewPage(assessment: assessment)),
    );

    await tester.ensureVisible(find.text('Start assessment preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start assessment preview'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Interested').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Interested').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Question 2 of 10'), findsOneWidget);

    await tester.ensureVisible(find.text('Previous'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Previous'));
    await tester.pumpAndSettle();
    expect(find.text('Interested'), findsOneWidget);
    await tester.ensureVisible(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    for (var question = 2; question < 10; question++) {
      await tester.ensureVisible(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Question 10 of 10'), findsOneWidget);
    await tester.ensureVisible(find.text('Review answers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review answers'));
    await tester.pumpAndSettle();

    expect(find.text('Review your answers'), findsOneWidget);
    expect(find.text('Interested'), findsOneWidget);
    expect(find.textContaining('9 questions are unanswered'), findsOneWidget);

    await tester.ensureVisible(find.text('Finish preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Finish preview').last);
    await tester.pumpAndSettle();
    expect(find.text('Finish sample assessment?'), findsOneWidget);
    expect(find.text('Keep reviewing'), findsOneWidget);

    await tester.tap(find.text('Keep reviewing'));
    await tester.pumpAndSettle();
    expect(find.text('Review your answers'), findsOneWidget);

    await tester.ensureVisible(find.text('Finish preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Finish preview').last);
    await tester.pumpAndSettle();

    expect(find.text('Sample assessment complete'), findsOneWidget);
    expect(find.text('1 of 10'), findsOneWidget);
    expect(find.textContaining('does not score responses'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all four assessment overviews label their sample content', (
    WidgetTester tester,
  ) async {
    for (final assessment in StudentAssessmentDemoData.assessments) {
      await tester.pumpWidget(
        MaterialApp(home: AssessmentPreviewPage(assessment: assessment)),
      );
      await tester.pumpAndSettle();

      expect(find.text(assessment.title), findsOneWidget);
      expect(find.text('Instructions'), findsOneWidget);
      expect(find.text('10 sample questions'), findsOneWidget);
      expect(
        find.textContaining('not validated psychological interpretations'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('assessment question screen fits phone and desktop layouts', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [
      const Size(320, 740),
      const Size(390, 844),
      const Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          home: AssessmentPreviewPage(
            key: ValueKey(size),
            assessment: StudentAssessmentDemoData.byId('achievement'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Start assessment preview'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start assessment preview'));
      await tester.pumpAndSettle();

      expect(find.text('Question 1 of 10'), findsOneWidget);
      final layoutException = tester.takeException();
      expect(layoutException, isNull, reason: 'Viewport $size');
    }
  });

  testWidgets('completed sample assessment shows local completion status', (
    WidgetTester tester,
  ) async {
    final assessment = StudentAssessmentDemoData.byId('achievement');
    await tester.pumpWidget(
      MaterialApp(home: AssessmentPreviewPage(assessment: assessment)),
    );

    await tester.ensureVisible(find.text('Start assessment preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start assessment preview'));
    await tester.pumpAndSettle();

    for (var index = 0; index < assessment.questions.length; index++) {
      final option = assessment.questions[index].options.first;
      await tester.ensureVisible(find.text(option));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option).first);
      await tester.pumpAndSettle();

      if (index < assessment.questions.length - 1) {
        await tester.ensureVisible(find.text('Next'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
    }

    await tester.ensureVisible(find.text('Review answers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review answers'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Finish preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Finish preview').last);
    await tester.pumpAndSettle();

    expect(find.text('Completion status'), findsOneWidget);
    expect(find.text('Complete'), findsOneWidget);
    expect(find.text('10 of 10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student quick action opens sample guidance conversations', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Direct Messaging'));
    await tester.pumpAndSettle();

    expect(find.text('Direct Messaging'), findsOneWidget);
    expect(find.text('Messages'), findsNothing);
    expect(find.text('Conversations'), findsOneWidget);
    expect(find.text('Guidance Office'), findsWidgets);
    expect(find.text('STUDENT DEMO'), findsOneWidget);
    expect(find.textContaining('not sent or saved'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student direct messaging sends, searches and clears unread', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Direct Messaging'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'Write a demo message...',
      ),
      'Hello there',
    );
    await tester.tap(find.byTooltip('Add message to local preview'));
    await tester.pumpAndSettle();
    expect(find.text('Hello there'), findsWidgets);

    await tester.enterText(
      find.byWidgetPredicate(
        (w) =>
            w is TextField && w.decoration?.hintText == 'Search conversations',
      ),
      'zzzz',
    );
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
    expect(find.text('No conversations found'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student web emergency report uses the consistent name', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Emergency Support'));
    await tester.pumpAndSettle();
    expect(find.text('Emergency Support'), findsWidgets);
    expect(find.text('Emergency support'), findsNothing);
    expect(find.text('Emergency Support form preview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidance unread metric opens sample student conversations', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unread messages'));
    await tester.pumpAndSettle();

    expect(find.text('Conversations'), findsWidgets);
    expect(find.text('Alex Rivera'), findsWidgets);
    expect(find.text('Morgan Lee'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('messaging reply updates the current thread locally', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: MessagingPage(role: MessagingDemoRole.student)),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Demo Mode: messages and replies stay on this screen and are not sent or saved.',
      ),
      findsWidgets,
    );
    expect(
      find.text(
        'Of course. This preview is fictional and does not contact staff.',
      ),
      findsWidgets,
    );

    await tester.enterText(find.byType(TextField).last, 'A local sample reply');
    await tester.tap(find.byTooltip('Add message to local preview'));
    await tester.pumpAndSettle();

    expect(find.text('A local sample reply'), findsWidgets);
    expect(find.text('Write a demo message...'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile messaging opens a thread and returns to list', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [const Size(320, 740), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          home: MessagingPage(
            key: ValueKey(size),
            role: MessagingDemoRole.guidancePersonnel,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Inbox'), findsOneWidget);
      expect(find.text('Student conversations'), findsNothing);
      await tester.tap(find.text('Alex Rivera'));
      await tester.pumpAndSettle();
      expect(
        find.text('Hello, I have a question about the guidance resources.'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Back to conversations'));
      await tester.pumpAndSettle();
      expect(find.text('Inbox'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Viewport $size');
    }
  });

  testWidgets('messaging desktop and tablet layouts render without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [const Size(768, 900), const Size(1280, 900)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        const MaterialApp(
          home: MessagingPage(role: MessagingDemoRole.guidancePersonnel),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Student conversations'), findsOneWidget);
      expect(find.text('Direct Messaging'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('student dashboard bell opens updates without extra sections', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    expect(find.text('Recent announcements'), findsNothing);
    await tester.tap(find.byTooltip('Announcements and notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Updates'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('student announcement card opens dated audience details', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: StudentAnnouncementsPage()),
    );
    await tester.tap(find.text('Welcome to the guidance hub'));
    await tester.pumpAndSettle();

    expect(find.text('All students'), findsWidgets);
    expect(find.textContaining('Nov 1, 2026'), findsWidgets);
    expect(
      find.textContaining('not official university notices'),
      findsOneWidget,
    );
  });

  testWidgets('notification detail marks only the local sample as read', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: NotificationsPage(role: CommunicationDemoRole.student),
      ),
    );

    expect(find.textContaining('2 unread sample items'), findsOneWidget);
    await tester.tap(find.text('Assessment reminder'));
    await tester.pumpAndSettle();
    expect(find.text('Today · 9:15 AM'), findsWidgets);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 unread sample item'), findsOneWidget);
    expect(
      find.textContaining(
        'Read/unread changes only affect this screen preview',
      ),
      findsOneWidget,
    );
  });

  testWidgets('guidance published announcement metric opens management list', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Published announcements'));
    await tester.pumpAndSettle();

    expect(find.text('Announcements'), findsWidgets);
    expect(find.text('Create announcement'), findsWidgets);
    expect(find.text('Published'), findsWidgets);
  });

  testWidgets('guidance can create a local-only announcement draft', (
    WidgetTester tester,
  ) async {
    addTearDown(AnnouncementStore.reset);
    await tester.pumpWidget(
      const MaterialApp(home: GuidanceAnnouncementsPage()),
    );

    await tester.tap(find.text('Create announcement'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Create announcement'),
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Announcement title'),
      'Sample draft title',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Announcement details'),
      'This announcement exists only in the UI preview.',
    );
    await tester.ensureVisible(find.text('Save draft'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save draft'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();

    expect(find.text('Sample draft title'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Draft saved for this demo session.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('published announcement with a link reaches students', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(AnnouncementStore.reset);
    final opened = <Uri>[];
    final original = openExternalLink;
    openExternalLink = (uri) async {
      opened.add(uri);
      return true;
    };
    addTearDown(() => openExternalLink = original);

    await tester.pumpWidget(
      const MaterialApp(home: GuidanceAnnouncementsPage()),
    );
    await tester.tap(find.text('Create announcement'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Announcement title'),
      'Scholarship form',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Announcement details'),
      'Fill out the form.',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Link (optional)'),
      'not a link',
    );
    await tester.tap(find.text('Publish').last);
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a valid web link (http or https).'),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Link (optional)'),
      'example.com/form',
    );
    await tester.tap(find.text('Publish').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish').last);
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      const MaterialApp(home: StudentAnnouncementsPage()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scholarship form'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open link'));
    await tester.pumpAndSettle();

    expect(opened, [Uri.parse('https://example.com/form')]);
  });

  test('parseWebLink accepts only web links', () {
    expect(parseWebLink('example.com'), Uri.parse('https://example.com'));
    expect(parseWebLink('http://a.org/x'), Uri.parse('http://a.org/x'));
    expect(parseWebLink('javascript:alert(1)'), isNull);
    expect(parseWebLink('ftp://a.org'), isNull);
    expect(parseWebLink('two words.com'), isNull);
    expect(parseWebLink(''), isNull);
    expect(parseWebLink('nodot'), isNull);
  });

  testWidgets('publish confirmation states it is demo-session only', (
    WidgetTester tester,
  ) async {
    addTearDown(AnnouncementStore.reset);
    await tester.pumpWidget(
      const MaterialApp(home: GuidanceAnnouncementsPage()),
    );
    await tester.tap(find.text('Create announcement'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Announcement title'),
      'Preview publish title',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Announcement details'),
      'Preview publish body.',
    );
    await tester.ensureVisible(find.text('Publish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();

    expect(find.text('Publish announcement?'), findsOneWidget);
    expect(find.textContaining('Nothing is sent or stored'), findsOneWidget);
    await tester.tap(find.text('Publish').last);
    await tester.pumpAndSettle();

    expect(find.text('Preview publish title'), findsOneWidget);
    expect(find.text('Published'), findsWidgets);
    expect(
      find.text(
        'Announcement published. Visible to students in this demo session only.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('guidance announcement editing retains the item identity', (
    WidgetTester tester,
  ) async {
    addTearDown(AnnouncementStore.reset);
    await tester.pumpWidget(
      const MaterialApp(home: GuidanceAnnouncementsPage()),
    );
    await tester.tap(find.byTooltip('Edit announcement').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit announcement'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Announcement title'),
      'Edited sample announcement',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save draft'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();

    expect(find.text('Edited sample announcement'), findsOneWidget);
    expect(find.text('Welcome to the guidance hub'), findsNothing);
  });

  testWidgets('student dashboard opens the inactive emergency preview', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));
    await tester.tap(find.byTooltip('Emergency Support'));
    await tester.pumpAndSettle();

    expect(find.text('Emergency Support form preview'), findsOneWidget);
    expect(
      find.textContaining('Emergency reporting is not active in Demo Mode'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('emergency form validates required demo fields', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: EmergencyReportPreviewPage()),
    );
    await tester.ensureVisible(find.text('Preview report status'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview report status'));
    await tester.pumpAndSettle();

    expect(find.text('Choose a concern category.'), findsOneWidget);
    expect(find.text('Enter a description for the preview.'), findsOneWidget);
    expect(find.text('Report status preview'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('emergency form shows a not-sent local status preview', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: EmergencyReportPreviewPage()),
    );

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Threats, Violence, or Abuse').last);
    await tester.tap(find.text('Threats, Violence, or Abuse').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField),
      'Fictional safety concern for a UI test.',
    );
    await tester.ensureVisible(find.text('Preview report status'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview report status'));
    await tester.pumpAndSettle();

    expect(find.text('Not sent or received'), findsOneWidget);
    expect(find.text('Threats, Violence, or Abuse'), findsOneWidget);
    expect(
      find.text('Fictional safety concern for a UI test.'),
      findsOneWidget,
    );
    expect(find.textContaining('not saved'), findsOneWidget);
    expect(find.text('Start new preview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'emergency form and status preview fit narrow and desktop viewports',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in [
        const Size(320, 740),
        const Size(390, 844),
        const Size(1280, 900),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(home: EmergencyReportPreviewPage(key: ValueKey(size))),
        );
        await tester.pumpAndSettle();
        final initialLayoutException = tester.takeException();
        expect(
          initialLayoutException,
          isNull,
          reason: 'Initial layout at $size: $initialLayoutException',
        );
        expect(find.text('Emergency Support form preview'), findsOneWidget);

        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Academic Stress or Burnout').last);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), 'Sample details.');
        await tester.ensureVisible(find.text('Preview report status'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Preview report status'));
        await tester.pumpAndSettle();
        expect(find.text('Not sent or received'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Status at $size');
      }
    },
  );

  testWidgets('communications screens fit phone and desktop widths', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in [
      const Size(320, 740),
      const Size(390, 844),
      const Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        const MaterialApp(home: StudentAnnouncementsPage()),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          size.width < 700 ? 'Announcements' : 'Guidance announcements',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        const MaterialApp(
          home: NotificationsPage(
            role: CommunicationDemoRole.guidancePersonnel,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          size.width < 700 ? 'Notifications' : 'Guidance notifications',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('notifications can be filtered to an empty unread state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: NotificationsPage(role: CommunicationDemoRole.student),
      ),
    );

    await tester.tap(find.text('Unread only'));
    await tester.pumpAndSettle();
    expect(find.text('You are all caught up.'), findsNothing);
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(find.text('You are all caught up.'), findsOneWidget);
  });

  testWidgets('student profile edit updates the local demo profile only', (
    WidgetTester tester,
  ) async {
    addTearDown(StudentDashboardDemoData.resetProfile);
    await tester.pumpWidget(const MaterialApp(home: StudentProfilePage()));

    expect(find.text('Alex Rivera'), findsOneWidget);
    await tester.ensureVisible(find.text('Edit profile'));
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Full name'), '');
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your full name.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Jamie Cruz',
    );
    final originalPicker = StudentProfilePage.photoPicker;
    addTearDown(() => StudentProfilePage.photoPicker = originalPicker);
    StudentProfilePage.photoPicker = () async => Uint8List.fromList(_tinyPng);
    await tester.ensureVisible(find.text('Upload photo'));
    await tester.tap(find.text('Upload photo'));
    await tester.pumpAndSettle();
    expect(find.text('Change photo'), findsOneWidget);
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Jamie Cruz'), findsOneWidget);
    expect(find.textContaining('Nothing was sent or stored'), findsOneWidget);
    expect(find.text('Home address'), findsOneWidget);
    expect(find.text('June 15, 2005'), findsOneWidget);
    expect(StudentDashboardDemoData.profile.completion, closeTo(1.0, 0.001));
  });

  testWidgets('first-time setup requires address and date of birth', (
    WidgetTester tester,
  ) async {
    addTearDown(StudentDashboardDemoData.resetProfile);
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: StudentProfileFormPage(isFirstTimeSetup: true)),
    );

    await tester.ensureVisible(find.text('Continue to demo dashboard'));
    await tester.tap(find.text('Continue to demo dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your home address.'), findsOneWidget);
    expect(find.text('Select your date of birth.'), findsOneWidget);
    expect(find.text('Enter your full name.'), findsOneWidget);
  });

  testWidgets('profile screens fit small phone, tablet and desktop', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    for (final size in const [
      Size(320, 568),
      Size(768, 1024),
      Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      for (final page in const <Widget>[
        StudentProfilePage(),
        StudentProfileFormPage(),
        StudentProfileFormPage(isFirstTimeSetup: true),
        StudentDashboardPage(),
        GuidanceDashboardPage(),
      ]) {
        await tester.pumpWidget(MaterialApp(home: page));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$page at $size');
      }
    }
  });

  testWidgets('navigation pinned-open test is replaced by top navigation', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: StudentDashboardPage()));

    expect(find.byTooltip('Expand menu'), findsNothing);
    expect(find.text('Dashboard'), findsNothing);
    expect(find.byTooltip('Direct Messaging'), findsOneWidget);
  });

  group('settings', () {
    tearDown(() => AppSettings.instance.resetToDefaults());

    testWidgets('every screen fits phone, tablet and desktop', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pages = <Widget>[
        const LoginPage(),
        const GuidanceDashboardPage(),
        const StudentDirectoryPage(),
        const MessagingPage(role: MessagingDemoRole.guidancePersonnel),
        const MessagingPage(role: MessagingDemoRole.student),
        const GuidanceAnnouncementsPage(),
        const StudentAnnouncementsPage(),
        const NotificationsPage(role: CommunicationDemoRole.guidancePersonnel),
        const NotificationsPage(role: CommunicationDemoRole.student),
        const AssessmentManagementPreviewPage(),
        const EmergencyReportsPreviewPage(),
        const GuidanceProfilePreviewPage(),
        const StudentDashboardPage(),
        const StudentProfilePage(),
        const StudentProfileFormPage(),
        const EmergencyReportPreviewPage(),
        const SettingsPage(role: SettingsRole.student),
        const SettingsPage(role: SettingsRole.guidance),
        AssessmentPreviewPage(
          assessment: StudentAssessmentDemoData.byId('interest'),
        ),
      ];
      for (final dark in [false, true]) {
        final s = AppSettings()
          ..setThemeMode(dark ? ThemeMode.dark : ThemeMode.light)
          ..setTextSize(LnuTextSize.large)
          ..setLargerTargets(true);
        for (final size in const [
          Size(320, 700),
          Size(360, 640),
          Size(390, 844),
          Size(600, 960),
          Size(568, 320),
          Size(740, 360),
          Size(844, 390),
          Size(932, 430),
          Size(800, 900),
          Size(1280, 900),
        ]) {
          tester.view.physicalSize = size;
          for (final page in pages) {
            await tester.pumpWidget(LnuGuideApp(settings: s, home: page));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '${page.runtimeType} at $size dark=$dark',
            );
          }
        }
      }
    });

    Future<void> openSettings(WidgetTester tester, {AppSettings? s}) async {
      tester.view.physicalSize = const Size(900, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        LnuGuideApp(
          settings: s,
          home: SettingsPage(settings: s),
        ),
      );
    }

    testWidgets('shows every requested section and option', (tester) async {
      await openSettings(tester);
      for (final text in [
        'Accessibility',
        'Text size',
        'High contrast mode',
        'Larger buttons and touch targets',
        'Notification preferences',
        'Push notifications',
        'Message notifications',
        'Announcement notifications',
        'Assessment reminders',
        'Privacy & security',
        'Privacy notice',
        'Account information',
        'Log out',
        'General',
        'Help & Support',
        'About LNUGuide',
      ]) {
        expect(find.text(text), findsWidgets, reason: text);
      }
      for (final text in [
        'Appearance',
        'System default',
        'Change password',
        'Language',
        'English',
        'Filipino',
      ]) {
        expect(find.text(text), findsNothing, reason: text);
      }
    });

    testWidgets(
      'accessibility settings update the app while theme stays light',
      (tester) async {
        final s = AppSettings();
        s.setThemeMode(ThemeMode.dark);
        await openSettings(tester, s: s);
        await tester.tap(find.text('Large'));
        await tester.tap(find.text('High contrast mode'));
        await tester.pumpAndSettle();
        expect(s.textSize, LnuTextSize.large);
        expect(s.themeMode, ThemeMode.dark);
        expect(s.highContrast, isTrue);
        final scaffold = tester.element(find.byType(Scaffold).first);
        expect(Theme.of(scaffold).brightness, Brightness.light);
        expect(MediaQuery.textScalerOf(scaffold).scale(10), closeTo(12, 0.01));
      },
    );

    testWidgets('notification options are disabled when push is off', (
      tester,
    ) async {
      final s = AppSettings();
      await openSettings(tester, s: s);
      final message = find.widgetWithText(
        SwitchListTile,
        'Message notifications',
      );
      expect(tester.widget<SwitchListTile>(message).onChanged, isNotNull);
      await tester.tap(find.text('Push notifications'));
      await tester.pump();
      expect(tester.widget<SwitchListTile>(message).onChanged, isNull);
    });

    for (final size in const [
      Size(320, 640),
      Size(768, 1024),
      Size(1280, 800),
    ]) {
      testWidgets('dashboards and settings fit ${size.width.toInt()}px with '
          'large text, dark mode and larger targets', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        AppSettings.instance
          ..setTextSize(LnuTextSize.large)
          ..setThemeMode(ThemeMode.dark)
          ..setHighContrast(true)
          ..setLargerTargets(true);
        for (final page in const [
          StudentDashboardPage(),
          GuidanceDashboardPage(),
          SettingsPage(),
          SettingsPage(role: SettingsRole.guidance),
        ]) {
          await tester.pumpWidget(LnuGuideApp(home: page));
          await tester.pumpAndSettle();
          final error = tester.takeException();
          if (error != null) {
            fail(
              '${page.runtimeType}: ${(error as FlutterError).toStringDeep()}',
            );
          }
        }
      });
    }
  });

  group('deep screens', () {
    tearDown(() {
      AppSettings.instance.resetToDefaults();
      AnnouncementStore.reset();
      GuidanceDashboardDemoData.resetProfile();
    });

    Future<void> go(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    void noError(WidgetTester tester, String step, Size size, bool dark) {
      final error = tester.takeException();
      expect(error, isNull, reason: '$step at $size dark=$dark: $error');
    }

    testWidgets('tap-through flows fit phones in both orientations', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const sizes = [
        Size(320, 640),
        Size(390, 844),
        Size(568, 320),
        Size(740, 360),
        Size(844, 390),
        Size(932, 430),
      ];

      for (final dark in [false, true]) {
        final s = AppSettings()
          ..setThemeMode(dark ? ThemeMode.dark : ThemeMode.light)
          ..setTextSize(LnuTextSize.large)
          ..setLargerTargets(true);

        for (final size in sizes) {
          tester.view.physicalSize = size;
          Future<void> open(Widget page) async {
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(LnuGuideApp(settings: s, home: page));
            await tester.pumpAndSettle();
          }

          await open(
            AssessmentPreviewPage(
              assessment: StudentAssessmentDemoData.byId('interest'),
            ),
          );
          await go(tester, find.text('Start assessment preview'));
          noError(tester, 'assessment question', size, dark);
          await go(tester, find.text('Interested').first);
          for (var i = 0; i < 9; i++) {
            await go(tester, find.text('Next'));
          }
          await go(tester, find.text('Review answers'));
          noError(tester, 'assessment review', size, dark);
          await go(tester, find.text('Finish preview'));
          noError(tester, 'assessment confirm', size, dark);
          await tester.tap(
            find.widgetWithText(FilledButton, 'Finish preview').last,
          );
          await tester.pumpAndSettle();
          noError(tester, 'assessment result', size, dark);

          await open(const EmergencyReportPreviewPage());
          await go(tester, find.byType(DropdownButtonFormField<String>));
          await tester.tap(find.text('Academic Stress or Burnout').last);
          await tester.pumpAndSettle();
          noError(tester, 'emergency dropdown', size, dark);
          await tester.enterText(find.byType(TextFormField), 'Details.');
          await go(tester, find.text('Preview report status'));
          noError(tester, 'emergency status', size, dark);

          for (final role in MessagingDemoRole.values) {
            await open(MessagingPage(key: ValueKey(role), role: role));
            final name = role == MessagingDemoRole.student
                ? 'Guidance Office'
                : 'Alex Rivera';
            await go(tester, find.text(name).first);
            noError(tester, 'thread $role', size, dark);
            await tester.enterText(find.byType(TextField).last, 'Hello');
            await tester.pumpAndSettle();
            noError(tester, 'composer $role', size, dark);
          }

          await open(
            const NotificationsPage(role: CommunicationDemoRole.student),
          );
          await go(tester, find.text('Assessment reminder'));
          noError(tester, 'notification details', size, dark);
          await open(const StudentAnnouncementsPage());
          await go(tester, find.text('Study skills resources'));
          noError(tester, 'student announcement details', size, dark);

          await open(const StudentDirectoryPage());
          await go(tester, find.text('Alex Rivera').first);
          noError(tester, 'student profile', size, dark);
          await open(const EmergencyReportsPreviewPage());
          await go(tester, find.text('Alex Rivera').first);
          noError(tester, 'report details', size, dark);
          await open(const AssessmentManagementPreviewPage());
          await go(tester, find.text('Student Interest Assessment').first);
          noError(tester, 'module details', size, dark);
          await open(const GuidanceAnnouncementsPage());
          await go(tester, find.text('Create announcement'));
          noError(tester, 'announcement editor', size, dark);
          await open(const GuidanceProfilePreviewPage());
          await go(tester, find.text('Edit profile'));
          noError(tester, 'guidance profile form', size, dark);
          await open(const StudentProfilePage());
          await go(tester, find.text('Edit profile'));
          noError(tester, 'student profile form', size, dark);

          await open(const StudentDashboardPage());
          noError(tester, 'student home', size, dark);
          final phoneSize = size.width < 700;
          await go(
            tester,
            find.byTooltip(
              phoneSize ? 'Notifications' : 'Announcements and notifications',
            ),
          );
          noError(tester, 'student bell', size, dark);
          if (phoneSize) {
            await tester.pageBack();
          } else {
            await tester.tapAt(Offset(2, size.height - 2));
          }
          await tester.pumpAndSettle();
          for (final label in ['Direct Messaging', 'Emergency Support']) {
            await go(tester, find.byTooltip(label).last);
            noError(tester, 'student header $label', size, dark);
            // The phone inbox has no back arrow of its own; its bottom bar
            // returns to the dashboard instead.
            await go(
              tester,
              find.byTooltip(
                label == 'Direct Messaging' && phoneSize
                    ? 'Dashboard'
                    : 'Back to dashboard',
              ),
            );
          }
          await go(tester, find.byTooltip('Guidance Assistant'));
          noError(tester, 'student assistant', size, dark);

          await open(const GuidanceDashboardPage());
          noError(tester, 'guidance home', size, dark);
          await go(tester, find.byTooltip('Student and Teacher Directory'));
          noError(tester, 'guidance directory', size, dark);
          for (final label in ['Inbox', 'Announcements', 'Emergency Support']) {
            await go(tester, find.byTooltip(label).first);
            noError(tester, 'guidance tab $label', size, dark);
          }
          await go(
            tester,
            find.byTooltip('Manage Assessments and Evaluations'),
          );
          noError(tester, 'guidance assessments', size, dark);
          await go(tester, find.byTooltip('Dashboard'));
          await go(tester, find.byTooltip('Notifications'));
          noError(tester, 'guidance bell', size, dark);
        }
      }
    });
  });
}
