import 'package:flutter/material.dart';
import '../services/settings_service.dart';
import '../services/user_service.dart';
import '../services/chat_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../models/user_model.dart';
import '../models/chat_message_model.dart';
import 'chat_screen.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  String _language = 'ar';
  List<Conversation> _conversations = [];
  bool _isLoading = true;
  UserModel? _currentUser;

  String _fallbackUserLabel() => _language == 'ar' ? 'مستخدم' : 'User';

  String _safeInitial(String name) {
    final t = name.trim();
    if (t.isEmpty) return _language == 'ar' ? '؟' : '?';
    return t.substring(0, 1).toUpperCase();
  }

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _loadConversations();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
    setState(() => _language = language);
    }
  }

  Future<void> _loadConversations() async {
    if (mounted) {
    setState(() => _isLoading = true);
    }
    
    try {
      final currentUser = await UserService.getCurrentUser();
      if (!mounted) return;
      
      if (currentUser == null) {
        if (mounted) {
        setState(() {
          _isLoading = false;
          _currentUser = null;
        });
        }
        return;
      }

      if (mounted) {
      setState(() => _currentUser = currentUser);
      }
      
      if (currentUser.username == null) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
        return;
      }
      
      final conversations = await ChatService.getConversations(currentUser.username!);
      
      if (mounted) {
      setState(() {
        _conversations = conversations;
        _isLoading = false;
      });
      }
    } catch (e) {
      debugPrint('Error loading conversations: $e');
      if (mounted) {
      setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openChat(Conversation conversation) async {
    if (_currentUser == null || _currentUser!.username == null) return;

    final otherUsername = ChatService.getOtherParticipant(conversation, _currentUser!.username!);
    final otherUser = await UserService.getUserByUsername(otherUsername);
    
    if (!mounted || otherUser == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          currentUser: _currentUser!,
          otherUser: otherUser,
        ),
      ),
    );
    
    // إعادة تحميل المحادثات بعد العودة
    await _loadConversations();
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays == 0) {
      if (difference.inHours == 0) {
        if (difference.inMinutes == 0) {
          return AppLocalizations.translate('just_now', _language);
        }
        return '${difference.inMinutes} ${AppLocalizations.translate('minutes', _language)}';
      }
      return '${difference.inHours} ${AppLocalizations.translate('hours', _language)}';
    } else if (difference.inDays == 1) {
      return '${difference.inDays} ${AppLocalizations.translate('day', _language)}';
    } else {
      return '${difference.inDays} ${AppLocalizations.translate('days', _language)}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: Column(
        children: [
        // العنوان
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              const Icon(Icons.chat, color: AppTheme.primaryLight, size: 24),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.translate('chat', _language),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _conversations.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 80,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 20),
                          Text(
                            AppLocalizations.translate('no_chat', _language),
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadConversations,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: _conversations.length,
                        itemBuilder: (context, index) {
                          final conversation = _conversations[index];
                          return FutureBuilder<UserModel?>(
                            future: _getOtherUser(conversation),
                            builder: (context, snapshot) {
                              if (!snapshot.hasData) {
                                return const SizedBox.shrink();
                              }
                              final otherUser = snapshot.data!;
                              return _buildConversationItem(conversation, otherUser);
                            },
                          );
                        },
                      ),
                    ),
        ),
        ],
      ),
    );
  }

  Future<UserModel?> _getOtherUser(Conversation conversation) async {
    if (_currentUser == null || _currentUser!.username == null) return null;
    final otherUsername = ChatService.getOtherParticipant(conversation, _currentUser!.username!);
    return await UserService.getUserByUsername(otherUsername);
  }

  Widget _buildConversationItem(Conversation conversation, UserModel otherUser) {
    final rawName = otherUser.userType == 'company'
        ? (otherUser.cvData?['companyName']?.toString() ?? '')
        : (otherUser.cvData?['fullName']?.toString() ?? '');
    final otherUserName =
        rawName.trim().isNotEmpty ? rawName : (otherUser.username ?? _fallbackUserLabel());

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: () => _openChat(conversation),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // الصورة الشخصية
              Stack(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.grey[300],
                    backgroundImage: (otherUser.userType == 'company'
                            ? otherUser.companyImageUrl
                            : otherUser.profileImageUrl) != null &&
                        (otherUser.userType == 'company'
                                ? otherUser.companyImageUrl!
                                : otherUser.profileImageUrl!)
                            .isNotEmpty
                        ? NetworkImage(otherUser.userType == 'company'
                            ? otherUser.companyImageUrl!
                            : otherUser.profileImageUrl!)
                        : null,
                    child: (otherUser.userType == 'company'
                            ? otherUser.companyImageUrl
                            : otherUser.profileImageUrl) == null ||
                        (otherUser.userType == 'company'
                                ? otherUser.companyImageUrl!
                                : otherUser.profileImageUrl!)
                            .isEmpty
                        ? Text(
                            _safeInitial(otherUserName),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          )
                        : null,
                  ),
                  // أيقونة التمييز (موظف/شركة)
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Icon(
                        otherUser.userType == 'company'
                            ? Icons.business
                            : Icons.person,
                        size: 10,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (conversation.unreadCount > 0)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        child: Text(
                          '${conversation.unreadCount > 9 ? '9+' : conversation.unreadCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      otherUserName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      conversation.lastMessage ?? '',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatTime(conversation.lastMessageAt),
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
