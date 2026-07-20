import 'package:cdot_core/cdot_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MessagesNotifier extends StateNotifier<List<Message>> {
  MessagesNotifier() : super(_seed);

  void markRead(String id) {
    state = [
      for (final m in state)
        if (m.id == id) m.copyWith(read: true) else m,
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

  // No messages API yet — start empty so the UI shows its "no messages"
  // state instead of fabricated announcements.
  static const List<Message> _seed = [];
}

final mockMessagesProvider =
    StateNotifierProvider<MessagesNotifier, List<Message>>(
  (ref) => MessagesNotifier(),
);
