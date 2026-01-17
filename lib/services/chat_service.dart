import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/chat_message_model.dart';
import '../config/supabase_config.dart';

class ChatService {
  static final SupabaseClient _supabase = SupabaseConfig.client;

  // الحصول على معرف المحادثة بين مستخدمين
  static String _getConversationId(String username1, String username2) {
    final sorted = [username1, username2]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }

  // إنشاء محادثة جديدة أو الحصول على المحادثة الموجودة
  static Future<String> getOrCreateConversation(
    String username1,
    String username2,
  ) async {
    try {
      final conversationId = _getConversationId(username1, username2);
      
      // محاولة الحصول على المحادثة الموجودة
      final existing = await _supabase
          .from('conversations')
          .select('id')
          .eq('id', conversationId)
          .maybeSingle();

      if (existing != null) {
        return conversationId;
      }

      // إنشاء محادثة جديدة
      await _supabase.from('conversations').insert({
        'id': conversationId,
        'participant1': username1,
        'participant2': username2,
        'last_message_at': DateTime.now().toIso8601String(),
      });

      return conversationId;
    } catch (e) {
      debugPrint('Error getting/creating conversation: $e');
      rethrow;
    }
  }

  // إرسال رسالة
  static Future<ChatMessage> sendMessage({
    required String senderUsername,
    required String receiverUsername,
    required String content,
  }) async {
    try {
      final conversationId = await getOrCreateConversation(
        senderUsername,
        receiverUsername,
      );

      final messageId = DateTime.now().millisecondsSinceEpoch.toString();

      final message = {
        'id': messageId,
        'conversation_id': conversationId,
        'sender_username': senderUsername,
        'receiver_username': receiverUsername,
        'content': content,
        'created_at': DateTime.now().toIso8601String(),
        'is_read': false,
      };

      await _supabase.from('messages').insert(message);

      // تحديث آخر رسالة في المحادثة
      await _supabase
          .from('conversations')
          .update({
            'last_message': content,
            'last_message_at': DateTime.now().toIso8601String(),
          })
          .eq('id', conversationId);

      return ChatMessage.fromJson(message);
    } catch (e) {
      debugPrint('Error sending message: $e');
      rethrow;
    }
  }

  // الحصول على جميع الرسائل في محادثة
  static Future<List<ChatMessage>> getMessages(String conversationId) async {
    try {
      final response = await _supabase
          .from('messages')
          .select('*')
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);

      return (response as List)
          .map((json) => ChatMessage.fromJson(json))
          .toList();
    } catch (e) {
      debugPrint('Error getting messages: $e');
      return [];
    }
  }

  // الحصول على جميع المحادثات للمستخدم
  static Future<List<Conversation>> getConversations(String username) async {
    try {
      final response = await _supabase
          .from('conversations')
          .select('*')
          .or('participant1.eq.$username,participant2.eq.$username')
          .order('last_message_at', ascending: false);

      final conversations = (response as List)
          .map((json) => Conversation.fromJson(json))
          .toList();

      // حساب عدد الرسائل غير المقروءة لكل محادثة
      final updatedConversations = <Conversation>[];
      for (var conversation in conversations) {
        final unreadResponse = await _supabase
            .from('messages')
            .select('id')
            .eq('conversation_id', conversation.id)
            .eq('receiver_username', username)
            .eq('is_read', false);

        final unreadCount = (unreadResponse as List).length;

        updatedConversations.add(Conversation(
          id: conversation.id,
          participant1: conversation.participant1,
          participant2: conversation.participant2,
          lastMessageAt: conversation.lastMessageAt,
          lastMessage: conversation.lastMessage,
          unreadCount: unreadCount,
        ));
      }
      return updatedConversations;
    } catch (e) {
      debugPrint('Error getting conversations: $e');
      return [];
    }
  }

  // تحديد الرسائل كمقروءة
  static Future<void> markMessagesAsRead(
    String conversationId,
    String currentUsername,
  ) async {
    try {
      await _supabase
          .from('messages')
          .update({'is_read': true})
          .eq('conversation_id', conversationId)
          .eq('receiver_username', currentUsername)
          .eq('is_read', false);
    } catch (e) {
      debugPrint('Error marking messages as read: $e');
    }
  }

  // الحصول على المستخدم الآخر في المحادثة
  static String getOtherParticipant(Conversation conversation, String currentUsername) {
    return conversation.participant1 == currentUsername
        ? conversation.participant2
        : conversation.participant1;
  }

  // التحقق من وجود محادثة (بدون إنشائها)
  static Future<bool> conversationExists(String username1, String username2) async {
    try {
      final conversationId = _getConversationId(username1, username2);
      final existing = await _supabase
          .from('conversations')
          .select('id')
          .eq('id', conversationId)
          .maybeSingle();
      
      return existing != null;
    } catch (e) {
      debugPrint('Error checking if conversation exists: $e');
      return false;
    }
  }

  // التحقق من وجود رسائل من مستخدم معين في محادثة
  static Future<bool> hasMessagesFrom(String conversationId, String senderUsername) async {
    try {
      final response = await _supabase
          .from('messages')
          .select('id')
          .eq('conversation_id', conversationId)
          .eq('sender_username', senderUsername)
          .limit(1);
      
      return (response as List).isNotEmpty;
    } catch (e) {
      debugPrint('Error checking messages from user: $e');
      return false;
    }
  }

  // التحقق من وجود أي رسائل في محادثة (المحادثة غير فارغة)
  static Future<bool> hasMessages(String conversationId) async {
    try {
      final response = await _supabase
          .from('messages')
          .select('id')
          .eq('conversation_id', conversationId)
          .limit(1);
      
      return (response as List).isNotEmpty;
    } catch (e) {
      debugPrint('Error checking if conversation has messages: $e');
      return false;
    }
  }
}

