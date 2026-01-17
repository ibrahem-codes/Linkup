import 'package:flutter/foundation.dart' show debugPrint;
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/supabase_config.dart';

/// AI Service using OpenAI via your own server (recommended).
///
/// Setup:
/// - Start the Node server in `/server` folder (see server/README.md)
/// - Update [chatServerBaseUrl] to point to your server:
///   - Android emulator: http://10.0.2.2:3000
///   - Physical phone:  http://<YOUR_PC_LAN_IP>:3000
class AIService {
  static final List<Map<String, String>> _conversationHistory = [];
  static String? _loadedForUserId;

  static String _prefsKeyForUser(String userId) => 'ai_history_$userId';

  static Future<void> _ensureHistoryLoaded() async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;

    // Not logged in → keep no history.
    if (userId == null) {
      _conversationHistory.clear();
      _loadedForUserId = null;
      return;
    }

    // Already loaded for this user.
    if (_loadedForUserId == userId) return;

    _conversationHistory.clear();
    _loadedForUserId = userId;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKeyForUser(userId));
      if (raw == null || raw.trim().isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! List) return;

      for (final item in decoded) {
        if (item is Map) {
          final role = item['role']?.toString();
          final content = item['content']?.toString();
          if ((role == 'user' || role == 'assistant') &&
              content != null &&
              content.isNotEmpty) {
            _conversationHistory.add({'role': role!, 'content': content});
          }
        }
      }

      // Keep only last 10 messages (5 user + 5 assistant)
      while (_conversationHistory.length > 10) {
        _conversationHistory.removeAt(0);
      }
    } catch (e) {
      debugPrint('Failed to load chat history: $e');
    }
  }

  static Future<void> _saveHistory() async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKeyForUser(userId),
        jsonEncode(_conversationHistory),
      );
    } catch (e) {
      debugPrint('Failed to save chat history: $e');
    }
  }

  /// Returns the stored conversation history for the current user.
  /// Useful to restore UI after app restart (cleared on logout).
  static Future<List<Map<String, String>>> getConversationHistory() async {
    await _ensureHistoryLoaded();
    return List<Map<String, String>>.from(_conversationHistory);
  }

  /// Change this to your server address.
  static const String chatServerBaseUrl = 'http://10.0.2.2:3000';

  /// Call OpenAI via the Node server `/chat`
  static Future<String> generateResponse(
    String userMessage,
    String language,
    {String? contextPostId}
  ) async {
    try {
      await _ensureHistoryLoaded();
      final uri = Uri.parse('$chatServerBaseUrl/chat');
      final accessToken =
          SupabaseConfig.client.auth.currentSession?.accessToken;
      final r = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (accessToken != null && accessToken.isNotEmpty)
            'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({
          'message': userMessage,
          'language': language,
          'history': _conversationHistory,
          if (contextPostId != null && contextPostId.trim().isNotEmpty)
            'context_post_id': contextPostId.trim(),
        }),
      );

      if (r.statusCode == 200) {
        final data = jsonDecode(r.body);
        final responseText = data is Map ? (data['response']?.toString() ?? '') : r.body;

        // Update conversation history only if we got a valid response
        if (responseText.isNotEmpty &&
            !responseText.startsWith('خطأ') &&
            !responseText.startsWith('Error')) {
          _conversationHistory.add({'role': 'user', 'content': userMessage});
          _conversationHistory
              .add({'role': 'assistant', 'content': responseText});

          // Keep only last 10 messages (5 user + 5 assistant)
          while (_conversationHistory.length > 10) {
            _conversationHistory.removeAt(0);
          }

          // Persist history for current user while logged in
          await _saveHistory();
        }

        return responseText;
      } else {
        final errorMsg = 'API returned status ${r.statusCode}: ${r.body}';
        debugPrint('Chat server error: $errorMsg');
        throw Exception(errorMsg);
      }
    } catch (e) {
      debugPrint('OpenAI API Error: $e');
      // Remove last user message from history if error occurred
      if (_conversationHistory.isNotEmpty &&
          _conversationHistory.last['role'] == 'user' &&
          _conversationHistory.last['content'] == userMessage) {
        _conversationHistory.removeLast();
      }
      return _getErrorResponse(e.toString(), language);
    }
  }

  /// Same as [generateResponse] but returns the whole JSON response.
  /// Useful to react immediately to server-side actions (e.g. update_bio).
  static Future<Map<String, dynamic>> generateResponseDetailed(
    String userMessage,
    String language, {
    String? contextPostId,
  }) async {
    await _ensureHistoryLoaded();
    final uri = Uri.parse('$chatServerBaseUrl/chat');
    final accessToken = SupabaseConfig.client.auth.currentSession?.accessToken;

    final r = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        if (accessToken != null && accessToken.isNotEmpty)
          'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'message': userMessage,
        'language': language,
        'history': _conversationHistory,
        if (contextPostId != null && contextPostId.trim().isNotEmpty)
          'context_post_id': contextPostId.trim(),
      }),
    );

    if (r.statusCode != 200) {
      final errorMsg = 'API returned status ${r.statusCode}: ${r.body}';
      debugPrint('Chat server error: $errorMsg');
      throw Exception(errorMsg);
    }

    final decoded = jsonDecode(r.body);
    final data = decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
    final responseText = data['response']?.toString() ?? '';

    // Update conversation history only if we got a valid response
    if (responseText.isNotEmpty &&
        !responseText.startsWith('خطأ') &&
        !responseText.startsWith('Error')) {
      _conversationHistory.add({'role': 'user', 'content': userMessage});
      _conversationHistory.add({'role': 'assistant', 'content': responseText});

      while (_conversationHistory.length > 10) {
        _conversationHistory.removeAt(0);
      }

      await _saveHistory();
    }

    return data;
  }

  static Future<String> generateResponseWithHistory(
    String userMessage,
    String language,
    {String? contextPostId}
  ) async {
    // Use the same method as generateResponse
    return generateResponse(
      userMessage,
      language,
      contextPostId: contextPostId,
    );
  }

  static Future<Map<String, dynamic>> generateResponseWithHistoryDetailed(
    String userMessage,
    String language, {
    String? contextPostId,
  }) async {
    return generateResponseDetailed(
      userMessage,
      language,
      contextPostId: contextPostId,
    );
  }

  static String _getErrorResponse(String errorMsg, String language) {
    // Normalize for easier matching
    final msg = errorMsg.toLowerCase();
    if (language == 'ar') {
      if (msg.contains('402') || msg.contains('payment_required')) {
        return 'هذه الميزة مدفوعة. يرجى إتمام الدفع لاستخدام البوت.';
      }
      if (msg.contains('socketexception') ||
          msg.contains('network') ||
          msg.contains('timeout') ||
          msg.contains('failed host lookup') ||
          msg.contains('connection refused')) {
        return 'مشكلة في الاتصال بالإنترنت. يرجى التحقق من الاتصال والمحاولة مرة أخرى.';
      } else if (msg.contains('401') || msg.contains('unauthorized')) {
        return 'غير مصرح (401). تأكد أن سيرفر البوت شغال وأنه يستقبل الطلبات بدون حماية إضافية، وتأكد من إعدادات السيرفر.';
      } else if (msg.contains('500') && msg.contains('openai_api_key')) {
        return 'مفتاح OpenAI غير مضبوط على السيرفر. افتح `server/.env` وضع OPENAI_API_KEY ثم أعد تشغيل السيرفر.';
      } else if (errorMsg.contains('quota') ||
          errorMsg.contains('limit') ||
          errorMsg.contains('429')) {
        return 'تم تجاوز الحد المسموح. يرجى المحاولة لاحقاً.';
      } else if (errorMsg.contains('400') || errorMsg.contains('Bad Request')) {
        return 'طلب غير صحيح. يرجى المحاولة مرة أخرى.';
      }
      return 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.\n\n${errorMsg.length > 150 ? "${errorMsg.substring(0, 150)}..." : errorMsg}';
    } else {
      if (msg.contains('402') || msg.contains('payment_required')) {
        return 'This feature is paid. Please complete payment to use the bot.';
      }
      if (msg.contains('socketexception') ||
          msg.contains('network') ||
          msg.contains('timeout') ||
          msg.contains('failed host lookup') ||
          msg.contains('connection refused')) {
        return 'Network connection issue. Please check your connection and try again.';
      } else if (msg.contains('401') || msg.contains('unauthorized')) {
        return 'Unauthorized (401). Make sure your chat server is running and reachable.';
      } else if (msg.contains('500') && msg.contains('openai_api_key')) {
        return 'OpenAI key is missing on the chat server. Set OPENAI_API_KEY in server/.env and restart the server.';
      } else if (errorMsg.contains('quota') ||
          errorMsg.contains('limit') ||
          errorMsg.contains('429')) {
        return 'Rate limit exceeded. Please try again later.';
      } else if (errorMsg.contains('400') || errorMsg.contains('Bad Request')) {
        return 'Invalid request. Please try again.';
      }
      return 'An unexpected error occurred. Please try again.\n\n${errorMsg.length > 150 ? "${errorMsg.substring(0, 150)}..." : errorMsg}';
    }
  }

  static void clearHistory() {
    _conversationHistory.clear();
  }

  /// Clears chat history for the currently logged-in user (and storage).
  /// Use this on logout.
  static Future<void> clearHistoryForUser(String? userId) async {
    _conversationHistory.clear();
    _loadedForUserId = null;

    if (userId == null || userId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKeyForUser(userId));
    } catch (e) {
      debugPrint('Failed to clear chat history: $e');
    }
  }
}
