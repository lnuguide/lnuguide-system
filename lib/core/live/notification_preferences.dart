import 'package:cloud_firestore/cloud_firestore.dart';

enum NotificationCategory {
  all,
  message,
  announcement,
  assessment,
  emergency,
  email,
}

class NotificationPreferences {
  const NotificationPreferences({
    this.all = true,
    this.message = true,
    this.announcement = true,
    this.assessment = true,
    this.emergency = true,
    this.email = true,
  });

  final bool all;
  final bool message;
  final bool announcement;
  final bool assessment;
  final bool emergency;
  final bool email;

  bool allows(NotificationCategory category, {bool critical = false}) {
    if (critical) return true;
    return all &&
        switch (category) {
          NotificationCategory.all => true,
          NotificationCategory.message => message,
          NotificationCategory.announcement => announcement,
          NotificationCategory.assessment => assessment,
          NotificationCategory.emergency => emergency,
          NotificationCategory.email => email,
        };
  }

  factory NotificationPreferences.fromMap(Map<String, dynamic>? data) {
    bool field(String key) {
      if (data == null || !data.containsKey(key)) return true;
      final value = data[key];
      if (value is! bool) {
        throw FormatException('Invalid notification preference: $key');
      }
      return value;
    }

    return NotificationPreferences(
      all: field('all'),
      message: field('message'),
      announcement: field('announcement'),
      assessment: field('assessment'),
      emergency: field('emergency'),
      email: field('email'),
    );
  }
}

abstract class NotificationPreferencesRepository {
  static NotificationPreferencesRepository instance =
      FirestoreNotificationPreferencesRepository();

  Stream<NotificationPreferences> watch(String uid);
  Future<void> set(String uid, NotificationCategory category, bool value);
}

class FirestoreNotificationPreferencesRepository
    implements NotificationPreferencesRepository {
  DocumentReference<Map<String, dynamic>> _document(String uid) =>
      FirebaseFirestore.instance.collection('notificationPreferences').doc(uid);

  @override
  Stream<NotificationPreferences> watch(String uid) =>
      _document(uid)
          .snapshots()
          .map((snapshot) => NotificationPreferences.fromMap(snapshot.data()));

  @override
  Future<void> set(String uid, NotificationCategory category, bool value) =>
      _document(uid).set({category.name: value}, SetOptions(merge: true));
}
