import 'package:cdot_core/cdot_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MessagesNotifier extends StateNotifier<List<Message>> {
  MessagesNotifier() : super(_seed);

  void markRead(String id) {
    state = [
      for (final m in state) if (m.id == id) m.copyWith(read: true) else m,
    ];
  }

  void acknowledge(String id) {
    state = [
      for (final m in state)
        if (m.id == id) m.copyWith(read: true, acknowledged: true) else m,
    ];
  }

  Message? byId(String id) {
    for (final m in state) {
      if (m.id == id) return m;
    }
    return null;
  }

  static final List<Message> _seed = [
    Message(
      id: 'm_1',
      subject: 'Quarterly security training due',
      body:
          'Please complete the Q2 compliance training before the end of the week. Tap to launch the Training app.',
      sender: 'IT — Compliance Team',
      sentAt: DateTime.now().subtract(const Duration(hours: 3)),
      priority: MessagePriority.important,
      requiresAcknowledgement: true,
    ),
    Message(
      id: 'm_2',
      subject: 'New fleet app rolling out',
      body:
          'We will push the Fleet app to all field devices on Thursday. No action needed on your part.',
      sender: 'IT — Apps Team',
      sentAt: DateTime.now().subtract(const Duration(days: 1)),
      priority: MessagePriority.info,
    ),
    Message(
      id: 'm_3',
      subject: 'Wi-Fi maintenance this weekend',
      body:
          'CDOT-Secure will be unavailable Sunday 02:00–05:00. Use cellular during this window.',
      sender: 'IT — Networks',
      sentAt: DateTime.now().subtract(const Duration(days: 2)),
      priority: MessagePriority.normal,
      read: true,
    ),
  ];
}

final mockMessagesProvider =
    StateNotifierProvider<MessagesNotifier, List<Message>>(
  (ref) => MessagesNotifier(),
);
