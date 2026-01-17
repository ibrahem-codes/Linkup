import 'package:flutter/material.dart';
import '../services/user_service.dart';
import '../services/settings_service.dart';
import '../models/user_model.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../widgets/app_header.dart';
import 'home_screen.dart';
import 'team_screen.dart';
import 'settings_screen.dart';

class LoginScreen extends StatefulWidget {
  final Function(String)? onLanguageChanged;

  const LoginScreen({
    super.key,
    this.onLanguageChanged,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLogin = true;
  String? _selectedUserType;
  bool _isUsernameAvailable = true;
  bool _checkingUsername = false;
  String _language = 'ar';

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() => _language = language);
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _checkUsernameAvailability() async {
    if (_usernameController.text.isEmpty) {
      if (mounted) {
        setState(() => _isUsernameAvailable = true);
      }
      return;
    }

    if (mounted) {
      setState(() => _checkingUsername = true);
    }
    final available =
        await UserService.isUsernameAvailable(_usernameController.text);
    if (mounted) {
      setState(() {
        _isUsernameAvailable = available;
        _checkingUsername = false;
      });
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_isLogin && _selectedUserType == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppLocalizations.translate(
                  'please_select_user_type', _language))),
        );
      }
      return;
    }

    if (!_isLogin && !_isUsernameAvailable) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  AppLocalizations.translate('username_taken', _language))),
        );
      }
      return;
    }

    if (_isLogin) {
      // تسجيل الدخول
      if (_selectedUserType == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(AppLocalizations.translate(
                    'please_select_user_type', _language))),
          );
        }
        return;
      }
      try {
        final user = await UserService.login(
          _usernameController.text,
          _passwordController.text,
          userType: _selectedUserType,
        );

        if (user != null) {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => HomeScreen(
                  user: user,
                  onLanguageChanged: widget.onLanguageChanged,
                ),
              ),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content: Text(
                      AppLocalizations.translate('login_failed', _language))),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          String errorMessage =
              AppLocalizations.translate('login_failed', _language);

          // التحقق من نوع الخطأ
          final errorString = e.toString().toLowerCase();
          if (errorString.contains('email not confirmed') ||
              errorString.contains('email_not_confirmed') ||
              errorString.contains('not confirmed')) {
            errorMessage = AppLocalizations.translate(
                'email_not_confirmed_check', _language);
          }

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } else {
      // التسجيل
      final user = UserModel(
        email: _emailController.text,
        username: _usernameController.text,
        password: _passwordController.text,
        userType: _selectedUserType!,
      );

      final success = await UserService.registerUser(user);
      if (success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _language == 'ar'
                    ? 'تم إنشاء الحساب بنجاح. يرجى تسجيل الدخول'
                    : 'Account created successfully. Please login',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
        // إعادة تعيين النموذج
        if (mounted) {
          setState(() {
            _isLogin = true;
            _selectedUserType = null;
            _emailController.clear();
            _usernameController.clear();
            _passwordController.clear();
            _confirmPasswordController.clear();
          });
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    AppLocalizations.translate('register_failed', _language))),
          );
        }
      }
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
            child: const TeamScreen(asPopup: true, widthFactor: 0.6),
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
            // Header
            AppHeader(
              leading: Builder(
                builder: (buttonContext) => IconButton(
                  icon: const Icon(Icons.menu, color: AppTheme.primaryColor),
                  splashRadius: 22,
                  onPressed: () async {
                    final overlay = Overlay.of(buttonContext)
                        .context
                        .findRenderObject() as RenderBox;
                    final box = buttonContext.findRenderObject() as RenderBox;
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
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ],
                    );

                    if (action == 'settings') {
                      if (!context.mounted) return;
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => SettingsScreen(
                            onLanguageChanged: (language) {
                              widget.onLanguageChanged?.call(language);
                              _loadLanguage();
                              setState(() {});
                            },
                          ),
                        ),
                      );
                      if (mounted) {
                        await _loadLanguage();
                        if (mounted) {
                          setState(() {});
                        }
                      }
                    }
                  },
                ),
              ),
              trailing: Builder(
                builder: (teamButtonContext) => IconButton(
                  icon: const Icon(Icons.group, color: Color(0xFF1E90FF)),
                  onPressed: () async {
                    await _showTeamDialogFrom(teamButtonContext);
                  },
                ),
              ),
            ),

            // Main content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 20),

                      // خيارات نوع المستخدم (في تسجيل الدخول والتسجيل)
                      ...[
                        Row(
                          children: [
                            Expanded(
                              child: _UserTypeCard(
                                isSelected: _selectedUserType == 'company',
                                imagePath: 'assets/images/شركات-01.png',
                                title: AppLocalizations.translate(
                                    'companies_plural', _language),
                                subtitle: '',
                                color: AppTheme.primaryColor,
                                onTap: () => setState(
                                    () => _selectedUserType = 'company'),
                              ),
                            ),
                            const SizedBox(width: 15),
                            Expanded(
                              child: _UserTypeCard(
                                isSelected: _selectedUserType == 'employee',
                                imagePath: 'assets/images/شخصين-01.png',
                                title: AppLocalizations.translate(
                                    'employees_plural', _language),
                                subtitle: '',
                                color: AppTheme.primaryColor,
                                onTap: () => setState(
                                    () => _selectedUserType = 'employee'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 30),
                      ],

                      // حقل الإيميل (فقط عند التسجيل)
                      if (!_isLogin) ...[
                        TextFormField(
                          controller: _emailController,
                          textDirection: _language == 'ar'
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          textAlign: _language == 'ar'
                              ? TextAlign.right
                              : TextAlign.left,
                          style: const TextStyle(
                            color: Color(0xFF1F2937),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: AppTheme.inputDecorationWithLabel(
                            AppLocalizations.translate('email', _language),
                            prefixIcon: Icons.email,
                          ),
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppLocalizations.translate(
                                  'enter_email', _language);
                            }
                            if (!value.contains('@')) {
                              return AppLocalizations.translate(
                                  'invalid_email', _language);
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 15),
                      ],

                      // حقل اسم المستخدم (في تسجيل الدخول والتسجيل)
                      ...[
                        TextFormField(
                          controller: _usernameController,
                          textDirection: _language == 'ar'
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          textAlign: _language == 'ar'
                              ? TextAlign.right
                              : TextAlign.left,
                          style: const TextStyle(
                            color: Color(0xFF1F2937),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: AppTheme.inputDecorationWith(
                            labelText: AppLocalizations.translate(
                                'username', _language),
                            prefixIcon: Icons.person,
                            suffixIcon: !_isLogin && _checkingUsername
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : !_isLogin &&
                                        _usernameController.text.isNotEmpty
                                    ? Icon(
                                        _isUsernameAvailable
                                            ? Icons.check_circle
                                            : Icons.cancel,
                                        color: _isUsernameAvailable
                                            ? Colors.green
                                            : Colors.red,
                                      )
                                    : null,
                          ),
                          onChanged: !_isLogin
                              ? (_) => _checkUsernameAvailability()
                              : null,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppLocalizations.translate(
                                  'enter_username', _language);
                            }
                            if (!_isLogin && !_isUsernameAvailable) {
                              return AppLocalizations.translate(
                                  'username_taken', _language);
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 15),
                      ],

                      // حقل كلمة المرور
                      TextFormField(
                        controller: _passwordController,
                        textDirection: _language == 'ar'
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        textAlign: _language == 'ar'
                            ? TextAlign.right
                            : TextAlign.left,
                        style: const TextStyle(
                          color: Color(0xFF1F2937),
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: AppTheme.inputDecorationWithLabel(
                          AppLocalizations.translate('password', _language),
                          prefixIcon: Icons.lock,
                        ),
                        obscureText: true,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return AppLocalizations.translate(
                                'enter_password', _language);
                          }
                          if (!_isLogin && value.length < 6) {
                            return AppLocalizations.translate(
                                'password_min_length', _language);
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 15),

                      // حقل تأكيد كلمة المرور (فقط عند التسجيل)
                      if (!_isLogin) ...[
                        TextFormField(
                          controller: _confirmPasswordController,
                          textDirection: _language == 'ar'
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          textAlign: _language == 'ar'
                              ? TextAlign.right
                              : TextAlign.left,
                          style: const TextStyle(
                            color: Color(0xFF1F2937),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: AppTheme.inputDecorationWithLabel(
                            AppLocalizations.translate(
                                'confirm_password', _language),
                            prefixIcon: Icons.lock_outline,
                          ),
                          obscureText: true,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppLocalizations.translate(
                                  'confirm_password_required', _language);
                            }
                            if (value != _passwordController.text) {
                              return AppLocalizations.translate(
                                  'passwords_not_match', _language);
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),
                      ],

                      // زر الإرسال
                      SizedBox(
                        width: double.infinity,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.bottomRight,
                              end: Alignment.topLeft,
                              colors: [
                                Color(0xFF2563EB),
                                Color(0xFF3B82F6),
                                Color(0xFF60A5FA),
                              ],
                              stops: [0.0, 0.5, 1.0],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF2563EB)
                                    .withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: _handleSubmit,
                            style: AppTheme.primaryButtonStyle,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Text(
                                _isLogin
                                    ? AppLocalizations.translate(
                                        'login', _language)
                                    : AppLocalizations.translate(
                                        'register', _language),
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                    color: Colors.white,
                                    shadows: [
                                      Shadow(
                                        color: Colors.black26,
                                        blurRadius: 4,
                                        offset: Offset(0, 1),
                                      ),
                                    ]),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 15),

                      // زر التبديل بين تسجيل الدخول والتسجيل
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _isLogin = !_isLogin;
                            _selectedUserType = null;
                          });
                        },
                        child: Text(
                          _isLogin
                              ? AppLocalizations.translate(
                                  'no_account', _language)
                              : AppLocalizations.translate(
                                  'have_account', _language),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Widget للبطاقة مع تأثير التكبير
class _UserTypeCard extends StatefulWidget {
  final bool isSelected;
  final String? imagePath;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _UserTypeCard({
    required this.isSelected,
    this.imagePath,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  State<_UserTypeCard> createState() => _UserTypeCardState();
}

class _UserTypeCardState extends State<_UserTypeCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    _controller.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
    widget.onTap();
  }

  void _handleTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _handleTapDown,
      onTapUp: _handleTapUp,
      onTapCancel: _handleTapCancel,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(20),
          decoration: widget.isSelected
              ? BoxDecoration(
                  color: widget.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: widget.color,
                    width: 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.color.withValues(alpha: 0.2),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                      spreadRadius: 0,
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                      spreadRadius: 0,
                    ),
                  ],
                )
              : AppTheme.cardDecoration,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 45,
                width: 45,
                alignment: Alignment.center,
                constraints: const BoxConstraints(
                  minWidth: 45,
                  maxWidth: 45,
                  minHeight: 45,
                  maxHeight: 45,
                ),
                child: widget.imagePath != null
                    ? Image.asset(
                        widget.imagePath!,
                        width: 45,
                        height: 45,
                        fit: BoxFit.contain,
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 10),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: widget.isSelected ? 16 : 14,
                  fontWeight:
                      widget.isSelected ? FontWeight.bold : FontWeight.w600,
                  color: widget.isSelected
                      ? Colors.white
                      : const Color(0xFF374151),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
