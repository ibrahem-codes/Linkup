import 'package:flutter/material.dart';
import '../models/notification_model.dart';
import '../models/user_model.dart';
import '../services/notification_service.dart';
import '../services/user_service.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../widgets/app_header.dart';
import '../config/supabase_config.dart';

class NotificationsScreen extends StatefulWidget {
  final UserModel user;

  const NotificationsScreen({
    super.key,
    required this.user,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<NotificationModel> _notifications = [];
  bool _isLoading = true;
  String _language = 'ar';
  final Map<String, Future<UserModel?>> _authorFutureCache = {};

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _loadNotifications();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() => _language = language);
    }
  }

  Future<void> _loadNotifications() async {
    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final currentUser = SupabaseConfig.client.auth.currentUser;
      if (currentUser == null) {
        if (mounted) {
          setState(() => _isLoading = false);
        }
        return;
      }

      final userId = currentUser.id;
      final notifications = await NotificationService.getNotifications(userId);
      
      if (mounted) {
        setState(() {
          _notifications = notifications;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading notifications: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<UserModel?> _getAuthorUser(NotificationModel notification) {
    final username = notification.authorUsername;
    if (username == null || username.trim().isEmpty) return Future.value(null);
    return _authorFutureCache.putIfAbsent(
      username,
      () => UserService.getUserByUsername(username),
    );
  }

  String _displayNameFor(UserModel? user, NotificationModel notification) {
    // Prefer profile "display name" (cvData), fallback to login username.
    if (user != null) {
      if (user.userType == 'company') {
        final name = user.cvData?['companyName']?.toString().trim();
        if (name != null && name.isNotEmpty) return name;
      } else {
        final name = user.cvData?['fullName']?.toString().trim();
        if (name != null && name.isNotEmpty) return name;
      }
      if (user.username != null && user.username!.trim().isNotEmpty) {
        return user.username!;
      }
    }
    final fallback = notification.authorUsername?.trim();
    if (fallback != null && fallback.isNotEmpty) return fallback;
    return _language == 'ar' ? 'شخص' : 'Someone';
  }

  String _getNotificationText(NotificationModel notification, String authorName) {
    switch (notification.type) {
      case 'comment':
        return '$authorName ${AppLocalizations.translate('notification_comment', _language)}';
      case 'post_like':
        return '$authorName ${AppLocalizations.translate('notification_post_like', _language)}';
      case 'post_dislike':
        return '$authorName ${AppLocalizations.translate('notification_post_dislike', _language)}';
      case 'comment_like':
        return '$authorName ${AppLocalizations.translate('notification_comment_like', _language)}';
      case 'comment_dislike':
        return '$authorName ${AppLocalizations.translate('notification_comment_dislike', _language)}';
      case 'favorite_post':
        return '$authorName ${AppLocalizations.translate('notification_favorite_post', _language)}';
      default:
        return 'تنبيه جديد';
    }
  }

  IconData _getNotificationIcon(NotificationModel notification) {
    switch (notification.type) {
      case 'comment':
        return Icons.comment;
      case 'post_like':
      case 'comment_like':
        return Icons.thumb_up;
      case 'post_dislike':
      case 'comment_dislike':
        return Icons.thumb_down;
      case 'favorite_post':
        return Icons.add_circle; // أيقونة + جميلة للمنشورات
      default:
        return Icons.notifications;
    }
  }

  Color _getNotificationColor(NotificationModel notification) {
    // إرجاع الألوان الأصلية للقلب والإعجاب وعدم الإعجاب
    switch (notification.type) {
      case 'comment':
        return Colors.blue;
      case 'post_like':
      case 'comment_like':
        return Colors.green;
      case 'post_dislike':
      case 'comment_dislike':
        return Colors.red;
      case 'favorite_post':
        return const Color(0xFF007FFF); // الأزرق لأيقونة المنشور
      default:
        return const Color(0xFF007FFF); // الأزرق للأيقونات الأخرى
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays > 0) {
      return '${difference.inDays} ${AppLocalizations.translate('days', _language)} ${AppLocalizations.translate('ago', _language)}';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ${AppLocalizations.translate('hours', _language)} ${AppLocalizations.translate('ago', _language)}';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} ${AppLocalizations.translate('minutes', _language)} ${AppLocalizations.translate('ago', _language)}';
    } else {
      return AppLocalizations.translate('just_now', _language);
    }
  }

  Future<void> _handleNotificationTap(NotificationModel notification) async {
    // تحديد التنبيه كمقروء
    if (!notification.isRead) {
      await NotificationService.markAsRead(notification.id);
      await _loadNotifications();
    }

    // الرجوع للصفحة الرئيسية مع تمرير بيانات المنشور المحدد
    if (mounted && context.mounted && notification.postId != null) {
      Navigator.pop(context, {
        'postId': notification.postId,
        'commentId': notification.commentId,
      });
    }
  }

  Future<void> _markAllAsRead() async {
    final currentUser = SupabaseConfig.client.auth.currentUser;
    if (currentUser != null) {
      await NotificationService.markAllAsRead(currentUser.id);
      await _loadNotifications();
    }
  }

  Future<void> _deleteAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.translate('delete_all', _language)),
        content: Text(
          _language == 'ar'
              ? 'هل أنت متأكد من حذف جميع التنبيهات؟'
              : 'Are you sure you want to delete all notifications?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel', _language)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              AppLocalizations.translate('delete', _language),
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final currentUser = SupabaseConfig.client.auth.currentUser;
      if (currentUser != null) {
        await NotificationService.deleteAllNotifications(currentUser.id);
        await _loadNotifications();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            AppHeader(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back, color: Color(0xFF007FFF)),
                onPressed: () => Navigator.pop(context),
              ),
              trailing: _notifications.isNotEmpty
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.done_all, color: Color(0xFF007FFF)),
                          onPressed: _markAllAsRead,
                          tooltip: AppLocalizations.translate('mark_all_read', _language),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Color(0xFF007FFF)),
                          onPressed: _deleteAll,
                          tooltip: AppLocalizations.translate('delete_all', _language),
                        ),
                      ],
                    )
                  : null,
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _notifications.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.notifications_none,
                                size: 80,
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                AppLocalizations.translate('no_notifications', _language),
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadNotifications,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _notifications.length,
                            itemBuilder: (context, index) {
                              final notification = _notifications[index];
                              return _buildNotificationCard(notification);
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard(NotificationModel notification) {
    final isUnread = !notification.isRead;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: isUnread
            ? Border.all(color: AppTheme.primaryPurple, width: 2)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _handleNotificationTap(notification),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // صورة بروفايل الشخص مع أيقونة صغيرة
              FutureBuilder<UserModel?>(
                future: _getAuthorUser(notification),
                builder: (context, snapshot) {
                  final user = snapshot.data;
                  final imageUrl = user?.userType == 'company'
                      ? user?.companyImageUrl
                      : user?.profileImageUrl;
                  final isCompany =
                      user?.userType == 'company' || notification.authorType == 'company';

                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.grey[300]!,
                            width: 1,
                          ),
                        ),
                        child: ClipOval(
                          child: imageUrl != null && imageUrl.isNotEmpty
                              ? Image.network(
                                  imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Icon(
                                      isCompany ? Icons.business : Icons.person,
                                      size: 24,
                                      color: Colors.grey[600],
                                    );
                                  },
                                )
                              : Icon(
                                  isCompany ? Icons.business : Icons.person,
                                  size: 24,
                                  color: Colors.grey[600],
                                ),
                        ),
                      ),
                      // أيقونة صغيرة في الزاوية السفلية اليمنى
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 2,
                            ),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: _getNotificationColor(notification),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _getNotificationIcon(notification),
                              color: Colors.white,
                              size: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(width: 12),
              // محتوى التنبيه
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FutureBuilder<UserModel?>(
                      future: _getAuthorUser(notification),
                      builder: (context, snapshot) {
                        final authorName =
                            _displayNameFor(snapshot.data, notification);
                        return Row(
                          children: [
                            Expanded(
                              child: Text(
                                _getNotificationText(notification, authorName),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight:
                                      isUnread ? FontWeight.w600 : FontWeight.w500,
                                  color: const Color(0xFF1F2937),
                                ),
                              ),
                            ),
                            if (isUnread)
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF007FFF),
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatDate(notification.createdAt),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                    if (notification.content != null && notification.content!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          notification.content!,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                            fontStyle: FontStyle.italic,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // أيقونة الحذف
              IconButton(
                icon: const Icon(
                  Icons.delete_outline,
                  color: Color(0xFF007FFF),
                  size: 20,
                ),
                onPressed: () async {
                  await NotificationService.deleteNotification(notification.id);
                  await _loadNotifications();
                },
                tooltip: AppLocalizations.translate('delete', _language),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
