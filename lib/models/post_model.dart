class CommentModel {
  final String id;
  final String authorUsername;
  final String authorType;
  final String content;
  final DateTime createdAt;
  final List<String> likedBy;
  final List<String> dislikedBy;
  final String? parentCommentId;
  final List<CommentModel> replies;

  CommentModel({
    required this.id,
    required this.authorUsername,
    required this.authorType,
    required this.content,
    required this.createdAt,
    List<String>? likedBy,
    List<String>? dislikedBy,
    this.parentCommentId,
    List<CommentModel>? replies,
  })  : likedBy = likedBy ?? [],
        dislikedBy = dislikedBy ?? [],
        replies = replies ?? [];

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'authorUsername': authorUsername,
      'authorType': authorType,
      'content': content,
      'createdAt': createdAt.toIso8601String(),
      'likedBy': likedBy,
      'dislikedBy': dislikedBy,
      'parentCommentId': parentCommentId,
      'replies': replies.map((r) => r.toJson()).toList(),
    };
  }

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    // دعم كل من camelCase و snake_case (للتوافق مع Supabase)
    return CommentModel(
      id: json['id'] ?? '',
      authorUsername: json['authorUsername'] ?? json['author_username'] ?? '',
      authorType: json['authorType'] ?? json['author_type'] ?? '',
      content: json['content'] ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : (json['created_at'] != null
              ? DateTime.parse(json['created_at'])
              : DateTime.now()),
      likedBy: json['likedBy'] != null
          ? List<String>.from(json['likedBy'])
          : (json['liked_by'] != null
              ? List<String>.from(json['liked_by'])
              : []),
      dislikedBy: json['dislikedBy'] != null
          ? List<String>.from(json['dislikedBy'])
          : (json['disliked_by'] != null
              ? List<String>.from(json['disliked_by'])
              : []),
      parentCommentId: json['parentCommentId'] ?? json['parent_comment_id'],
      replies: json['replies'] != null
          ? (json['replies'] as List)
              .map((r) => CommentModel.fromJson(r))
              .toList()
          : [],
    );
  }
}

class PostModel {
  final String id;
  final String authorUsername;
  final String authorType;
  final String content;
  final String? imagePath; // مسار الصورة (اختياري)
  final DateTime createdAt;
  final List<CommentModel> comments;
  final List<String> likedBy; // قائمة المستخدمين الذين أعجبوا بالمنشور
  final List<String> dislikedBy; // قائمة المستخدمين الذين لم يعجبهم المنشور

  PostModel({
    required this.id,
    required this.authorUsername,
    required this.authorType,
    required this.content,
    this.imagePath,
    required this.createdAt,
    List<CommentModel>? comments,
    List<String>? likedBy,
    List<String>? dislikedBy,
  })  : comments = comments ?? [],
        likedBy = likedBy ?? [],
        dislikedBy = dislikedBy ?? [];

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'authorUsername': authorUsername,
      'authorType': authorType,
      'content': content,
      'imagePath': imagePath,
      'createdAt': createdAt.toIso8601String(),
      'comments': comments.map((c) => c.toJson()).toList(),
      'likedBy': likedBy,
      'dislikedBy': dislikedBy,
    };
  }

  factory PostModel.fromJson(Map<String, dynamic> json) {
    // دعم كل من camelCase و snake_case (للتوافق مع Supabase)
    final commentsData = json['comments'] ?? json['post_comments'] ?? [];

    return PostModel(
      id: json['id'] ?? '',
      authorUsername: json['authorUsername'] ?? json['author_username'] ?? '',
      authorType: json['authorType'] ?? json['author_type'] ?? '',
      content: json['content'] ?? '',
      imagePath: json['imagePath'] ?? json['image_path'],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : (json['created_at'] != null
              ? DateTime.parse(json['created_at'])
              : DateTime.now()),
      comments: commentsData is List
          ? commentsData.map((c) => CommentModel.fromJson(c)).toList()
          : [],
      likedBy: json['likedBy'] != null
          ? List<String>.from(json['likedBy'])
          : (json['liked_by'] != null
              ? List<String>.from(json['liked_by'])
              : []),
      dislikedBy: json['dislikedBy'] != null
          ? List<String>.from(json['dislikedBy'])
          : (json['disliked_by'] != null
              ? List<String>.from(json['disliked_by'])
              : []),
    );
  }
}
