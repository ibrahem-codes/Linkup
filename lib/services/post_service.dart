import 'package:flutter/foundation.dart' show debugPrint;
import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/post_model.dart';
import '../config/supabase_config.dart';
import 'notification_service.dart';
import 'user_service.dart';

class PostService {
  static final SupabaseClient _supabase = SupabaseConfig.client;
  static final Random _rng = Random();

  static List<CommentModel> _buildMainCommentsWithReplies(
    List<CommentModel> allComments,
  ) {
    final List<CommentModel> mainComments = [];
    final Map<String, List<CommentModel>> repliesByParent = {};

    for (final c in allComments) {
      final parentId = c.parentCommentId;
      if (parentId == null || parentId.isEmpty) {
        mainComments.add(c);
      } else {
        (repliesByParent[parentId] ??= []).add(c);
      }
    }

    return mainComments.map((mainComment) {
      final replies = repliesByParent[mainComment.id] ?? const <CommentModel>[];
      return CommentModel(
        id: mainComment.id,
        authorUsername: mainComment.authorUsername,
        authorType: mainComment.authorType,
        content: mainComment.content,
        createdAt: mainComment.createdAt,
        likedBy: mainComment.likedBy,
        dislikedBy: mainComment.dislikedBy,
        parentCommentId: mainComment.parentCommentId,
        replies: replies,
      );
    }).toList();
  }

  // الحصول على منشورات مستخدم معين
  static Future<List<PostModel>> getPostsByUsername(String username) async {
    try {
      final postsResponse = await _supabase
          .from('posts')
          .select('*')
          .eq('author_username', username)
          .order('created_at', ascending: false);

      final rawPosts = (postsResponse as List).cast<dynamic>();
      if (rawPosts.isEmpty) return [];

      final postIds = rawPosts
          .map((p) => p is Map ? p['id']?.toString() : null)
          .whereType<String>()
          .where((id) => id.trim().isNotEmpty)
          .toList();

      final commentsByPostId = <String, List<CommentModel>>{};
      if (postIds.isNotEmpty) {
        final commentsResponse = await _supabase
            .from('post_comments')
            .select('*')
            .inFilter('post_id', postIds)
            .order('created_at', ascending: true);

        for (final c in (commentsResponse as List)) {
          if (c is! Map) continue;
          final pid = c['post_id']?.toString() ?? '';
          if (pid.trim().isEmpty) continue;
          final cm = CommentModel.fromJson(Map<String, dynamic>.from(c));
          (commentsByPostId[pid] ??= []).add(cm);
        }
      }

      final List<PostModel> posts = [];
      for (final postData in rawPosts) {
        if (postData is! Map) continue;
        final postId = postData['id']?.toString() ?? '';
        final allComments = commentsByPostId[postId] ?? const <CommentModel>[];
        final mainCommentsList = _buildMainCommentsWithReplies(allComments);
        postData['comments'] = mainCommentsList.map((c) => c.toJson()).toList();
        posts.add(PostModel.fromJson(Map<String, dynamic>.from(postData)));
      }

      return posts;
    } catch (e) {
      debugPrint('Error getting posts by username: $e');
      return [];
    }
  }

  // الحصول على جميع المنشورات
  static Future<List<PostModel>> getAllPosts() async {
    try {
      final postsResponse = await _supabase
          .from('posts')
          .select('*')
          .order('created_at', ascending: false);

      final rawPosts = (postsResponse as List).cast<dynamic>();
      if (rawPosts.isEmpty) return [];

      final postIds = rawPosts
          .map((p) => p is Map ? p['id']?.toString() : null)
          .whereType<String>()
          .where((id) => id.trim().isNotEmpty)
          .toList();

      final commentsByPostId = <String, List<CommentModel>>{};
      if (postIds.isNotEmpty) {
        final commentsResponse = await _supabase
            .from('post_comments')
            .select('*')
            .inFilter('post_id', postIds)
            .order('created_at', ascending: true);

        for (final c in (commentsResponse as List)) {
          if (c is! Map) continue;
          final pid = c['post_id']?.toString() ?? '';
          if (pid.trim().isEmpty) continue;
          final cm = CommentModel.fromJson(Map<String, dynamic>.from(c));
          (commentsByPostId[pid] ??= []).add(cm);
        }
      }

      final List<PostModel> posts = [];
      for (final postData in rawPosts) {
        if (postData is! Map) continue;
        final postId = postData['id']?.toString() ?? '';
        final allComments = commentsByPostId[postId] ?? const <CommentModel>[];
        final mainCommentsList = _buildMainCommentsWithReplies(allComments);
        postData['comments'] = mainCommentsList.map((c) => c.toJson()).toList();
        posts.add(PostModel.fromJson(Map<String, dynamic>.from(postData)));
      }

      return posts;
    } catch (e) {
      debugPrint('Error getting all posts: $e');
      return [];
    }
  }

