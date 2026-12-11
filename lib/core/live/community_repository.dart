import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../demo/communication_demo_data.dart';
import '../../demo/emergency_report_demo_data.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatShortDate(DateTime d) =>
    '${_months[d.month - 1]} ${d.day}, ${d.year}';

String formatShortDateTime(DateTime d) {
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '${formatShortDate(d)} · $hour:$minute ${d.hour >= 12 ? 'PM' : 'AM'}';
}

DateTime? _time(Object? value) => value is Timestamp ? value.toDate() : null;

class EmergencyReport {
  const EmergencyReport({
    required this.id,
    required this.studentUid,
    required this.studentName,
    required this.studentId,
    required this.category,
    required this.description,
    required this.status,
    required this.followUpNote,
    required this.createdAt,
    this.updatedBy,
    this.updatedAt,
    this.priority,
  });

  final String id;
  final String studentUid;
  final String studentName;
  final String studentId;
  final String category;
  final String description;
  final String status;
  final String followUpNote;
  final DateTime? createdAt;
  final String? updatedBy;
  final DateTime? updatedAt;
  final String? priority;

  static const statuses = ['new', 'in_review', 'resolved'];

  static String statusLabel(String status) => switch (status) {
    'in_review' => 'In review',
    'resolved' => 'Resolved',
    _ => 'New',
  };

  factory EmergencyReport.fromMap(String id, Map<String, dynamic> data) =>
      EmergencyReport(
        id: id,
        studentUid: data['studentUid'] as String? ?? '',
        studentName: data['studentName'] as String? ?? '',
        studentId: data['studentId'] as String? ?? '',
        category: data['category'] as String? ?? '',
        description: data['description'] as String? ?? '',
        status: data['status'] as String? ?? 'new',
        followUpNote: data['followUpNote'] as String? ?? '',
        createdAt: _time(data['createdAt']),
        updatedBy: data['updatedBy'] as String?,
        updatedAt: _time(data['updatedAt']),
        priority: data['priority'] as String?,
      );
}

class CommunityException implements Exception {
  const CommunityException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Emergency Support: students create and read their own; guidance reads all
/// and records status and follow-up notes.
abstract class EmergencyReportRepository {
  static EmergencyReportRepository instance =
      FirestoreEmergencyReportRepository();

  Stream<List<EmergencyReport>> watchOwn(String uid);
  Stream<List<EmergencyReport>> watchAll();
  Future<void> submit({
    required String uid,
    required String studentName,
    required String studentId,
    required String category,
    required String description,
  });
  Future<void> update({
    required String id,
    required String status,
    required String followUpNote,
    required String reviewerEmail,
    String? priority,
  });
  Future<void> delete(String id);
}

class FirestoreEmergencyReportRepository implements EmergencyReportRepository {
  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('emergencyReports');

  List<EmergencyReport> _sorted(QuerySnapshot<Map<String, dynamic>> s) {
    final list = [
      for (final d in s.docs) EmergencyReport.fromMap(d.id, d.data()),
    ];
    list.sort(
      (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
        a.createdAt ?? DateTime.now(),
      ),
    );
    return list;
  }

  @override
  Stream<List<EmergencyReport>> watchOwn(String uid) =>
      _col.where('studentUid', isEqualTo: uid).snapshots().map(_sorted);

  @override
  Stream<List<EmergencyReport>> watchAll() => _col.snapshots().map(_sorted);

