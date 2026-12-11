import 'package:flutter/foundation.dart';

enum CommunicationDemoRole { student, guidancePersonnel }

class DemoAnnouncementItem {
  const DemoAnnouncementItem({
    required this.id,
    required this.title,
    required this.body,
    required this.date,
    required this.audience,
    required this.category,
    this.isPublished = true,
    this.linkUrl = '',
    this.createdAt,
    this.author = '',
    this.archived = false,
    this.publishedAt,
  });

  final String id;
  final String title;
  final String body;
  final String date;
  final String audience;
  final String category;
  final bool isPublished;
  final String linkUrl;
  final DateTime? createdAt;
  final String author;
  final bool archived;
  final DateTime? publishedAt;

  DemoAnnouncementItem copyWith({
    String? id,
    String? title,
    String? body,
    String? date,
    String? audience,
    String? category,
    bool? isPublished,
    String? linkUrl,
    DateTime? createdAt,
    String? author,
    bool? archived,
    DateTime? publishedAt,
  }) {
    return DemoAnnouncementItem(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      date: date ?? this.date,
      audience: audience ?? this.audience,
      category: category ?? this.category,
      isPublished: isPublished ?? this.isPublished,
      linkUrl: linkUrl ?? this.linkUrl,
      createdAt: createdAt ?? this.createdAt,
      author: author ?? this.author,
      archived: archived ?? this.archived,
      publishedAt: publishedAt ?? this.publishedAt,
    );
  }
}

class DemoNotificationItem {
  const DemoNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.time,
    required this.category,
    required this.isUnread,
  });

  final String id;
  final String title;
  final String body;
  final String time;
  final String category;
  final bool isUnread;
}

/// Shared by guidance and student screens so a published announcement shows
/// up for students. Local, in-memory only.
abstract final class AnnouncementStore {
  static final notifier = ValueNotifier<List<DemoAnnouncementItem>>(
    List.of(CommunicationDemoData.seedAnnouncements),
  );

  static List<DemoAnnouncementItem> get all => notifier.value;

  static void upsert(DemoAnnouncementItem item) {
    final items = List.of(all);
    final index = items.indexWhere((existing) => existing.id == item.id);
    if (index >= 0) {
      items[index] = item;
    } else {
      items.insert(0, item);
    }
    notifier.value = items;
  }

  static List<DemoAnnouncementItem> publishedFor(String yearLevel) => [
    for (final item in all)
      if (item.isPublished &&
          (item.audience == 'All students' ||
              item.audience == 'Students' ||
              item.audience == yearLevel))
        item,
  ];

  static void reset() =>
      notifier.value = List.of(CommunicationDemoData.seedAnnouncements);
}

abstract final class CommunicationDemoData {
  static const seedAnnouncements = [
    DemoAnnouncementItem(
      id: 'welcome',
      title: 'Welcome to the guidance hub',
      body: 'The Guidance Office is here to support your academic, personal and career journey. Explore your assessments, message the guidance team, and check this page for updates.',
      date: 'Nov 1, 2026',
      audience: 'All students',
      category: 'General',
    ),
    DemoAnnouncementItem(
      id: 'wellbeing',
      title: 'Wellbeing check-in reminder',
      body: 'Take a moment this week to check in with yourself. Wellbeing resources and support options are available through the Guidance Office.',
      date: 'Oct 28, 2026',
      audience: 'Students',
      category: 'Wellbeing',
    ),
    DemoAnnouncementItem(
      id: 'study',
      title: 'Study skills resources',
      body: 'A collection of study planning tips and learning resources is available to all students.',
      date: 'Oct 22, 2026',
      audience: 'All students',
      category: 'Student resources',
      linkUrl: 'https://example.com/study-skills',
    ),
  ];

  // Signed-in sessions show no fictional notifications.
  static bool liveMode = false;

  static List<DemoNotificationItem> get studentNotifications =>
      liveMode ? const [] : _studentSeed;

  static List<DemoNotificationItem> get guidanceNotifications =>
      liveMode ? const [] : _guidanceSeed;

  static const _studentSeed = [
    DemoNotificationItem(
      id: 'assessment-reminder',
      title: 'Assessment reminder',
      body: 'Continue your sample Aptitude assessment when you are ready. This is a fictional notification and does not indicate a saved assessment.',
      time: 'Today · 9:15 AM',
      category: 'Assessment',
      isUnread: true,
    ),
    DemoNotificationItem(
      id: 'announcement-new',
      title: 'New guidance announcement',
      body: 'A sample announcement is available in the LNUGuide preview. No real notification was delivered.',
      time: 'Yesterday · 2:30 PM',
      category: 'Announcement',
      isUnread: false,
    ),
    DemoNotificationItem(
      id: 'message-preview',
      title: 'Sample message preview',
      body: 'A fictional sample conversation is available to preview the messaging interface.',
      time: 'Oct 30 · 11:00 AM',
      category: 'Message',
      isUnread: true,
    ),
  ];

  static const _guidanceSeed = [
    DemoNotificationItem(
      id: 'student-message',
      title: 'Unread message preview',
      body: 'A fictional student conversation is available in the guidance messaging preview.',
      time: 'Today · 10:50 AM',
      category: 'Message',
      isUnread: true,
    ),
    DemoNotificationItem(
      id: 'assessment-submission',
      title: 'Assessment submission sample',
      body: 'This sample notification demonstrates an assessment activity item. No student record was updated.',
      time: 'Yesterday · 3:20 PM',
      category: 'Assessment',
      isUnread: true,
    ),
    DemoNotificationItem(
      id: 'announcement-preview',
      title: 'Announcement preview',
      body: 'A fictional announcement item is included for the notification list UI.',
      time: 'Oct 29 · 1:15 PM',
      category: 'Announcement',
      isUnread: false,
    ),
  ];
}