  // إنشاء منشور جديد
  static Future<PostModel> createPost({
    required String authorUsername,
    required String authorType,
    required String content,
    String? imagePath,
  }) async {
    try {
      final postId =
          '${DateTime.now().microsecondsSinceEpoch}_${1000 + _rng.nextInt(9000)}';

      final response = await _supabase
          .from('posts')
          .insert({
            'id': postId,
            'author_username': authorUsername,
            'author_type': authorType,
            'content': content,
            'image_path': imagePath,
            'created_at': DateTime.now().toIso8601String(),
            'liked_by': [],
            'disliked_by': [],
          })
          .select()
          .single();
      // Favorite-post notifications are now handled in the database via trigger
      // (works reliably under RLS and also covers posts created outside the app).

      return PostModel.fromJson(response);
    } catch (e) {
      debugPrint('Error creating post: $e');
      rethrow;
    }
  }

  // إضافة تعليق
  static Future<void> addComment({
    required String postId,
    required String authorUsername,
    required String authorType,
    required String content,
    String? parentCommentId,
  }) async {
    try {
      // Popularity rule:
      // +5 once per commenter per post (counted only for the first comment/reply).
      bool alreadyCommentedOnThisPost = false;
      try {
        final existing = await _supabase
            .from('post_comments')
            .select('id')
            .eq('post_id', postId)
            .eq('author_username', authorUsername)
            .limit(1);
        alreadyCommentedOnThisPost = (existing as List).isNotEmpty;
      } catch (_) {
        // If we can't check (RLS etc), we won't award the +5 here.
        alreadyCommentedOnThisPost = true;
      }

      final commentId =
          '${DateTime.now().microsecondsSinceEpoch}_${1000 + _rng.nextInt(9000)}';

      await _supabase.from('post_comments').insert({
        'id': commentId,
        'post_id': postId,
        'author_username': authorUsername,
        'author_type': authorType,
        'content': content,
        'created_at': DateTime.now().toIso8601String(),
        'parent_comment_id': parentCommentId,
        'liked_by': [],
        'disliked_by': [],
      });

      // إرسال تنبيه لصاحب المنشور
      try {
        final post = await _supabase
            .from('posts')
            .select('author_username')
            .eq('id', postId)
            .single();

        final postAuthorUsername = post['author_username'];
        if (postAuthorUsername != null &&
            postAuthorUsername != authorUsername) {
          // Popularity: +5 once per user per post.
          if (!alreadyCommentedOnThisPost) {
            UserService.adjustPopularityForUsername(
              targetUsername: postAuthorUsername.toString(),
              delta: 5,
            );
          }

          // الحصول على معرف صاحب المنشور
          final postAuthor = await _supabase
              .from('users')
              .select('id')
              .eq('username', postAuthorUsername)
              .maybeSingle();

          if (postAuthor != null) {
            await NotificationService.createNotification(
              userId: postAuthor['id'],
              type: 'comment',
              postId: postId,
              commentId: commentId,
              authorUsername: authorUsername,
              authorType: authorType,
              content: content.length > 50
                  ? '${content.substring(0, 50)}...'
                  : content,
            );
          }
        }
      } catch (e) {
        debugPrint('Error creating notification for comment: $e');
      }
    } catch (e) {
      debugPrint('Error adding comment: $e');
      rethrow;
    }
  }

