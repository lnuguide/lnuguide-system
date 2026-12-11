import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

abstract class NotificationReadRepository {
  static NotificationReadRepository instance =
      FirestoreNotificationReadRepository();

  Stream<Set<String>> watchReadIds(String uid);
  Future<void> markRead(String uid, Iterable<String> ids);
}

class FirestoreNotificationReadRepository
    implements NotificationReadRepository {
  CollectionReference<Map<String, dynamic>> _receipts(String uid) =>
      FirebaseFirestore.instance
          .collection('notificationReads')
          .doc(uid)
          .collection('items');

  static String _documentId(String id) =>
      base64Url.encode(utf8.encode(id)).replaceAll('=', '');

  @override
  Stream<Set<String>> watchReadIds(String uid) =>
      _receipts(uid).snapshots().map((snapshot) {
        return snapshot.docs.map((document) {
          final id = document.data()['notificationId'];
          if (id is! String || id.isEmpty || _documentId(id) != document.id) {
            throw const FormatException('Invalid notification read receipt.');
          }
          return id;
        }).toSet();
      });

  @override
  Future<void> markRead(String uid, Iterable<String> ids) async {
    final unique = ids.toSet().toList();
    for (final id in unique) {
      if (id.isEmpty || _documentId(id).length > 1500) {
        throw ArgumentError.value(id, 'ids', 'Invalid notification ID.');
      }
    }
    for (var start = 0; start < unique.length; start += 400) {
      final end = (start + 400).clamp(0, unique.length);
      final batch = FirebaseFirestore.instance.batch();
      for (final id in unique.sublist(start, end)) {
        batch.set(_receipts(uid).doc(_documentId(id)), {
          'notificationId': id,
          'readAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }
}
