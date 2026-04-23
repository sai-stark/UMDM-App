import 'package:meta/meta.dart';

import '../enums/message_priority.dart';

@immutable
class Message {
  const Message({
    required this.id,
    required this.subject,
    required this.body,
    required this.sender,
    required this.sentAt,
    required this.priority,
    this.read = false,
    this.requiresAcknowledgement = false,
    this.acknowledged = false,
  });

  final String id;
  final String subject;
  final String body;
  final String sender;
  final DateTime sentAt;
  final MessagePriority priority;
  final bool read;
  final bool requiresAcknowledgement;
  final bool acknowledged;

  Message copyWith({
    bool? read,
    bool? acknowledged,
  }) {
    return Message(
      id: id,
      subject: subject,
      body: body,
      sender: sender,
      sentAt: sentAt,
      priority: priority,
      read: read ?? this.read,
      requiresAcknowledgement: requiresAcknowledgement,
      acknowledged: acknowledged ?? this.acknowledged,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Message &&
          other.id == id &&
          other.subject == subject &&
          other.body == body &&
          other.sender == sender &&
          other.sentAt == sentAt &&
          other.priority == priority &&
          other.read == read &&
          other.requiresAcknowledgement == requiresAcknowledgement &&
          other.acknowledged == acknowledged);

  @override
  int get hashCode => Object.hash(
        id,
        subject,
        body,
        sender,
        sentAt,
        priority,
        read,
        requiresAcknowledgement,
        acknowledged,
      );
}