  // حذف منشور
  static Future<void> deletePost(String postId) async {
    try {
      // Use RPC so a user can delete their post even if others commented on it.
      // IMPORTANT: You must create this function in Supabase:
      // `public.delete_post_cascade_rpc(post_id text) returns boolean`
      final res = await _supabase.rpc(
        'delete_post_cascade_rpc',
        params: {'post_id': postId},
      );

      if (res != true) {
        throw Exception('delete_post_cascade_rpc failed');
      }
    } catch (e) {
      debugPrint('Error deleting post: $e');
      rethrow;
    }
  }

  // تعديل منشور (محتوى فقط)
  static Future<void> updatePost({
    required String postId,
    required String content,
  }) async {
    try {
      final trimmed = content.trim();
      if (trimmed.isEmpty) {
        throw Exception('Post content is empty');
      }

      await _supabase
          .from('posts')
          .update({'content': trimmed}).eq('id', postId);
    } catch (e) {
      debugPrint('Error updating post: $e');
      rethrow;
    }
  }

  // إضافة/إزالة لايك للمنشور
  static Future<void> togglePostLike({
    required String postId,
    required String username,
    bool? wasLikedBefore,
    bool? wasDislikedBefore,
  }) async {
    try {
      // Use RPC to bypass restrictive RLS and update atomically.
      final res = await _supabase.rpc(
        'toggle_post_like_rpc',
        params: {
          'post_id': postId,
          'username': username,
        },
      );
      final wasLiked = res is Map && res['liked'] == true;

      // Popularity delta (accurate when caller provides previous state).
      int delta = 0;
      if (wasLikedBefore != null && wasDislikedBefore != null) {
        if (wasLikedBefore) {
          delta -= 3; // removed like
        } else {
          delta += 3; // added like
          if (wasDislikedBefore) {
            delta += 3; // dislike removed
          }
        }
      } else {
        delta += wasLiked ? 3 : -3;
      }
      // Popularity never decreases
      if (delta < 0) delta = 0;

      // Fetch post author once (for popularity + notification).
      try {
        final post = await _supabase
            .from('posts')
            .select('author_username')
            .eq('id', postId)
            .single();

        final postAuthorUsername = post['author_username'];
        if (postAuthorUsername != null && postAuthorUsername != username) {
          // Popularity update
          if (delta != 0) {
            UserService.adjustPopularityForUsername(
              targetUsername: postAuthorUsername.toString(),
              delta: delta,
            );
          }

          // Notification only when adding like
          if (wasLiked) {
            final postAuthor = await _supabase
                .from('users')
                .select('id')
                .eq('username', postAuthorUsername)
                .maybeSingle();

            if (postAuthor != null) {
              await NotificationService.createNotification(
                userId: postAuthor['id'],
                type: 'post_like',
                postId: postId,
                authorUsername: username,
                authorType: null,
              );
            }
          }
        }
      } catch (e) {
        debugPrint('Error handling post-like side effects: $e');
      }

      debugPrint(
          '✅ Post like toggled successfully for post $postId by $username');
      debugPrint('   RPC result: $res');
    } catch (e) {
      debugPrint('❌ Error toggling post like: $e');
      rethrow; // إعادة رمي الخطأ حتى يعرف المستخدم أن العملية فشلت
    }
  }

