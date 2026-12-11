import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'assessment_forms_data.dart';

class DemoStudentProfile {
  const DemoStudentProfile({
    required this.firstName,
    required this.fullName,
    required this.program,
    required this.yearLevel,
    required this.studentId,
    required this.email,
    required this.contactNumber,
    required this.homeAddress,
    this.dateOfBirth,
    this.photoBytes,
  });

  final String firstName;
  final String fullName;
  final String program;
  final String yearLevel;
  final String studentId;
  final String email;
  final String contactNumber;
  final String homeAddress;
  final DateTime? dateOfBirth;
  final Uint8List? photoBytes;

  static const _totalFields = 9;

  // Profile picture counts too, so the indicator rewards uploading one.
  double get completion {
    final filled = [
      fullName,
      studentId,
      yearLevel,
      program,
      email,
      contactNumber,
      homeAddress,
    ].where((value) => value.trim().isNotEmpty).length;
    return (filled +
            (dateOfBirth == null ? 0 : 1) +
            (photoBytes == null ? 0 : 1)) /
        _totalFields;
  }

  static const yearLevels = [
    '1st Year',
    '2nd Year',
    '3rd Year',
    '4th Year',
    '5th Year',
  ];

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String formatDate(DateTime? date) => date == null
      ? ''
      : '${_months[date.month - 1]} ${date.day}, ${date.year}';

  // First name is the first word of the full name.
  factory DemoStudentProfile.fromForm({
    required String fullName,
    required String studentId,
    required String yearLevel,
    required String program,
    required String email,
    required String contactNumber,
    required String homeAddress,
    required DateTime? dateOfBirth,
    required Uint8List? photoBytes,
  }) {
    final name = fullName.trim();
    return DemoStudentProfile(
      firstName: name.split(RegExp(r'\s+')).first,
      fullName: name,
      studentId: studentId.trim(),
      yearLevel: yearLevel,
      program: program.trim(),
      email: email.trim(),
      contactNumber: contactNumber.trim(),
      homeAddress: homeAddress.trim(),
      dateOfBirth: dateOfBirth,
      photoBytes: photoBytes,
    );
  }
}

class DemoAssessmentSummary {
  const DemoAssessmentSummary({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.progress,
    required this.icon,
    this.deadline,
  });

  final String id;
  final String title;
  final String description;
  final String status;
  final double progress;
  final IconData icon;

  /// Evaluation deadline text in PST. Null for assessments.
  final String? deadline;
}

class DemoNotification {
  const DemoNotification({
    required this.title,
    required this.preview,
    required this.time,
    required this.isUnread,
  });

  final String title;
  final String preview;
  final String time;
  final bool isUnread;
}

abstract final class StudentDashboardDemoData {
  static final defaultProfile = DemoStudentProfile(
    firstName: 'Alex',
    fullName: 'Alex Rivera',
    program: 'BS Psychology',
    yearLevel: '2nd Year',
    studentId: '2024-01234',
    email: 'alex.rivera@example.com',
    contactNumber: '0900 000 0000',
    homeAddress: '123 Sample Street, Sample City',
    dateOfBirth: DateTime(2005, 6, 15),
  );

  // Local, in-memory only. Nothing is saved to an account or device storage.
  static final profileNotifier = ValueNotifier<DemoStudentProfile>(
    defaultProfile,
  );

  static DemoStudentProfile get profile => profileNotifier.value;

  static void resetProfile() => profileNotifier.value = defaultProfile;

