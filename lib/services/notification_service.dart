import 'dart:math';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/notification_model.dart';
import '../config/supabase_config.dart';

class NotificationService {
  static final SupabaseClient _supabase = SupabaseConfig.client;

  // إنشاء تنبيه جديد
  static Future<void> createNotification({
    required String userId,
    required String type,
    String? postId,
    String? commentId,
    String? authorUsername,
    String? authorType,
    String? content,
  }) async {
    try {
      // تجنب إرسال تنبيه لنفس المستخدم
      final currentAuthUser = _supabase.auth.currentUser;
      if (currentAuthUser != null && currentAuthUser.id == userId) {
        return; // لا ترسل تنبيه لنفسك
      }

      // Prefer RPC if available (avoids RLS issues when notifying other users).
      // You should create this function in Supabase:
      // `public.create_notification_rpc(target_user_id uuid, type text, post_id text, comment_id text, author_username text, author_type text, content text) returns boolean`
      try {
        final res = await _supabase.rpc(
          'create_notification_rpc',
          params: {
            'target_user_id': userId,
            'type': type,
            'post_id': postId,
            'comment_id': commentId,
            'author_username': authorUsername,
            'author_type': authorType,
            'content': content,
          },
        );
        if (res == true) {
          debugPrint('✅ Notification created via RPC: $type for user $userId');
          return;
        }
      } catch (e) {
        // RPC not found or failed → fallback to direct insert.
        debugPrint('ℹ️ Notification RPC not used: $e');
      }

      // Fallback id: add randomness to avoid duplicates in the same millisecond.
      final notificationId =
          '${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(1 << 32)}';

      await _supabase.from('notifications').insert({
        'id': notificationId,
        'user_id': userId,
        'type': type,
        'post_id': postId,
        'comment_id': commentId,
        'author_username': authorUsername,
        'author_type': authorType,
        'content': content,
        'created_at': DateTime.now().toIso8601String(),
        'is_read': false,
      });

      debugPrint('✅ Notification created: $type for user $userId');
    } catch (e) {
      debugPrint('❌ Error creating notification: $e');
    }
  }

  // الحصول على جميع التنبيهات لمستخدم معين
  static Future<List<NotificationModel>> getNotifications(String userId) async {
    try {
      final response = await _supabase
          .from('notifications')
          .select('*')
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return (response as List)
          .map((json) => NotificationModel.fromJson(json))
          .toList();
    } catch (e) {
      debugPrint('Error getting notifications: $e');
      return [];
    }
  }

  // الحصول على عدد التنبيهات غير المقروءة
  static Future<int> getUnreadCount(String userId) async {
    try {
      final response = await _supabase
          .from('notifications')
          .select('id')
          .eq('user_id', userId)
          .eq('is_read', false);

      return (response as List).length;
    } catch (e) {
      debugPrint('Error getting unread count: $e');
      return 0;
    }
  }

  // تحديد التنبيه كمقروء
  static Future<void> markAsRead(String notificationId) async {
    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notificationId);
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
    }
  }

  // تحديد جميع التنبيهات كمقروءة
  static Future<void> markAllAsRead(String userId) async {
    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', userId)
          .eq('is_read', false);
    } catch (e) {
      debugPrint('Error marking all notifications as read: $e');
    }
  }

  // حذف تنبيه
  static Future<void> deleteNotification(String notificationId) async {
    try {
      await _supabase
          .from('notifications')
          .delete()
          .eq('id', notificationId);
    } catch (e) {
      debugPrint('Error deleting notification: $e');
    }
  }

  // حذف جميع التنبيهات
  static Future<void> deleteAllNotifications(String userId) async {
    try {
      await _supabase
          .from('notifications')
          .delete()
          .eq('user_id', userId);
    } catch (e) {
      debugPrint('Error deleting all notifications: $e');
    }
  }
}
