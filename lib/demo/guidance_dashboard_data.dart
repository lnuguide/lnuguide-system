import 'dart:typed_data';

import 'package:flutter/material.dart';

class DemoGuidanceProfile {
  const DemoGuidanceProfile({
    required this.fullName,
    required this.role,
    required this.email,
    required this.contactNumber,
    this.photoBytes,
  });

  final String fullName;
  final String role;
  final String email;
  final String contactNumber;
  final Uint8List? photoBytes;

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    return parts.isEmpty
        ? '?'
        : parts.take(2).map((p) => p[0]).join().toUpperCase();
  }

  // Photo counts as one of five fields so uploading one raises the indicator.
  double get completion {
    final filled = [
      fullName,
      role,
      email,
      contactNumber,
    ].where((value) => value.trim().isNotEmpty).length;
    return (filled + (photoBytes == null ? 0 : 1)) / 5;
  }
}

class DemoGuidanceMetric {
  const DemoGuidanceMetric({
    required this.title,
    required this.value,
    required this.description,
    required this.icon,
    required this.color,
    required this.milestone,
  });

  final String title;
  final String value;
  final String description;
  final IconData icon;
  final Color color;
  final String milestone;
}

class DemoManagedStudent {
  const DemoManagedStudent({
    required this.fullName,
    required this.studentId,
    required this.yearLevel,
    required this.program,
    required this.email,
    required this.contactNumber,
    required this.profileCompletion,
    required this.assessments,
    this.uid,
  });

  final String fullName;
  final String studentId;
  final String yearLevel;
  final String program;
  final String email;
  final String contactNumber;
  final double profileCompletion;
  final List<DemoStudentAssessmentRecord> assessments;
  final String? uid;
}

class DemoStudentAssessmentRecord {
  const DemoStudentAssessmentRecord({
    required this.title,
    required this.status,
    required this.sampleSummary,
  });

  final String title;
  final String status;
  final String sampleSummary;

  String get summary {
    if (sampleSummary.contains('available')) return 'Responses available.';
    if (sampleSummary.contains('not yet completed')) return 'In progress.';
    return 'No responses yet.';
  }
}

abstract final class GuidanceDashboardDemoData {
  static const defaultProfile = DemoGuidanceProfile(
    fullName: 'Jamie Santos',
    role: 'Guidance Counselor',
    email: 'jamie.santos@example.edu',
    contactNumber: '+63 917 555 0199',
  );

  // Local, in-memory only. Nothing is saved to an account or device storage.
  static final profileNotifier = ValueNotifier<DemoGuidanceProfile>(
    defaultProfile,
  );

  static DemoGuidanceProfile get profile => profileNotifier.value;

  static void resetProfile() => profileNotifier.value = defaultProfile;

  static const metrics = [
    DemoGuidanceMetric(
      title: 'Registered students',
      value: '1,248',
      description: 'Students on record',
      icon: Icons.people_outline,
      color: Color(0xFF800000),
      milestone: 'UI-M5',
    ),
    DemoGuidanceMetric(
      title: 'Assessment submissions',
      value: '386',
      description: 'Assessment records',
      icon: Icons.assignment_turned_in_outlined,
      color: Color(0xFF365E8D),
      milestone: 'UI-M6',
    ),
    DemoGuidanceMetric(
      title: 'Unread messages',
      value: '4',
      description: 'Unread conversations',
      icon: Icons.mark_chat_unread_outlined,
      color: Color(0xFF8A5A00),
      milestone: 'UI-M7',
    ),
    DemoGuidanceMetric(
      title: 'Published announcements',
      value: '12',
      description: 'Published items',
      icon: Icons.campaign_outlined,
      color: Color(0xFF26734D),
      milestone: 'UI-M8',
    ),
    DemoGuidanceMetric(
      title: 'Emergency Support',
      value: '3',
      description: 'Reports received',
      icon: Icons.health_and_safety_outlined,
      color: Color(0xFF9B3A32),
      milestone: 'UI-M10',
    ),
  ];

  static const students = [
    DemoManagedStudent(
      fullName: 'Alex Rivera',
      studentId: 'DEMO-2026-001',
      yearLevel: '1st Year',
      program: 'BS Psychology',
      email: 'alex.rivera@example.edu',
      contactNumber: '+63 917 555 0101',
      profileCompletion: 0.9,
      assessments: [
        DemoStudentAssessmentRecord(
          title: 'Student Interest',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Personality Reflection',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Aptitude',
          status: 'In progress',
          sampleSummary: 'Sample responses not yet completed.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Achievement',
          status: 'Not started',
          sampleSummary: 'No sample responses in this preview.',
        ),
      ],
    ),
    DemoManagedStudent(
      fullName: 'Morgan Lee',
      studentId: 'DEMO-2026-002',
      yearLevel: '2nd Year',
      program: 'BS Information Technology',
      email: 'morgan.lee@example.edu',
      contactNumber: '+63 917 555 0102',
      profileCompletion: 0.75,
      assessments: [
        DemoStudentAssessmentRecord(
          title: 'Student Interest',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Personality Reflection',
          status: 'In progress',
          sampleSummary: 'Sample responses not yet completed.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Aptitude',
          status: 'Not started',
          sampleSummary: 'No sample responses in this preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Achievement',
          status: 'Not started',
          sampleSummary: 'No sample responses in this preview.',
        ),
      ],
    ),
    DemoManagedStudent(
      fullName: 'Jordan Cruz',
      studentId: 'DEMO-2026-003',
      yearLevel: '3rd Year',
      program: 'BS Education',
      email: 'jordan.cruz@example.edu',
      contactNumber: '+63 917 555 0103',
      profileCompletion: 1,
      assessments: [
        DemoStudentAssessmentRecord(
          title: 'Student Interest',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Personality Reflection',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Aptitude',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Achievement',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
      ],
    ),
    DemoManagedStudent(
      fullName: 'Taylor Flores',
      studentId: 'DEMO-2026-004',
      yearLevel: '4th Year',
      program: 'BS Nursing',
      email: 'taylor.flores@example.edu',
      contactNumber: '+63 917 555 0104',
      profileCompletion: 0.6,
      assessments: [
        DemoStudentAssessmentRecord(
          title: 'Student Interest',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Personality Reflection',
          status: 'Not started',
          sampleSummary: 'No sample responses in this preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Aptitude',
          status: 'Not started',
          sampleSummary: 'No sample responses in this preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Achievement',
          status: 'Not started',
          sampleSummary: 'No sample responses in this preview.',
        ),
      ],
    ),
    DemoManagedStudent(
      fullName: 'Casey Lim',
      studentId: 'DEMO-2026-005',
      yearLevel: '2nd Year',
      program: 'BS Criminology',
      email: 'casey.lim@example.edu',
      contactNumber: '+63 917 555 0105',
      profileCompletion: 0.85,
      assessments: [
        DemoStudentAssessmentRecord(
          title: 'Student Interest',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Personality Reflection',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Aptitude',
          status: 'Completed',
          sampleSummary: 'Sample response set available for preview.',
        ),
        DemoStudentAssessmentRecord(
          title: 'Achievement',
          status: 'In progress',
          sampleSummary: 'Sample responses not yet completed.',
        ),
      ],
    ),
  ];
}
