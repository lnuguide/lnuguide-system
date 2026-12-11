import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'live_backend.dart';

class GuidanceContact {
  const GuidanceContact({required this.uid, required this.email, this.name});
  final String uid;
  final String email;
  final String? name;

  String get displayName =>
      name == null || name!.trim().isEmpty ? email : name!.trim();
}

class DirectConversation {
  const DirectConversation({
    required this.id,
    required this.studentUid,
    required this.guidanceUid,
    required this.studentName,
    required this.studentId,
    required this.guidanceEmail,
  });
  final String id;
  final String studentUid;
  final String guidanceUid;
  final String studentName;
  final String studentId;
  final String guidanceEmail;

  factory DirectConversation.fromMap(String id, Map<String, dynamic> data) =>
      DirectConversation(
        id: id,
        studentUid: data['studentUid'] as String,
        guidanceUid: data['guidanceUid'] as String,
        studentName: data['studentName'] as String,
        studentId: data['studentId'] as String,
        guidanceEmail: data['guidanceEmail'] as String,
      );
}

class DirectMessage {
  const DirectMessage({
    required this.id,
    required this.senderUid,
    required this.text,
    required this.createdAt,
  });
  final String id;
  final String senderUid;
  final String text;
  final DateTime? createdAt;
}

class DirectReceipt {
  const DirectReceipt({required this.messageId, required this.readAt});
  final String messageId;
  final DateTime readAt;

  bool includes(DirectMessage message) {
    final time = message.createdAt;
    if (time == null) return false;
    final order = time.compareTo(readAt);
    return order < 0 || (order == 0 && message.id.compareTo(messageId) <= 0);
  }
}

class DirectInboxState {
  const DirectInboxState({this.archived = false, this.hiddenAt});
  final bool archived;
  final DateTime? hiddenAt;
}

class DirectConversationStatus {
  const DirectConversationStatus({
    required this.conversation,
    required this.inbox,
    required this.messages,
    required this.ownReceipt,
    required this.otherReceipt,
    required this.uid,
  });
  final DirectConversation conversation;
  final DirectInboxState inbox;
  final List<DirectMessage> messages;
  final DirectReceipt? ownReceipt;
  final DirectReceipt? otherReceipt;
  final String uid;

  bool get hidden =>
      inbox.hiddenAt != null &&
      !messages.any(
        (message) =>
            message.senderUid != uid &&
            message.createdAt != null &&
            message.createdAt!.isAfter(inbox.hiddenAt!),
      );

  int get unreadCount => hidden
      ? 0
      : messages
            .where(
              (message) =>
                  message.senderUid != uid &&
                  (inbox.hiddenAt == null ||
                      (message.createdAt != null &&
                          message.createdAt!.isAfter(inbox.hiddenAt!))) &&
                  !(ownReceipt?.includes(message) ?? false),
            )
            .length;
}

abstract class DirectMessageRepository {
  static DirectMessageRepository instance = FirestoreDirectMessageRepository();

  Future<List<GuidanceContact>> contacts();
  Stream<List<DirectConversation>> conversations({
    required String uid,
    required bool isGuidance,
  });
  Stream<List<DirectMessage>> messages(String conversationId);
  Stream<List<DirectConversationStatus>> inbox({
    required String uid,
    required bool isGuidance,
  });
  Future<void> setArchived({
    required String conversationId,
    required String uid,
    required bool archived,
  });
  Future<void> hide({required String conversationId, required String uid});
  Future<void> restore({required String conversationId, required String uid});
  Future<void> markRead({
    required String conversationId,
    required String uid,
    required DirectMessage message,
  });
  Future<void> start({
    required String studentUid,
    required String studentName,
    required String studentId,
    required GuidanceContact contact,
  });
  Future<void> send({
    required String conversationId,
    required String senderUid,
    required String text,
  });
}

class FirestoreDirectMessageRepository implements DirectMessageRepository {
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  final _client = http.Client();

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _firestore.collection('directConversations');

