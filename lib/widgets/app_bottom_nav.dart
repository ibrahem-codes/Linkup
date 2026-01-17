import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../utils/app_localizations.dart';

class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTap;
  final bool isProfileActive;
  final bool showConversations;
  final String language;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.language,
    this.isProfileActive = false,
    this.showConversations = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        boxShadow: [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.1),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildNavItem(
                icon: null,
                imagePath: 'assets/images/حقيبة-01.png',
                label: AppLocalizations.translate('posts', language),
                index: 1,
                isActive: currentIndex == 1,
              ),
              _buildNavItem(
                icon: null,
                imagePath: 'assets/images/سيرة ذاتية-01.png',
                label: AppLocalizations.translate('cvs', language),
                index: 0,
                isActive: currentIndex == 0,
              ),
              _buildNavItem(
                icon: null,
                imagePath: 'assets/images/بني ادم كبير بالحجم-01.png',
                label: AppLocalizations.translate('profile', language),
                index: 4,
                isActive: currentIndex == 4 || isProfileActive,
                isProminent: true,
              ),
              _buildNavItem(
                icon: null,
                imagePath: 'assets/images/شركات-01.png',
                label: AppLocalizations.translate('companies', language),
                index: 2,
                isActive: currentIndex == 2,
              ),
              if (showConversations)
                _buildNavItem(
                  icon: null,
                  imagePath: 'assets/images/محادثة-01.png',
                  label: AppLocalizations.translate('chat', language),
                  index: 3,
                  isActive: currentIndex == 3,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    IconData? icon,
    String? imagePath,
    required String label,
    required int index,
    required bool isActive,
    bool isProminent = false,
  }) {
    final color = isActive
        ? AppTheme.primaryColor
        : AppTheme.primaryColor.withValues(alpha: 0.6);

    Widget iconWidget;
    if (imagePath != null) {
      iconWidget = Image.asset(
        imagePath,
        width: isProminent ? 28 : 24,
        height: isProminent ? 28 : 24,
      );
    } else {
      iconWidget = Icon(
        icon,
        color: color,
        size: isProminent ? 28 : 24,
      );
    }

    return Expanded(
      child: InkWell(
        onTap: () => onTap(index),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: EdgeInsets.symmetric(
            vertical: isProminent ? 10 : 8,
            horizontal: 4,
          ),
          decoration: isProminent && isActive
              ? BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                )
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconWidget,
              if (isActive) ...[
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: isProminent ? 13 : 12,
                    fontWeight: isProminent ? FontWeight.w700 : FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
