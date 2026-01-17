import 'package:flutter/material.dart';

class AppTheme {
  // ========== Color Palette - Modern Professional Design ==========

  // Primary Colors - Blue Gradient
  static const Color primaryColor = Color(0xFF3B82F6); // Blue 500
  static const Color primaryDark = Color(0xFF2563EB); // Blue 600
  static const Color primaryLight = Color(0xFF60A5FA); // Blue 400
  static const Color primaryLighter = Color(0xFF93C5FD); // Blue 300

  // Secondary Colors - Teal/Cyan
  static const Color secondaryColor = Color(0xFF14B8A6); // Teal 500
  static const Color secondaryDark = Color(0xFF0D9488); // Teal 600
  static const Color secondaryLight = Color(0xFF5EEAD4); // Teal 300

  // Accent Colors
  static const Color accentOrange = Color(0xFFF97316); // Orange 500
  static const Color accentAmber = Color(0xFFF59E0B); // Amber 500
  static const Color accentGreen = Color(0xFF10B981); // Emerald 500

  // Neutral Colors - Modern Grays
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF0F172A); // Slate 900
  static const Color darkGrey = Color(0xFF1E293B); // Slate 800
  static const Color grey = Color(0xFF475569); // Slate 600
  static const Color lightGrey = Color(0xFFF1F5F9); // Slate 100
  static const Color lighterGrey = Color(0xFFF8FAFC); // Slate 50

  // Status Colors
  static const Color success = Color(0xFF10B981); // Emerald 500
  static const Color warning = Color(0xFFF59E0B); // Amber 500
  static const Color error = Color(0xFFEF4444); // Red 500
  static const Color info = Color(0xFF3B82F6); // Blue 500

  // Background Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF60A5FA), // Blue 400 - أفتح
      Color(0xFF3B82F6), // Blue 500 - أفتح
      Color(0xFF2563EB), // Blue 600 - أفتح
    ],
    stops: [0.0, 0.5, 1.0],
  );

  static const LinearGradient secondaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF14B8A6), // Teal 500
      Color(0xFF06B6D4), // Cyan 500
    ],
  );

  static const LinearGradient darkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1E293B), // Slate 800
      Color(0xFF0F172A), // Slate 900
    ],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFE0F2FE), // Light blue - أفتح أزرق
      Color(0xFFDBEAFE), // Lighter blue - أفتح أزرق أكثر
    ],
  );

  // ========== Button Styles ==========

  static ButtonStyle get primaryButtonStyle => ElevatedButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: white,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 0,
        shadowColor: Colors.transparent,
      );

  static ButtonStyle get secondaryButtonStyle => ElevatedButton.styleFrom(
        backgroundColor: secondaryColor,
        foregroundColor: white,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 0,
        shadowColor: secondaryColor.withValues(alpha: 0.3),
      );

  static ButtonStyle get outlineButtonStyle => OutlinedButton.styleFrom(
        foregroundColor: primaryColor,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
        side: const BorderSide(color: primaryColor, width: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      );

  static ButtonStyle get textButtonStyle => TextButton.styleFrom(
        foregroundColor: primaryColor,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      );

  // Legacy support (for backward compatibility)
  static ButtonStyle get greenButtonStyle => ElevatedButton.styleFrom(
        backgroundColor: accentGreen,
        foregroundColor: white,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 0,
      );

  static ButtonStyle get purpleButtonStyle => primaryButtonStyle;

  static ButtonStyle get blackButtonStyle => ElevatedButton.styleFrom(
        backgroundColor: black,
        foregroundColor: white,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: 0,
      );

  // ========== Card Styles ==========

  static BoxDecoration get cardDecoration => BoxDecoration(
        gradient: cardGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.15),
            blurRadius: 25,
            offset: const Offset(0, 8),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
        border: Border.all(
          color: primaryLight.withValues(alpha: 0.3),
          width: 1.5,
        ),
      );

  static BoxDecoration get elevatedCardDecoration => BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.1),
            blurRadius: 30,
            offset: const Offset(0, 8),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
        ],
      );

  static BoxDecoration get glassCardDecoration => BoxDecoration(
        color: white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: white.withValues(alpha: 0.2),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      );

  // ========== Input Decoration ==========

  static final InputDecoration _baseInputDecoration = InputDecoration(
    filled: true,
    fillColor: lighterGrey,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: lightGrey, width: 1.5),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: lightGrey, width: 1.5),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: primaryColor, width: 2.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: error, width: 1.5),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: error, width: 2.5),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
    labelStyle: const TextStyle(
      color: darkGrey,
      fontWeight: FontWeight.w600,
      fontSize: 14,
    ),
    floatingLabelStyle: const TextStyle(
      color: darkGrey,
      fontWeight: FontWeight.w700,
      fontSize: 14,
    ),
    floatingLabelBehavior: FloatingLabelBehavior.auto,
    floatingLabelAlignment: FloatingLabelAlignment.start,
    hintStyle: TextStyle(
      color: grey.withValues(alpha: 0.7),
      fontSize: 14,
    ),
  );

  static InputDecoration get inputDecoration => _baseInputDecoration;

  static InputDecoration inputDecorationWith({
    required String labelText,
    IconData? prefixIcon,
    Widget? suffixIcon,
    String? hintText,
    String? helperText,
    String? errorText,
    bool? filled,
    Color? fillColor,
  }) {
    return _baseInputDecoration.copyWith(
      label: _FloatingLabelWithBackground(labelText: labelText),
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, color: primaryColor, size: 22)
          : null,
      suffixIcon: suffixIcon,
      hintText: hintText,
      helperText: helperText,
      errorText: errorText,
      filled: filled,
      fillColor: fillColor ?? lighterGrey,
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      floatingLabelStyle: const TextStyle(
        color: Colors.transparent,
        fontWeight: FontWeight.w700,
        fontSize: 14,
      ),
    );
  }

  static InputDecoration get baseInputDecoration => _baseInputDecoration;

  static InputDecoration inputDecorationWithLabel(String labelText,
      {IconData? prefixIcon, Widget? suffixIcon}) {
    return inputDecorationWith(
      labelText: labelText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
    );
  }

  // ========== Text Styles ==========

  static const TextStyle headingLarge = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.bold,
    color: black,
    letterSpacing: -0.5,
    height: 1.2,
  );

  static const TextStyle headingMedium = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.bold,
    color: black,
    letterSpacing: -0.3,
    height: 1.3,
  );

  static const TextStyle headingSmall = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: black,
    letterSpacing: -0.2,
    height: 1.4,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: darkGrey,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: darkGrey,
    height: 1.5,
  );

  static const TextStyle bodySmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: grey,
    height: 1.5,
  );

  static const TextStyle clearTextStyle = TextStyle(
    color: darkGrey,
    fontWeight: FontWeight.w600,
    fontSize: 14,
  );

  static const TextStyle clearLabelStyle = TextStyle(
    color: darkGrey,
    fontWeight: FontWeight.w700,
    fontSize: 14,
  );

  // ========== App Bar Theme ==========

  static AppBarTheme get appBarTheme => const AppBarTheme(
        elevation: 0,
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: white,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: white,
          letterSpacing: 0.5,
        ),
      );

  // ========== Background Container ==========

  static Widget buildGradientBackground({Widget? child}) {
    return Container(
      decoration: const BoxDecoration(
        gradient: primaryGradient,
      ),
      child: child,
    );
  }

  // Legacy color support
  static const Color primaryPurple = primaryColor;
  static const Color lightPurple = primaryLight;
  static const Color primaryGreen = accentGreen;
  static const Color lightGreen = secondaryLight;
  static const Color yellow = accentAmber;
}

// ========== Floating Label with Background ==========
class _FloatingLabelWithBackground extends StatelessWidget {
  final String labelText;

  const _FloatingLabelWithBackground({required this.labelText});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        labelText,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 13,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
