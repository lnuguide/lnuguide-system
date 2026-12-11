import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/direct_message_repository.dart';

void main() {
  const conversation = DirectConversation(
    id: 's__g',
    studentUid: 's',
    guidanceUid: 'g',
    studentName: 'Student',
    studentId: 'S1',
    guidanceEmail: 'g@example.com',
  );
  final time = DateTime.utc(2026, 1, 1);
  DirectMessage message(String id, String sender, int seconds) => DirectMessage(
    id: id,
    senderUid: sender,
    text: id,
    createdAt: time.add(Duration(seconds: seconds)),
  );
  DirectConversationStatus status({
    DirectInboxState inbox = const DirectInboxState(),
    DirectReceipt? receipt,
    required List<DirectMessage> messages,
  }) => DirectConversationStatus(
    conversation: conversation,
    inbox: inbox,
    messages: messages,
    ownReceipt: receipt,
    otherReceipt: null,
    uid: 's',
  );

  test(
    'unread counts exclude own messages and honor the exact read cursor',
    () {
      final receipt = DirectReceipt(messageId: 'b', readAt: time);
      final state = status(
        receipt: receipt,
        messages: [
          message('c', 'g', 0),
          message('b', 'g', 0),
          message('a', 'g', 0),
          message('d', 's', 1),
        ],
      );
      expect(state.unreadCount, 1);
      expect(receipt.includes(message('c', 'g', 0)), isFalse);
      expect(receipt.includes(message('b', 'g', 0)), isTrue);
    },
  );

  test('delete hides old messages, reappears after new incoming message', () {
    final inbox = DirectInboxState(
      hiddenAt: time.add(const Duration(seconds: 2)),
    );
    final before = status(inbox: inbox, messages: [message('old', 'g', 1)]);
    expect(before.hidden, isTrue);
    expect(before.unreadCount, 0);
    final after = status(
      inbox: inbox,
      messages: [message('new', 'g', 3), message('old', 'g', 1)],
    );
    expect(after.hidden, isFalse);
    expect(after.unreadCount, 1);
    expect(
      status(inbox: inbox, messages: [message('own', 's', 3)]).hidden,
      isTrue,
    );
  });
}