  // إضافة/إزالة ديسلايك للمنشور
  static Future<void> togglePostDislike({
    required String postId,
    required String username,
    bool? wasLikedBefore,
    bool? wasDislikedBefore,
  }) async {
    try {
      // Use RPC to bypass restrictive RLS and update atomically.
      final res = await _supabase.rpc(
        'toggle_post_dislike_rpc',
        params: {
          'post_id': postId,
          'username': username,
        },
      );
      final wasDisliked = res is Map && res['disliked'] == true;

      int delta = 0;
      if (wasLikedBefore != null && wasDislikedBefore != null) {
        if (wasDislikedBefore) {
          delta += 3; // removed dislike
        } else {
          delta -= 3; // added dislike
          if (wasLikedBefore) {
            delta -= 3; // like removed
          }
        }
      } else {
        delta += wasDisliked ? -3 : 3;
      }
      // Popularity never decreases
      if (delta < 0) delta = 0;

      // Fetch post author once (for popularity + notification).
      try {
        final post = await _supabase
            .from('posts')
            .select('author_username')
            .eq('id', postId)
            .single();

        final postAuthorUsername = post['author_username'];
        if (postAuthorUsername != null && postAuthorUsername != username) {
          if (delta != 0) {
            UserService.adjustPopularityForUsername(
              targetUsername: postAuthorUsername.toString(),
              delta: delta,
            );
          }

          // Notification only when adding dislike
          if (wasDisliked) {
            final postAuthor = await _supabase
                .from('users')
                .select('id')
                .eq('username', postAuthorUsername)
                .maybeSingle();

            if (postAuthor != null) {
              await NotificationService.createNotification(
                userId: postAuthor['id'],
                type: 'post_dislike',
                postId: postId,
                authorUsername: username,
                authorType: null,
              );
            }
          }
        }
      } catch (e) {
        debugPrint('Error handling post-dislike side effects: $e');
      }

      debugPrint(
          '✅ Post dislike toggled successfully for post $postId by $username');
      debugPrint('   RPC result: $res');
    } catch (e) {
      debugPrint('❌ Error toggling post dislike: $e');
      rethrow; // إعادة رمي الخطأ حتى يعرف المستخدم أن العملية فشلت
    }
  }

  // إضافة/إزالة لايك للتعليق
  static Future<void> toggleCommentLike({
    required String postId,
    required String commentId,
    required String username,
    bool? wasLikedBefore,
    bool? wasDislikedBefore,
  }) async {
    try {
      // Use RPC to bypass restrictive RLS and update atomically.
      final res = await _supabase.rpc(
        'toggle_comment_like_rpc',
        params: {
          'comment_id': commentId,
          'username': username,
        },
      );
      final wasLiked = res is Map && res['liked'] == true;

      int delta = 0;
      if (wasLikedBefore != null && wasDislikedBefore != null) {
        if (wasLikedBefore) {
          delta -= 1; // removed like
        } else {
          delta += 1; // added like
          if (wasDislikedBefore) {
            delta += 1; // dislike removed
          }
        }
      } else {
        delta += wasLiked ? 1 : -1;
      }
      // Popularity never decreases
      if (delta < 0) delta = 0;

      try {
        final commentData = await _supabase
            .from('post_comments')
            .select('author_username')
            .eq('id', commentId)
            .single();

        final commentAuthorUsername = commentData['author_username'];
        if (commentAuthorUsername != null &&
            commentAuthorUsername != username) {
          if (delta != 0) {
            UserService.adjustPopularityForUsername(
              targetUsername: commentAuthorUsername.toString(),
              delta: delta,
            );
          }

          // Notification only when adding like
          if (wasLiked) {
            final commentAuthor = await _supabase
                .from('users')
                .select('id')
                .eq('username', commentAuthorUsername)
                .maybeSingle();

            if (commentAuthor != null) {
              await NotificationService.createNotification(
                userId: commentAuthor['id'],
                type: 'comment_like',
                postId: postId,
                commentId: commentId,
                authorUsername: username,
                authorType: null,
              );
            }
          }
        }
      } catch (e) {
        debugPrint('Error handling comment-like side effects: $e');
      }

      debugPrint(
          '✅ Comment like toggled successfully for comment $commentId by $username');
      debugPrint('   RPC result: $res');
    } catch (e) {
      debugPrint('❌ Error toggling comment like: $e');
      rethrow; // إعادة رمي الخطأ حتى يعرف المستخدم أن العملية فشلت
    }
  }

