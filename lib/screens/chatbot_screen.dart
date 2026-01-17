import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/settings_service.dart';
import '../services/ai_service.dart';
import '../services/user_service.dart';
import '../screens/payment_screen.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../widgets/bot_icon.dart';

class ChatBotScreen extends StatefulWidget {
  final String? contextPostId;
  final String? contextPostAuthorUsername;
  final String? contextPostSnippet;

  const ChatBotScreen({
    super.key,
    this.contextPostId,
    this.contextPostAuthorUsername,
    this.contextPostSnippet,
  });

  @override
  State<ChatBotScreen> createState() => _ChatBotScreenState();
}

class _ChatBotScreenState extends State<ChatBotScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  String _language = 'ar';
  bool _isSending = false;
  bool _didInjectContextHint = false;
  bool _canUseBot = false;
  bool _isCheckingAccess = true;
  UserModel? _currentUser;
  bool _didShowLockedMessage = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _loadLanguage();
    await _ensurePaidAccess();
    await _restoreHistoryOrWelcome();
    _injectContextHintIfNeeded();
    _scrollToBottom();
  }

  Future<void> _ensurePaidAccess() async {
    try {
      final u = await UserService.getCurrentUser();
      if (!mounted) return;
      setState(() {
        _currentUser = u;
        _canUseBot = (u != null && u.hasPaid == true);
        _isCheckingAccess = false;
      });
      _maybeShowLockedMessage();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _currentUser = null;
        _canUseBot = false;
        _isCheckingAccess = false;
      });
      _maybeShowLockedMessage();
    }
  }

  void _maybeShowLockedMessage() {
    if (_isCheckingAccess) return;
    if (_canUseBot) return;
    if (_didShowLockedMessage) return;
    _messages.add(ChatMessage(
      text: _language == 'ar'
          ? 'البوت غير متوفر حالياً، يرجى الدفع قبل الاستخدام.'
          : 'The bot is currently unavailable. Please pay before using it.',
      isBot: true,
      timestamp: DateTime.now(),
    ));
    _didShowLockedMessage = true;
  }

  Future<void> _goToPayment() async {
    final u = _currentUser ?? await UserService.getCurrentUser();
    if (!mounted) return;
    if (u == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_language == 'ar'
              ? 'يرجى تسجيل الدخول أولاً.'
              : 'Please login first.'),
        ),
      );
      return;
    }

    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => PaymentScreen(company: u)),
    );

    // Refresh user and unlock if payment succeeded.
    await UserService.refreshCurrentUser();
    final refreshed = await UserService.getCurrentUser();
    if (!mounted) return;
    setState(() {
      _currentUser = refreshed;
      _canUseBot = (refreshed != null && refreshed.hasPaid == true);
    });
    if (!_canUseBot) {
      _maybeShowLockedMessage();
    }

    if (ok == true && _canUseBot) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(AppLocalizations.translate('payment_success', _language)),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _injectContextHintIfNeeded() {
    if (_didInjectContextHint) return;
    if (widget.contextPostId == null || widget.contextPostId!.trim().isEmpty) {
      return;
    }

    final snippet = (widget.contextPostSnippet ?? '').trim();
    final author = (widget.contextPostAuthorUsername ?? '').trim();

    final contextText = _language == 'ar'
        ? [
            'سياق: المستخدم فتح البوت من بوست محدد.',
            if (author.isNotEmpty) 'صاحب البوست: $author',
            if (snippet.isNotEmpty) 'محتوى البوست: $snippet',
            'إذا طلب المستخدم إضافة تعليق، اعتبر التعليق على هذا البوست.',
          ].join('\n')
        : [
            'Context: the user opened the bot from a specific post.',
            if (author.isNotEmpty) 'Post author: $author',
            if (snippet.isNotEmpty) 'Post content: $snippet',
            'If the user requests a comment, assume it is for this post.',
          ].join('\n');

    // Put as a system-like assistant message (visible) to guide the user.
    _messages.add(ChatMessage(
      text: contextText,
      isBot: true,
      timestamp: DateTime.now(),
    ));
    _didInjectContextHint = true;
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() => _language = language);
    }
  }

  Future<void> _restoreHistoryOrWelcome() async {
    try {
      final history = await AIService.getConversationHistory();
      if (!mounted) return;

      _messages.clear();
      for (final item in history) {
        final role = item['role'];
        final content = item['content'];
        if (content == null || content.trim().isEmpty) continue;
        if (role == 'user') {
          _messages.add(ChatMessage(
            text: content,
            isBot: false,
            timestamp: DateTime.now(),
          ));
        } else if (role == 'assistant') {
          _messages.add(ChatMessage(
            text: content,
            isBot: true,
            timestamp: DateTime.now(),
          ));
        }
      }

      if (_messages.isEmpty) {
        _messages.add(ChatMessage(
          text: AppLocalizations.translate('chatbot_welcome', _language),
          isBot: true,
          timestamp: DateTime.now(),
        ));
      }

      setState(() {});
    } catch (_) {
      if (!mounted) return;
      _messages.clear();
      _messages.add(ChatMessage(
        text: AppLocalizations.translate('chatbot_welcome', _language),
        isBot: true,
        timestamp: DateTime.now(),
      ));
      setState(() {});
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _sendMessage() async {
    if (_isCheckingAccess) return;
    if (!_canUseBot) {
      await _goToPayment();
      return;
    }
    final content = _messageController.text.trim();
    if (content.isEmpty) return;

    setState(() {
      _isSending = true;
      _messages.add(ChatMessage(
        text: content,
        isBot: false,
        timestamp: DateTime.now(),
      ));
      _messageController.clear();
    });

    _scrollToBottom();

    try {
      // استخدام OpenAI عبر Supabase Edge Function
      final data = await AIService.generateResponseWithHistoryDetailed(
        content,
        _language,
        contextPostId: widget.contextPostId,
      );
      final response = data['response']?.toString() ?? '';
      final action = data['action']?.toString();
      final updatedBio = data['bio']?.toString();

      if (mounted) {
        setState(() {
          _messages.add(ChatMessage(
            text: response,
            isBot: true,
            timestamp: DateTime.now(),
          ));
          _isSending = false;
        });
      }

      // If the bot updated the bio, refresh current user and notify listeners.
      if (action == 'update_bio' &&
          updatedBio != null &&
          updatedBio.trim().isNotEmpty) {
        await UserService.refreshCurrentUser();
      }
    } catch (e) {
      final s = e.toString().toLowerCase();
      if (s.contains('402') || s.contains('payment_required')) {
        if (mounted) {
          setState(() => _isSending = false);
        }
        await _goToPayment();
        return;
      }
      if (mounted) {
        setState(() {
          _messages.add(ChatMessage(
            text: AppLocalizations.translate('chatbot_error', _language),
            isBot: true,
            timestamp: DateTime.now(),
          ));
          _isSending = false;
        });
      }
    }

    _scrollToBottom();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Row(
            children: [
              BotIcon(size: 24),
              SizedBox(width: 12),
              Text(
                'LinkUp ChatBot',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_isCheckingAccess)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _language == 'ar'
                              ? 'جاري التحقق من الاشتراك...'
                              : 'Checking subscription...',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  // Content (chat + pay box at bottom) so the tape reaches it.
                  Column(
                    children: [
                      Expanded(
                        child: ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(
                            16,
                            16,
                            16,
                            16,
                          ),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final message = _messages[index];
                            return _buildMessageBubble(message);
                          },
                        ),
                      ),
                    ],
                  ),

                  // (Removed) overlay image per request.

                  // Locked prompt (no white box) + pay icon
                  if (!_isCheckingAccess && !_canUseBot)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 12,
                      child: SafeArea(
                        top: false,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.22)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.lock, color: Colors.white),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _language == 'ar'
                                      ? 'البوت غير متوفر حالياً، يرجى الدفع قبل الاستخدام.'
                                      : 'Bot unavailable. Please pay before using it.',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: _goToPayment,
                                icon: const Icon(
                                  Icons.payment_rounded,
                                  color: Colors.orangeAccent,
                                ),
                                tooltip: _language == 'ar'
                                    ? 'ادفع الآن'
                                    : 'Pay now',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_isSending)
              Container(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white.withValues(alpha: 0.1),
              child: SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        enabled:
                            !_isSending && !_isCheckingAccess && _canUseBot,
                        textDirection: _language == 'ar'
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        textAlign: _language == 'ar'
                            ? TextAlign.right
                            : TextAlign.left,
                        keyboardType: TextInputType.multiline,
                        maxLines: null,
                        enableSuggestions: true,
                        autocorrect: true,
                        decoration: InputDecoration(
                          hintText: AppLocalizations.translate(
                              'type_message', _language),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(25),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                        ),
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      backgroundColor:
                          (!_isSending && !_isCheckingAccess && _canUseBot)
                              ? Colors.white
                              : Colors.grey,
                      child: IconButton(
                        icon: _isSending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.primaryPurple,
                                ),
                              )
                            : const Icon(
                                Icons.send,
                                color: AppTheme.primaryColor,
                              ),
                        onPressed:
                            (!_isSending && !_isCheckingAccess && _canUseBot)
                                ? _sendMessage
                                : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment:
            message.isBot ? MainAxisAlignment.start : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.isBot) ...[
            const BotIcon(size: 20, showTapeWhenLocked: false),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: message.isBot
                    ? AppTheme.primaryLight.withValues(alpha: 0.9)
                    : AppTheme.primaryColor,
                borderRadius: BorderRadius.circular(20).copyWith(
                  bottomRight:
                      message.isBot ? const Radius.circular(20) : Radius.zero,
                  bottomLeft:
                      message.isBot ? Radius.zero : const Radius.circular(20),
                ),
              ),
              child: Text(
                message.text,
                style: TextStyle(
                  color: message.isBot ? Colors.white : Colors.white,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          if (!message.isBot) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.person,
                color: Colors.white,
                size: 20,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ChatMessage {
  final String text;
  final bool isBot;
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    required this.isBot,
    required this.timestamp,
  });
}
