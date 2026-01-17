import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../models/chat_message_model.dart';
import '../services/chat_service.dart';
import '../services/user_service.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import 'payment_screen.dart';

class ChatScreen extends StatefulWidget {
  final UserModel currentUser;
  final UserModel otherUser;

  const ChatScreen({
    super.key,
    required this.currentUser,
    required this.otherUser,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  List<ChatMessage> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  String _language = 'ar';
  bool _hasPaid = false;
  bool _conversationExists = false;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _checkPayment();
    _loadMessages();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    setState(() => _language = language);
  }

  Future<void> _checkPayment() async {
    final currentUser = await UserService.getCurrentUser();
    if (currentUser != null && mounted) {
      setState(() {
        _hasPaid = currentUser.hasPaid;
      });
    }
  }

  Future<void> _loadMessages() async {
    setState(() => _isLoading = true);

    try {
      // التحقق من وجود username لكل من المستخدمين
      if (widget.currentUser.username == null || widget.otherUser.username == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      final conversationId = await ChatService.getOrCreateConversation(
        widget.currentUser.username!,
        widget.otherUser.username!,
      );

      final messages = await ChatService.getMessages(conversationId);

      // تحديد الرسائل كمقروءة
      await ChatService.markMessagesAsRead(
        conversationId,
        widget.currentUser.username!,
      );

      // التحقق من وجود رسائل في المحادثة (المحادثة غير فارغة)
      // إذا كانت هناك رسائل، فهذا يعني أن المحادثة موجودة مسبقاً ويمكن استخدامها
      final hasMessages = messages.isNotEmpty;

      setState(() {
        _messages = messages;
        _conversationExists = hasMessages;
        _isLoading = false;
      });

      _scrollToBottom();
    } catch (e) {
      debugPrint('Error loading messages: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _sendMessage() async {
    // السماح بالرسائل إذا كانت المحادثة موجودة مسبقاً (في قائمة المحادثات)
    // وإلا يجب التحقق من الدفع
    if (!_hasPaid && !_conversationExists) {
      _showPaymentRequiredDialog();
      return;
    }

    final content = _messageController.text.trim();
    if (content.isEmpty) return;

    setState(() => _isSending = true);
    _messageController.clear();

    try {
      // الحصول على المستخدم الحالي من قاعدة البيانات للتأكد من أحدث البيانات
      final currentUser = await UserService.getCurrentUser();
      if (currentUser == null || currentUser.username == null || widget.otherUser.username == null) {
        throw Exception('User not found or missing username');
      }

      await ChatService.sendMessage(
        senderUsername: currentUser.username!,
        receiverUsername: widget.otherUser.username!,
        content: content,
      );

      await _loadMessages();
    } catch (e) {
      debugPrint('Error sending message: $e');
      if (mounted) {
        // إعادة النص إلى الحقل في حالة الفشل
        _messageController.text = content;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${AppLocalizations.translate('error_sending_message', _language)}: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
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

  void _showPaymentRequiredDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
            AppLocalizations.translate('payment_required_chat', _language)),
        content: Text(AppLocalizations.translate('pay_to_chat', _language)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.translate('back', _language)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final currentUser = await UserService.getCurrentUser();
              if (!mounted || currentUser == null) return;
              
              if (!context.mounted) return;
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => PaymentScreen(company: currentUser),
                ),
              );
              if (result == true && mounted) {
                // إضافة تأخير بسيط للتأكد من تحديث قاعدة البيانات
                await Future.delayed(const Duration(milliseconds: 500));
                if (mounted) {
                  await _checkPayment();
                }
              }
            },
            child: Text(AppLocalizations.translate('payment', _language)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final otherUserName = widget.otherUser.userType == 'company'
        ? (widget.otherUser.cvData?['companyName'] ?? widget.otherUser.username ?? '')
        : (widget.otherUser.cvData?['fullName'] ?? widget.otherUser.username ?? '');

    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white,
                    backgroundImage: (widget.otherUser.userType == 'company'
                                    ? widget.otherUser.companyImageUrl
                                    : widget.otherUser.profileImageUrl) !=
                                null &&
                            (widget.otherUser.userType == 'company'
                                    ? widget.otherUser.companyImageUrl!
                                    : widget.otherUser.profileImageUrl!)
                                .isNotEmpty
                        ? NetworkImage(widget.otherUser.userType == 'company'
                            ? widget.otherUser.companyImageUrl!
                            : widget.otherUser.profileImageUrl!)
                        : null,
                    child: (widget.otherUser.userType == 'company'
                                    ? widget.otherUser.companyImageUrl
                                    : widget.otherUser.profileImageUrl) ==
                                null ||
                            (widget.otherUser.userType == 'company'
                                    ? widget.otherUser.companyImageUrl!
                                    : widget.otherUser.profileImageUrl!)
                                .isEmpty
                        ? Text(
                            otherUserName[0].toUpperCase(),
                            style: const TextStyle(
                              color: AppTheme.primaryPurple,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  // أيقونة التمييز (موظف/شركة)
                  Positioned(
                    bottom: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Icon(
                        widget.otherUser.userType == 'company'
                            ? Icons.business
                            : Icons.person,
                        size: 8,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  otherUserName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.white))
                  : _messages.isEmpty
                      ? Center(
                          child: Text(
                            AppLocalizations.translate('no_chat', _language),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final message = _messages[index];
                            final isMe = message.senderUsername ==
                                widget.currentUser.username;

                            return Align(
                              alignment: isMe
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isMe ? Colors.white : Colors.white70,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(context).size.width * 0.7,
                                ),
                                child: Text(
                                  message.content,
                                  style: TextStyle(
                                    color:
                                        isMe ? Colors.black87 : Colors.black87,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
            if (!_hasPaid && !_conversationExists)
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.orange.withValues(alpha: 0.9),
                child: Row(
                  children: [
                    const Icon(Icons.lock, color: Colors.white),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLocalizations.translate(
                            'payment_required_chat', _language),
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        final currentUser = await UserService.getCurrentUser();
                        if (!mounted || currentUser == null) return;
                        
                        if (!context.mounted) return;
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                PaymentScreen(company: currentUser),
                          ),
                        );
                        if (result == true && mounted) {
                          // إضافة تأخير بسيط للتأكد من تحديث قاعدة البيانات
                          await Future.delayed(
                              const Duration(milliseconds: 500));
                          if (mounted) {
                            await _checkPayment();
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppTheme.primaryPurple,
                      ),
                      child: Text(
                          AppLocalizations.translate('payment', _language)),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.all(8),
              color: Colors.white.withValues(alpha: 0.1),
              child: SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        enabled:
                            (_hasPaid || _conversationExists) && !_isSending,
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
                          (_hasPaid || _conversationExists) && !_isSending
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
                            : Icon(
                                Icons.send,
                                color: (_hasPaid || _conversationExists)
                                    ? AppTheme.primaryPurple
                                    : Colors.white,
                              ),
                        onPressed:
                            (_hasPaid || _conversationExists) && !_isSending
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
}
