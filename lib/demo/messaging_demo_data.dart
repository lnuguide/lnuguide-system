enum MessagingDemoRole { student, guidancePersonnel }

class DemoChatMessage {
  const DemoChatMessage({
    required this.text,
    required this.timestamp,
    required this.isOutgoing,
    this.seenAt,
  });

  final String text;
  final String timestamp;
  final bool isOutgoing;

  /// Demo-only read receipt. Real "Seen" times need backend read tracking, so
  /// messages written in the preview never get one.
  final String? seenAt;
}

class DemoConversation {
  const DemoConversation({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.initials,
    required this.updatedAt,
    required this.unreadCount,
    required this.messages,
  });

  final String id;
  final String name;
  final String subtitle;
  final String initials;
  final String updatedAt;
  final int unreadCount;
  final List<DemoChatMessage> messages;
}

abstract final class MessagingDemoData {
  static List<DemoConversation> conversationsFor(MessagingDemoRole role) {
    if (role == MessagingDemoRole.student) {
      return [
        const DemoConversation(
          id: 'guidance-office',
          name: 'Guidance Office',
          subtitle: 'Student Wellness and Guidance',
          initials: 'GO',
          updatedAt: '10:42 AM',
          unreadCount: 2,
          messages: [
            DemoChatMessage(
              text: 'Hello Alex, welcome to the guidance messaging preview.',
              timestamp: '10:30 AM',
              isOutgoing: false,
            ),
            DemoChatMessage(
              text:
                  'You can use this sample thread to explore the chat layout.',
              timestamp: '10:32 AM',
              isOutgoing: false,
            ),
            DemoChatMessage(
              text: 'Thank you. I would like to learn about student support.',
              timestamp: '10:35 AM',
              isOutgoing: true,
              seenAt: '10:40 AM',
            ),
            DemoChatMessage(
              text: 'Of course. This preview is fictional and does not contact staff.',
              timestamp: '10:42 AM',
              isOutgoing: false,
            ),
          ],
        ),
        const DemoConversation(
          id: 'jamie-santos',
          name: 'Jamie Santos',
          subtitle: 'Guidance Counselor',
          initials: 'JS',
          updatedAt: 'Yesterday',
          unreadCount: 0,
          messages: [
            DemoChatMessage(
              text: 'Hi Alex, I am available for a sample check-in.',
              timestamp: 'Yesterday',
              isOutgoing: false,
            ),
            DemoChatMessage(
              text: 'Thanks, I will take a look at the demo resources.',
              timestamp: 'Yesterday',
              isOutgoing: true,
              seenAt: 'Yesterday',
            ),
          ],
        ),
        const DemoConversation(
          id: 'wellness-team',
          name: 'Student Wellness Team',
          subtitle: 'Guidance support',
          initials: 'SW',
          updatedAt: 'Mon',
          unreadCount: 1,
          messages: [
            DemoChatMessage(
              text: 'This is a fictional sample group conversation.',
              timestamp: 'Mon',
              isOutgoing: false,
            ),
          ],
        ),
      ];
    }

    return [
      const DemoConversation(
        id: 'alex-rivera',
        name: 'Alex Rivera',
        subtitle: 'BS Psychology · 2nd Year',
        initials: 'AR',
        updatedAt: '11:06 AM',
        unreadCount: 1,
        messages: [
          DemoChatMessage(
            text: 'Hello, I have a question about the guidance resources.',
            timestamp: '10:50 AM',
            isOutgoing: false,
          ),
          DemoChatMessage(
            text: 'Hello Alex. This sample thread shows the staff reply view.',
            timestamp: '10:55 AM',
            isOutgoing: true,
            seenAt: '11:00 AM',
          ),
          DemoChatMessage(
            text: 'Great, thank you for the information.',
            timestamp: '11:06 AM',
            isOutgoing: false,
          ),
        ],
      ),
      const DemoConversation(
        id: 'morgan-lee',
        name: 'Morgan Lee',
        subtitle: 'BS Information Technology · 2nd Year',
        initials: 'ML',
        updatedAt: 'Yesterday',
        unreadCount: 0,
        messages: [
          DemoChatMessage(
            text: 'I reviewed the sample student resources.',
            timestamp: 'Yesterday',
            isOutgoing: false,
          ),
          DemoChatMessage(
            text: 'Glad the preview was helpful.',
            timestamp: 'Yesterday',
            isOutgoing: true,
          ),
        ],
      ),
      const DemoConversation(
        id: 'taylor-flores',
        name: 'Taylor Flores',
        subtitle: 'BS Nursing · 4th Year',
        initials: 'TF',
        updatedAt: 'Tue',
        unreadCount: 3,
        messages: [
          DemoChatMessage(
            text: 'Could I see the sample assessment information?',
            timestamp: 'Tue',
            isOutgoing: false,
          ),
        ],
      ),
    ];
  }
}
