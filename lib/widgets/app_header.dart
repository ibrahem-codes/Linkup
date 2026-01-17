import 'package:flutter/material.dart';
import '../services/settings_service.dart';
import 'wave_clipper.dart';

class AppHeader extends StatefulWidget {
  final Widget? leading;
  final Widget? trailing;

  const AppHeader({
    super.key,
    this.leading,
    this.trailing,
  });

  @override
  State<AppHeader> createState() => _AppHeaderState();
}

class _AppHeaderState extends State<AppHeader>
    with SingleTickerProviderStateMixin {
  final SettingsService _settingsService = SettingsService();
  String _language = 'ar';
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _loadLanguage();
    _settingsService.addListener(_onLanguageChanged);
  }

  @override
  void dispose() {
    _settingsService.removeListener(_onLanguageChanged);
    _animationController.dispose();
    super.dispose();
  }

  void _setupAnimations() {
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeInOut,
      ),
    );

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.elasticOut,
      ),
    );

    _animationController.forward();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() => _language = language);
    }
  }

  void _onLanguageChanged() {
    if (mounted) {
      setState(() => _language = _settingsService.language);
    }
  }

  String _getLogoPath() {
    return _language == 'ar'
        ? 'assets/images/هاد هوو2-01.png'
        : 'assets/images/هاظ2-01.png';
  }

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: WaveClipper(),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.fromARGB(255, 154, 154, 190),
              Color.fromARGB(255, 229, 239, 250),
              Color.fromARGB(255, 255, 255, 255),
              Color.fromARGB(255, 155, 168, 185),
            ],
            stops: [0.0, 0.3, 0.7, 1.0],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 50),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Leading widget (hamburger menu, back button, etc.)
                    widget.leading ?? const SizedBox(width: 40),
                    // Logo في الوسط
                    Expanded(
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: ScaleTransition(
                          scale: _scaleAnimation,
                          child: Image.asset(
                            _getLogoPath(),
                            width: 120,
                            height: 60,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    // Trailing widget (notifications, etc.)
                    widget.trailing ?? const SizedBox(width: 40),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
