class NotificationModel {
  final String id;
  final String userId;
  final String type;
  final String? postId;
  final String? commentId;
  final String? authorUsername;
  final String? authorType;
  final String? content;
  final DateTime createdAt;
  final bool isRead;

  NotificationModel({
    required this.id,
    required this.userId,
    required this.type,
    this.postId,
    this.commentId,
    this.authorUsername,
    this.authorType,
    this.content,
    required this.createdAt,
    this.isRead = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'type': type,
      'post_id': postId,
      'comment_id': commentId,
      'author_username': authorUsername,
      'author_type': authorType,
      'content': content,
      'created_at': createdAt.toIso8601String(),
      'is_read': isRead,
    };
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] ?? json['id'] ?? '',
      userId: json['user_id'] ?? json['userId'] ?? '',
      type: json['type'] ?? '',
      postId: json['post_id'] ?? json['postId'],
      commentId: json['comment_id'] ?? json['commentId'],
      authorUsername: json['author_username'] ?? json['authorUsername'],
      authorType: json['author_type'] ?? json['authorType'],
      content: json['content'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : (json['createdAt'] != null
              ? DateTime.parse(json['createdAt'])
              : DateTime.now()),
      isRead: json['is_read'] ?? json['isRead'] ?? false,
    );
  }

  NotificationModel copyWith({
    String? id,
    String? userId,
    String? type,
    String? postId,
    String? commentId,
    String? authorUsername,
    String? authorType,
    String? content,
    DateTime? createdAt,
    bool? isRead,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      postId: postId ?? this.postId,
      commentId: commentId ?? this.commentId,
      authorUsername: authorUsername ?? this.authorUsername,
      authorType: authorType ?? this.authorType,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
    );
  }
}
