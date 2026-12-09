import 'package:abyss_chat/features/chat/domain/models/message.dart';

class OutboxEntry {
  final String targetPeerId;
  final Message message;
  final DateTime queuedAt;
  final int retryCount;

  OutboxEntry({
    required this.targetPeerId,
    required this.message,
    required this.queuedAt,
    this.retryCount = 0,
  });

  factory OutboxEntry.fromJson(Map<String, dynamic> json) {
    return OutboxEntry(
      targetPeerId: json['targetPeerId'],
      message: Message.fromJson(json['message']),
      queuedAt: DateTime.parse(json['queuedAt']),
      retryCount: json['retryCount'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'targetPeerId': targetPeerId,
      'message': message.toJson(),
      'queuedAt': queuedAt.toIso8601String(),
      'retryCount': retryCount,
    };
  }
}
