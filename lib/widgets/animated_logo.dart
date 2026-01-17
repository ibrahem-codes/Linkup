import 'package:flutter/material.dart';
import '../utils/app_theme.dart';

class AnimatedLogo extends StatefulWidget {
  final double? width;
  final double? height;
  final bool showGlow;
  final Duration animationDuration;
  final Color? glowColor;

  const AnimatedLogo({
    super.key,
    this.width,
    this.height,
    this.showGlow = true,
    this.animationDuration = const Duration(milliseconds: 2000),
    this.glowColor,
  });

  @override
  State<AnimatedLogo> createState() => _AnimatedLogoState();
}

class _AnimatedLogoState extends State<AnimatedLogo>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.animationDuration,
    );

    // Fade animation (0.0 to 1.0)
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.5, curve: Curves.easeIn),
      ),
    );

    // Scale animation - يبدأ صغير ويتكبر (تقريب)
    _scaleAnimation = Tween<double>(
      begin: 0.6, // يبدأ أصغر (بعيد)
      end: 1.0, // ينتهي بالحجم الكامل (قريب)
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logoWidget = Image.asset(
      'assets/images/هاظ2-01.png',
      width: widget.width,
      height: widget.height,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return _buildFallback();
      },
    );

    return FadeTransition(
      opacity: _fadeAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.showGlow
            ? Container(
                width: widget.width,
                height: widget.height,
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: (widget.glowColor ?? AppTheme.primaryColor)
                          .withValues(alpha: 0.3),
                      blurRadius: 30,
                      spreadRadius: 5,
                    ),
                    BoxShadow(
                      color: (widget.glowColor ?? AppTheme.primaryLight)
                          .withValues(alpha: 0.2),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: logoWidget,
              )
            : logoWidget,
      ),
    );
  }

  Widget _buildFallback() {
    return Container(
      width: widget.width ?? 100,
      height: widget.height ?? 100,
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Icon(
        Icons.business,
        color: Colors.white,
        size: (widget.width ?? 100) * 0.4,
      ),
    );
  }
}
