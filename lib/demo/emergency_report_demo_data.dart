class DemoEmergencyReport {
  const DemoEmergencyReport({
    required this.id,
    required this.studentName,
    required this.category,
    required this.date,
    required this.summary,
    required this.status,
    required this.followUpPreview,
  });

  final String id;
  final String studentName;
  final String category;
  final String date;
  final String summary;
  final String status;
  final String followUpPreview;
}

abstract final class EmergencyReportDemoData {
  /// Single category list shared by the student form and the guidance list.
  static const categories = [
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

  static const reports = [
    DemoEmergencyReport(
      id: 'DEMO-ER-001',
      studentName: 'Alex Rivera',
      category: 'Mental Health or Emotional Crisis',
      date: 'Nov 3, 2026',
      summary:
          'Sample request for a check-in about balancing class commitments.',
      status: 'Sample: new',
      followUpPreview: 'Sample note: share the student support directory.',
    ),
    DemoEmergencyReport(
      id: 'DEMO-ER-002',
      studentName: 'Morgan Lee',
      category: 'Bullying or Cyberbullying',
      date: 'Nov 2, 2026',
      summary:
          'Sample request to discuss study routines and available resources.',
      status: 'Sample: follow-up',
      followUpPreview: 'Sample note: offer a guidance appointment preview.',
    ),
    DemoEmergencyReport(
      id: 'DEMO-ER-003',
      studentName: 'Jordan Cruz',
      category: 'Other Urgent Student Concerns',
      date: 'Oct 30, 2026',
      summary: 'Sample request for information about campus support options.',
      status: 'Sample: closed',
      followUpPreview: 'Sample note: resource information previewed.',
    ),
  ];
}
