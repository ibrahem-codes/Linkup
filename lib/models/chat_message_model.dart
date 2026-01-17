class ChatMessage {
  final String id;
  final String conversationId;
  final String senderUsername;
  final String receiverUsername;
  final String content;
  final DateTime createdAt;
  final bool isRead;

  ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderUsername,
    required this.receiverUsername,
    required this.content,
    required this.createdAt,
    this.isRead = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'conversation_id': conversationId,
      'sender_username': senderUsername,
      'receiver_username': receiverUsername,
      'content': content,
      'created_at': createdAt.toIso8601String(),
      'is_read': isRead,
    };
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] ?? '',
      conversationId: json['conversation_id'] ?? '',
      senderUsername: json['sender_username'] ?? '',
      receiverUsername: json['receiver_username'] ?? '',
      content: json['content'] ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      isRead: json['is_read'] ?? false,
    );
  }
}

class Conversation {
  final String id;
  final String participant1;
  final String participant2;
  final DateTime lastMessageAt;
  final String? lastMessage;
  final int unreadCount;

  Conversation({
    required this.id,
    required this.participant1,
    required this.participant2,
    required this.lastMessageAt,
    this.lastMessage,
    this.unreadCount = 0,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'participant1': participant1,
      'participant2': participant2,
      'last_message_at': lastMessageAt.toIso8601String(),
      'last_message': lastMessage,
      'unread_count': unreadCount,
    };
  }

  factory Conversation.fromJson(Map<String, dynamic> json) {
    return Conversation(
      id: json['id'] ?? '',
      participant1: json['participant1'] ?? json['participant_1'] ?? '',
      participant2: json['participant2'] ?? json['participant_2'] ?? '',
      lastMessageAt: json['last_message_at'] != null
          ? DateTime.parse(json['last_message_at'])
          : DateTime.now(),
      lastMessage: json['last_message'],
      unreadCount: json['unread_count'] ?? 0,
    );
  }
}

