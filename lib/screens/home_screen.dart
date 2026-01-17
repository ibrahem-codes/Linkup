import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/user_service.dart';
import '../services/settings_service.dart';
import '../services/notification_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../widgets/app_header.dart';
import '../widgets/app_bottom_nav.dart';
import '../config/supabase_config.dart';
import 'cv_screen.dart';
import 'cv_list_screen.dart';
import 'posts_screen.dart';
import 'login_screen.dart';
import 'team_screen.dart';
import 'settings_screen.dart';
import 'company_profile_screen.dart';
import 'companies_list_screen.dart';
import 'conversations_screen.dart';
import 'notifications_screen.dart';
import '../widgets/floating_chatbot_bubble.dart';

class HomeScreen extends StatefulWidget {
  final UserModel user;
  final Function(String)? onLanguageChanged;

  const HomeScreen({
    super.key,
    required this.user,
    this.onLanguageChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  // Start app on Profile tab by default
  int _currentIndex = 4;
  late UserModel _currentUser;
  String _language = 'ar';
  int _unreadNotificationsCount = 0;
  String? _highlightPostId;
  String? _highlightCommentId;
  late final AnimationController _bellController;
  late final Animation<double> _bellWiggle;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _bellController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 110),
    );
    _bellWiggle = Tween<double>(begin: -0.42, end: 0.42).animate(
      CurvedAnimation(parent: _bellController, curve: Curves.easeInOut),
    );
    _loadUser();
    _loadLanguage();
    _loadNotificationsCount();
    _startNotificationsPolling();
  }

  @override
  void dispose() {
    _bellController.dispose();
    super.dispose();
  }

  void _syncBellAnimation(int unreadCount) {
    if (unreadCount > 0) {
      if (!_bellController.isAnimating) {
        _bellController.repeat(reverse: true);
      }
    } else {
      if (_bellController.isAnimating) {
        _bellController.stop();
      }
      if (_bellController.value != 0) {
        _bellController.value = 0;
      }
    }
  }

  void _startNotificationsPolling() {
    Future.delayed(const Duration(seconds: 30), () {
      if (mounted) {
        _loadNotificationsCount();
        _startNotificationsPolling();
      }
    });
  }

  Future<void> _loadNotificationsCount() async {
    final currentUser = SupabaseConfig.client.auth.currentUser;
    if (currentUser != null) {
      final count = await NotificationService.getUnreadCount(currentUser.id);
      if (mounted) {
        setState(() {
          _unreadNotificationsCount = count;
        });
        _syncBellAnimation(count);
      }
    }
  }

  Future<void> _loadUser() async {
    final user = await UserService.getCurrentUser();
    if (mounted && user != null) {
      setState(() {
        _currentUser = user;
      });
    }
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() {
        _language = language;
      });
    }
  }

  Future<void> _handleSettingsNavigation() async {
    if (!mounted) return;

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SettingsScreen(
          onLanguageChanged: (language) {
            widget.onLanguageChanged?.call(language);
            _loadLanguage();
            if (mounted) {
              setState(() {});
            }
          },
        ),
      ),
    );

    if (result == true && mounted) {
      await _loadLanguage();
      if (mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _handleLogout() async {
    await UserService.logout();
    if (mounted && context.mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const LoginScreen(),
        ),
      );
    }
  }

  Future<void> _showTeamDialogFrom(BuildContext buttonContext) async {
    final overlay =
        Overlay.of(buttonContext).context.findRenderObject() as RenderBox;
    final box = buttonContext.findRenderObject() as RenderBox;
    final center =
        box.localToGlobal(box.size.center(Offset.zero), ancestor: overlay);
    final size = overlay.size;

    final alignment = Alignment(
      ((center.dx / size.width) * 2.0 - 1.0).clamp(-1.0, 1.0),
      ((center.dy / size.height) * 2.0 - 1.0).clamp(-1.0, 1.0),
    );

    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'team',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, __, ___) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Align(
            alignment: alignment,
            child: const TeamScreen(
              asPopup: true,
              widthFactor: 0.6,
            ),
          ),
        ),
      ),
      transitionBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.78, end: 1.0).animate(curved),
            alignment: alignment,
            child: child,
          ),
        );
      },
    );
  }

  void _handleTabChange(int index) async {
    if (mounted) {
      setState(() {
        _currentIndex = index;
      });
    }

    // تحديث البيانات عند تغيير التبويب
    if (index == 0 || index == 4) {
      await Future.delayed(const Duration(milliseconds: 100));
      await _loadUser();
      if (mounted) {
        setState(() {});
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
        body: Stack(
          children: [
            Column(
              children: [
                AppHeader(
                  leading: Builder(
                    builder: (buttonContext) => IconButton(
                      icon: const Icon(Icons.menu, color: AppTheme.primaryColor),
                      splashRadius: 22,
                      onPressed: () async {
                        final overlay = Overlay.of(buttonContext)
                            .context
                            .findRenderObject() as RenderBox;
                        final box =
                            buttonContext.findRenderObject() as RenderBox;
                        final position = RelativeRect.fromRect(
                          Rect.fromPoints(
                            box.localToGlobal(Offset.zero, ancestor: overlay),
                            box.localToGlobal(
                              box.size.bottomRight(Offset.zero),
                              ancestor: overlay,
                            ),
                          ),
                          Offset.zero & overlay.size,
                        );

                        Widget menuItem({
                          required String label,
                          required IconData icon,
                          required BorderRadius borderRadius,
                        }) {
                          return Container(
                            width: 110,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              gradient: AppTheme.primaryGradient,
                              borderRadius: borderRadius,
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.18),
                                  blurRadius: 18,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Icon(icon, color: Colors.white, size: 16),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    label,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        final action = await showMenu<String>(
                          context: context,
                          position: position,
                          color: Colors.transparent,
                          elevation: 0,
                          items: [
                            PopupMenuItem<String>(
                              value: 'settings',
                              padding: EdgeInsets.zero,
                              child: menuItem(
                                label: AppLocalizations.translate(
                                    'settings', _language),
                                icon: Icons.settings,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(14),
                                ),
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'logout',
                              padding: const EdgeInsets.only(top: 2),
                              child: menuItem(
                                label: AppLocalizations.translate(
                                    'logout', _language),
                                icon: Icons.logout,
                                borderRadius: const BorderRadius.vertical(
                                  bottom: Radius.circular(14),
                                ),
                              ),
                            ),
                          ],
                        );

                        if (action == 'settings') {
                          await _handleSettingsNavigation();
                        } else if (action == 'logout') {
                          await _handleLogout();
                        }
                      },
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        children: [
                          IconButton(
                            icon: AnimatedBuilder(
                              animation: _bellWiggle,
                              builder: (context, child) {
                                final a = _unreadNotificationsCount > 0
                                    ? _bellWiggle.value
                                    : 0.0;
                                final scale = _unreadNotificationsCount > 0
                                    ? (1.0 + (a.abs() * 0.08))
                                    : 1.0;
                                return Transform.rotate(
                                  angle: a,
                                  child: Transform.scale(
                                    scale: scale,
                                    child: child,
                                  ),
                                );
                              },
                              child: const Icon(
                                Icons.notifications,
                                color: Color(0xFF1E90FF),
                              ),
                            ),
                            onPressed: () async {
                              final result = await Navigator.push<Map<String, String?>>(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => NotificationsScreen(user: _currentUser),
                                ),
                              );

                              if (mounted) {
                                await _loadNotificationsCount();
                              }

                              if (mounted && result != null && result['postId'] != null) {
                                setState(() {
                                  _highlightPostId = result['postId'];
                                  _highlightCommentId = result['commentId'];
                                  _currentIndex = 1;
                                });

                                Future.delayed(const Duration(milliseconds: 1000), () {
                                  if (mounted) {
                                    setState(() {
                                      _highlightPostId = null;
                                      _highlightCommentId = null;
                                    });
                                  }
                                });
                              }
                            },
                          ),
                          if (_unreadNotificationsCount > 0)
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 16,
                                  minHeight: 16,
                                ),
                                child: Text(
                                  _unreadNotificationsCount > 99 ? '99+' : '$_unreadNotificationsCount',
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
                      Builder(
                        builder: (teamButtonContext) => IconButton(
                          icon:
                              const Icon(Icons.group, color: Color(0xFF1E90FF)),
                          onPressed: () async {
                            await _showTeamDialogFrom(teamButtonContext);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: IndexedStack(
                    // Keep tab state stable; highlight handled inside PostsScreen.
                    key: ValueKey(_language),
                    index: _currentIndex,
                    children: [
                      CVListScreen(user: _currentUser),
                      PostsScreen(
                        user: _currentUser,
                        highlightPostId: _highlightPostId,
                        highlightCommentId: _highlightCommentId,
                      ),
                      CompaniesListScreen(user: _currentUser),
                      const ConversationsScreen(),
                      _currentUser.userType == 'employee'
                          ? CVScreen(user: _currentUser)
                          : CompanyProfileScreen(company: _currentUser),
                    ],
                  ),
                ),
              ],
            ),
            const FloatingChatBotBubble(),
          ],
        ),
        bottomNavigationBar: AppBottomNav(
          currentIndex: _currentIndex,
          language: _language,
          onTap: _handleTabChange,
          isProfileActive: _currentIndex == 4,
          showConversations: true,
        ),
      ),
    );
  }
}