  @override
  Future<void> submit({
    required String uid,
    required String studentName,
    required String studentId,
    required String category,
    required String description,
  }) async {
    if (!EmergencyReportDemoData.categories.contains(category)) {
      throw const CommunityException('Choose a concern category.');
    }
    try {
      await _col.add({
        'studentUid': uid,
        'studentName': studentName,
        'studentId': studentId,
        'category': category,
        'description': description.trim(),
        'status': 'new',
        'followUpNote': '',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw CommunityException(
        e.code == 'permission-denied'
            ? 'Your account is not allowed to send reports yet.'
            : 'Could not send the report. Check your connection and try again.',
      );
    }
  }

  @override
  Future<void> update({
    required String id,
    required String status,
    required String followUpNote,
    required String reviewerEmail,
    String? priority,
  }) async {
    try {
      final fields = <String, Object>{
        'status': status,
        'followUpNote': followUpNote.trim(),
        'updatedBy': reviewerEmail,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (priority != null) fields['priority'] = priority;
      await _col.doc(id).update(fields);
    } on FirebaseException {
      throw const CommunityException('Could not save the update. Try again.');
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _col.doc(id).delete();
    } on FirebaseException {
      throw const CommunityException('Could not delete the report.');
    }
  }
}

/// Announcements: guidance creates, edits and deletes; verified students read
/// published ones.
abstract class AnnouncementRepository {
  static AnnouncementRepository instance = FirestoreAnnouncementRepository();

  Stream<List<DemoAnnouncementItem>> watch({required bool publishedOnly});
  Future<void> save(DemoAnnouncementItem item, {required String authorEmail});
  Future<void> archive(String id);
  Future<void> delete(String id);
}

class FirestoreAnnouncementRepository implements AnnouncementRepository {
  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('announcements');

  @override
  Stream<List<DemoAnnouncementItem>> watch({required bool publishedOnly}) {
    final Query<Map<String, dynamic>> q = publishedOnly
        ? _col.where('isPublished', isEqualTo: true)
        : _col;
    return q.snapshots().map((s) {
      final rows = [
        for (final d in s.docs)
          (time: _time(d.data()['createdAt']), item: _fromMap(d.id, d.data())),
      ];
      rows.sort(
        (a, b) =>
            (b.time ?? DateTime.now()).compareTo(a.time ?? DateTime.now()),
      );
      return [for (final r in rows) r.item];
    });
  }

  DemoAnnouncementItem _fromMap(String id, Map<String, dynamic> d) {
    final created = _time(d['createdAt']);
    return DemoAnnouncementItem(
      id: id,
      title: d['title'] as String? ?? '',
      body: d['body'] as String? ?? '',
      date: created == null ? 'Just now' : formatShortDate(created),
      audience: d['audience'] as String? ?? 'All students',
      category: d['category'] as String? ?? 'General',
      isPublished: d['isPublished'] as bool? ?? false,
      linkUrl: d['linkUrl'] as String? ?? '',
      createdAt: created,
      author: d['authorName'] as String? ?? '',
      archived: d['archived'] as bool? ?? false,
      publishedAt: _time(d['publishedAt']),
    );
  }

  @override
  Future<void> save(
    DemoAnnouncementItem item, {
    required String authorEmail,
  }) async {
    final fields = {
      'title': item.title,
      'body': item.body,
      'audience': item.audience,
      'category': item.category,
      'linkUrl': item.linkUrl,
      'isPublished': item.isPublished,
      'archived': item.archived,
      if (item.isPublished && item.publishedAt == null)
        'publishedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    try {
      if (item.id.startsWith('draft-')) {
        // The full name is read from the author's guidance profile by UID.
        final uid = FirebaseAuth.instance.currentUser?.uid;
        String? name;
        if (uid != null) {
          final profile = await FirebaseFirestore.instance
              .collection('guidanceProfiles')
              .doc(uid)
              .get();
          name = (profile.data()?['fullName'] as String?)?.trim();
        }
        await _col.add({
          ...fields,
          'createdBy': authorEmail,
          if (uid != null && name != null && name.isNotEmpty) ...{
            'createdByUid': uid,
            'authorName': name,
          },
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await _col.doc(item.id).update(fields);
      }
    } on FirebaseException {
      throw const CommunityException('Could not save the announcement.');
    }
  }

  @override
  Future<void> archive(String id) async {
    try {
      await _col.doc(id).update({
        'archived': true,
        'isPublished': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException {
      throw const CommunityException('Could not archive the announcement.');
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _col.doc(id).delete();
    } on FirebaseException {
      throw const CommunityException('Could not delete the announcement.');
    }
  }
}