  static const _baseAssessments = [
    DemoAssessmentSummary(
      id: 'interest',
      title: 'Student Interest Assessment',
      description: 'Explore interests and activities you enjoy.',
      status: 'Completed',
      progress: 1,
      icon: Icons.lightbulb_outline,
    ),
    DemoAssessmentSummary(
      id: 'personality',
      title: 'Personality Self-Reflection Assessment',
      description: 'A guided self-reflection activity.',
      status: 'Completed',
      progress: 1,
      icon: Icons.self_improvement_outlined,
    ),
    DemoAssessmentSummary(
      id: 'aptitude',
      title: 'Aptitude Assessment',
      description: 'Review sample skills and strengths.',
      status: 'In progress',
      progress: 0.4,
      icon: Icons.psychology_alt_outlined,
    ),
    DemoAssessmentSummary(
      id: 'achievement',
      title: 'Achievement Assessment',
      description: 'Reflect on academic experiences.',
      status: 'Not started',
      progress: 0,
      icon: Icons.emoji_events_outlined,
    ),
  ];

  /// The four original assessments plus anything Guidance has published.
  /// Completion follows the shared submissions, like the Guidance records.
  static List<DemoAssessmentSummary> get assessments {
    final base = {for (final item in _baseAssessments) item.id: item};
    return [
      for (final form in AssessmentFormsStore.studentVisibleForms)
        _summaryFor(form, base[form.id]),
    ];
  }

  /// Published teacher evaluations assigned to the demo student. Completion
  /// follows the shared store, and anonymous ones show completion only.
  static List<DemoAssessmentSummary> get evaluations {
    return [
      for (final form in AssessmentFormsStore.evaluationsFor(
        AssessmentFormsStore.demoStudentYearLevel,
      ))
        DemoAssessmentSummary(
          id: form.id,
          title: form.current!.title,
          description: [
            form.current!.evaluation?.instructorName ?? '',
            form.current!.evaluation?.subjectLabel ?? '',
          ].where((p) => p.isNotEmpty).join(' · '),
          status: _evaluationStatus(form),
          deadline: 'Due ${formatPst(form.current!.evaluation?.deadlineAt)}',
          progress:
              AssessmentFormsStore.hasCompleted(
                AssessmentFormsStore.demoStudentId,
                form.id,
              )
              ? 1
              : 0,
          icon: form.icon,
        ),
    ];
  }

  /// Completed, Upcoming, Pending (open) or Closed.
  static String _evaluationStatus(AssessmentForm form) {
    if (AssessmentFormsStore.hasCompleted(
      AssessmentFormsStore.demoStudentId,
      form.id,
    )) {
      return 'Completed';
    }
    final window =
        form.current!.evaluation?.availabilityAt(
          AssessmentFormsStore.clock(),
        ) ??
        EvaluationAvailability.open;
    return switch (window) {
      EvaluationAvailability.upcoming => 'Upcoming',
      EvaluationAvailability.open => 'Pending',
      EvaluationAvailability.closed => 'Closed',
    };
  }

  static DemoAssessmentSummary _summaryFor(
    AssessmentForm form,
    DemoAssessmentSummary? base,
  ) {
    final done =
        AssessmentFormsStore.submissionFor(
          AssessmentFormsStore.demoStudentId,
          form.id,
        ) !=
        null;
    final current = form.current!;
    if (done) {
      return DemoAssessmentSummary(
        id: form.id,
        title: current.title,
        description: base?.description ?? current.description,
        status: 'Completed',
        progress: 1,
        icon: form.icon,
      );
    }
    final pending = base != null && base.status == 'Completed';
    return DemoAssessmentSummary(
      id: form.id,
      title: current.title,
      description: base?.description ?? current.description,
      status: pending ? 'Not started' : (base?.status ?? 'Not started'),
      progress: pending ? 0 : (base?.progress ?? 0),
      icon: form.icon,
    );
  }

  static const notifications = [
    DemoNotification(
      title: 'Assessment reminder',
      preview: 'Continue your sample Aptitude assessment when you are ready.',
      time: 'Today',
      isUnread: true,
    ),
    DemoNotification(
      title: 'New guidance announcement',
      preview: 'A new sample announcement is available on your dashboard.',
      time: 'Yesterday',
      isUnread: false,
    ),
  ];
}