  @override
  Future<List<GuidanceContact>> contacts() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null || token.isEmpty) {
      throw StateError('Please sign in again.');
    }
    final response = await _client
        .get(
          LiveBackend.endpoint('guidance-directory'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 20));
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid directory response.');
    }
    if (response.statusCode != 200) {
      final message = data['message'];
      throw StateError(
        message is String ? message : 'Could not load Guidance Personnel.',
      );
    }
    final staff = data['staff'];
    if (staff is! List) {
      throw const FormatException('Invalid directory response.');
    }
    return staff.map((item) {
      if (item is! Map ||
          item['uid'] is! String ||
          item['email'] is! String ||
          (item['uid'] as String).isEmpty ||
          (item['email'] as String).isEmpty ||
          (item['name'] != null && item['name'] is! String)) {
        throw const FormatException('Invalid Guidance contact.');
      }
      return GuidanceContact(
        uid: item['uid'] as String,
        email: item['email'] as String,
        name: item['name'] as String?,
      );
    }).toList();
  }

  @override
  Stream<List<DirectConversation>> conversations({
    required String uid,
    required bool isGuidance,
  }) => _conversations
      .where(isGuidance ? 'guidanceUid' : 'studentUid', isEqualTo: uid)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => DirectConversation.fromMap(doc.id, doc.data()))
            .toList(),
      );

  @override
  Stream<List<DirectMessage>> messages(String conversationId) => _conversations
      .doc(conversationId)
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .orderBy(FieldPath.documentId, descending: true)
      .snapshots(includeMetadataChanges: true)
      .map(
        (snapshot) => snapshot.docs
            .where((doc) => !doc.metadata.hasPendingWrites)
            .map((doc) {
              final data = doc.data();
              final timestamp = data['createdAt'];
              if (timestamp is! Timestamp) {
                throw const FormatException('Invalid message timestamp.');
              }
              return DirectMessage(
                id: doc.id,
                senderUid: data['senderUid'] as String,
                text: data['text'] as String,
                createdAt: timestamp.toDate(),
              );
            })
            .toList(),
      );

  Stream<DirectConversationStatus> _watchStatus(
    DirectConversation conversation,
    String uid,
  ) {
    final ref = _conversations.doc(conversation.id);
    final otherUid = uid == conversation.studentUid
        ? conversation.guidanceUid
        : conversation.studentUid;
    final controller = StreamController<DirectConversationStatus>();
    final subs = <StreamSubscription<dynamic>>[];
    DirectInboxState? inbox;
    List<DirectMessage>? loadedMessages;
    DirectReceipt? own;
    DirectReceipt? other;
    var ownLoaded = false;
    var otherLoaded = false;
    void emit() {
      if (inbox != null &&
          loadedMessages != null &&
          ownLoaded &&
          otherLoaded &&
          !controller.isClosed) {
        controller.add(
          DirectConversationStatus(
            conversation: conversation,
            inbox: inbox!,
            messages: loadedMessages!,
            ownReceipt: own,
            otherReceipt: other,
            uid: uid,
          ),
        );
      }
    }

    DirectReceipt? parseReceipt(Map<String, dynamic>? data) {
      if (data == null) return null;
      final time = data['readAt'];
      final id = data['messageId'];
      if (time is! Timestamp || id is! String || id.isEmpty) {
        throw const FormatException('Invalid read receipt.');
      }
      return DirectReceipt(messageId: id, readAt: time.toDate());
    }

    controller.onListen = () {
      subs.add(
        ref.collection('inbox').doc(uid).snapshots().listen((snapshot) {
          final data = snapshot.data();
          final hidden = data?['hiddenAt'];
          if ((hidden != null && hidden is! Timestamp) ||
              (data != null && data['archived'] is! bool)) {
            controller.addError(const FormatException('Invalid inbox state.'));
            return;
          }
          inbox = DirectInboxState(
            archived: data == null ? false : data['archived'] as bool,
            hiddenAt: hidden is Timestamp ? hidden.toDate() : null,
          );
          emit();
        }, onError: controller.addError),
      );
      subs.add(
        messages(conversation.id).listen((value) {
          loadedMessages = value;
          emit();
        }, onError: controller.addError),
      );
      void watchReceipt(String recipient, bool isOwn) {
        subs.add(
          ref.collection('receipts').doc(recipient).snapshots().listen((
            snapshot,
          ) {
            try {
              final receipt = parseReceipt(snapshot.data());
              if (isOwn) {
                own = receipt;
                ownLoaded = true;
              } else {
                other = receipt;
                otherLoaded = true;
              }
              emit();
            } on FormatException catch (error, stack) {
              controller.addError(error, stack);
            }
          }, onError: controller.addError),
        );
      }

      watchReceipt(uid, true);
      watchReceipt(otherUid, false);
    };
    controller.onCancel = () async {
      for (final sub in subs) {
        await sub.cancel();
      }
    };
    return controller.stream;
  }

  @override
  Stream<List<DirectConversationStatus>> inbox({
    required String uid,
    required bool isGuidance,
  }) {
    final controller = StreamController<List<DirectConversationStatus>>();
    final watchers = <String, StreamSubscription<DirectConversationStatus>>{};
    final states = <String, DirectConversationStatus>{};
    StreamSubscription<List<DirectConversation>>? outer;
    var generation = 0;
    controller.onListen = () {
      outer = conversations(uid: uid, isGuidance: isGuidance).listen((
        items,
      ) async {
        final current = ++generation;
        final oldWatchers = watchers.values.toList();
        watchers.clear();
        states.clear();
        for (final watcher in oldWatchers) {
          await watcher.cancel();
        }
        if (current != generation || controller.isClosed) return;
        if (items.isEmpty) {
          controller.add(const []);
          return;
        }
        for (final item in items) {
          watchers[item.id] = _watchStatus(item, uid).listen((value) {
            if (current != generation) return;
            states[item.id] = value;
            if (states.length == items.length && !controller.isClosed) {
              controller.add([for (final item in items) states[item.id]!]);
            }
          }, onError: controller.addError);
        }
      }, onError: controller.addError);
    };
    controller.onCancel = () async {
      generation++;
      await outer?.cancel();
      for (final watcher in watchers.values) {
        await watcher.cancel();
      }
    };
    return controller.stream;
  }

  Future<void> _updateInbox(
    String conversationId,
    String uid,
    Map<String, Object?> changes,
  ) async {
    final ref = _conversations.doc(conversationId).collection('inbox').doc(uid);
    await _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      final data = snapshot.data();
      tx.set(ref, {
        'archived': data?['archived'] as bool? ?? false,
        'hiddenAt': data?['hiddenAt'],
        ...changes,
      });
    });
  }

  @override
  Future<void> setArchived({
    required String conversationId,
    required String uid,
    required bool archived,
  }) => _updateInbox(conversationId, uid, {'archived': archived});

  @override
  Future<void> hide({required String conversationId, required String uid}) =>
      _updateInbox(conversationId, uid, {
        'archived': false,
        'hiddenAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> restore({required String conversationId, required String uid}) =>
      _updateInbox(conversationId, uid, {'archived': false, 'hiddenAt': null});

  @override
  Future<void> markRead({
    required String conversationId,
    required String uid,
    required DirectMessage message,
  }) async {
    final time = message.createdAt;
    if (time == null) {
      throw StateError('Cannot mark an unconfirmed message as read.');
    }
    final ref = _conversations
        .doc(conversationId)
        .collection('receipts')
        .doc(uid);
    await _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      final data = snapshot.data();
      if (data != null) {
        final previous = DirectReceipt(
          messageId: data['messageId'] as String,
          readAt: (data['readAt'] as Timestamp).toDate(),
        );
        if (previous.includes(message)) return;
      }
      tx.set(ref, {
        'messageId': message.id,
        'readAt': Timestamp.fromDate(time),
      });
    });
  }

  @override
  Future<void> start({
    required String studentUid,
    required String studentName,
    required String studentId,
    required GuidanceContact contact,
  }) => _conversations.doc('${studentUid}__${contact.uid}').set({
    'studentUid': studentUid,
    'guidanceUid': contact.uid,
    'studentName': studentName,
    'studentId': studentId,
    'guidanceEmail': contact.email,
    'createdAt': FieldValue.serverTimestamp(),
  });

  @override
  Future<void> send({
    required String conversationId,
    required String senderUid,
    required String text,
  }) async {
    await _conversations.doc(conversationId).collection('messages').add({
      'senderUid': senderUid,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