  // إضافة/إزالة ديسلايك للتعليق
  static Future<void> toggleCommentDislike({
    required String postId,
    required String commentId,
    required String username,
    bool? wasLikedBefore,
    bool? wasDislikedBefore,
  }) async {
    try {
      // Use RPC to bypass restrictive RLS and update atomically.
      final res = await _supabase.rpc(
        'toggle_comment_dislike_rpc',
        params: {
          'comment_id': commentId,
          'username': username,
        },
      );
      final wasDisliked = res is Map && res['disliked'] == true;

      int delta = 0;
      if (wasLikedBefore != null && wasDislikedBefore != null) {
        if (wasDislikedBefore) {
          delta += 1; // removed dislike
        } else {
          delta -= 1; // added dislike
          if (wasLikedBefore) {
            delta -= 1; // like removed
          }
        }
      } else {
        delta += wasDisliked ? -1 : 1;
      }
      // Popularity never decreases
      if (delta < 0) delta = 0;

      try {
        final commentData = await _supabase
            .from('post_comments')
            .select('author_username')
            .eq('id', commentId)
            .single();

        final commentAuthorUsername = commentData['author_username'];
        if (commentAuthorUsername != null &&
            commentAuthorUsername != username) {
          if (delta != 0) {
            UserService.adjustPopularityForUsername(
              targetUsername: commentAuthorUsername.toString(),
              delta: delta,
            );
          }

          // Notification only when adding dislike
          if (wasDisliked) {
            final commentAuthor = await _supabase
                .from('users')
                .select('id')
                .eq('username', commentAuthorUsername)
                .maybeSingle();

            if (commentAuthor != null) {
              await NotificationService.createNotification(
                userId: commentAuthor['id'],
                type: 'comment_dislike',
                postId: postId,
                commentId: commentId,
                authorUsername: username,
                authorType: null,
              );
            }
          }
        }
      } catch (e) {
        debugPrint('Error handling comment-dislike side effects: $e');
      }

      debugPrint(
          '✅ Comment dislike toggled successfully for comment $commentId by $username');
      debugPrint('   RPC result: $res');
    } catch (e) {
      debugPrint('❌ Error toggling comment dislike: $e');
      rethrow; // إعادة رمي الخطأ حتى يعرف المستخدم أن العملية فشلت
    }
  }

  // تعديل تعليق (محتوى فقط)
  static Future<void> updateComment({
    required String commentId,
    required String content,
  }) async {
    try {
      final trimmed = content.trim();
      if (trimmed.isEmpty) {
        throw Exception('Comment content is empty');
      }

      final res = await _supabase.rpc(
        'update_comment_rpc',
        params: {
          'comment_id': commentId,
          'new_content': trimmed,
        },
      );

      if (res != true) {
        throw Exception('update_comment_rpc failed');
      }
    } catch (e) {
      debugPrint('Error updating comment: $e');
      rethrow;
    }
  }

  // حذف تعليق (مع الردود)
  static Future<void> deleteComment(String commentId) async {
    try {
      String? postId;
      String? commentAuthor;
      String? postAuthor;

      try {
        final c = await _supabase
            .from('post_comments')
            .select('post_id,author_username')
            .eq('id', commentId)
            .maybeSingle();
        if (c != null) {
          postId = c['post_id']?.toString();
          commentAuthor = c['author_username']?.toString();
        }
        final pid = postId;
        if (pid != null && pid.trim().isNotEmpty) {
          final p = await _supabase
              .from('posts')
              .select('author_username')
              .eq('id', pid)
              .maybeSingle();
          postAuthor = p?['author_username']?.toString();
        }
      } catch (_) {
        // Ignore prefetch issues; we can still delete.
      }

      final res = await _supabase.rpc(
        'delete_comment_cascade_rpc',
        params: {'comment_id': commentId},
      );

      if (res != true) {
        throw Exception('delete_comment_cascade_rpc failed');
      }

      // Popularity: reverse comment effect (-5) only if this deletion makes the
      // commenter have zero comments left on that post.
      final pid = postId;
      final ca = commentAuthor;
      final pa = postAuthor;
      if (pid != null &&
          pid.trim().isNotEmpty &&
          ca != null &&
          ca.trim().isNotEmpty &&
          pa != null &&
          pa.trim().isNotEmpty &&
          pa != ca) {
        try {
          final remaining = await _supabase
              .from('post_comments')
              .select('id')
              .eq('post_id', pid)
              .eq('author_username', ca)
              .limit(1);
          final hasAnyLeft = (remaining as List).isNotEmpty;
          if (!hasAnyLeft) {
            UserService.adjustPopularityForUsername(
              targetUsername: pa,
              delta: -5,
            );
          }
        } catch (_) {
          // ignore
        }
      }
    } catch (e) {
      debugPrint('Error deleting comment: $e');
      rethrow;
    }
  }
}
