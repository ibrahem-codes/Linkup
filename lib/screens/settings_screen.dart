import 'package:flutter/material.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import 'admin_login_screen.dart';
import 'popularity_info_screen.dart';

class SettingsScreen extends StatefulWidget {
  final Function(String) onLanguageChanged;

  const SettingsScreen({
    super.key,
    required this.onLanguageChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _currentLanguage = 'ar';

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() {
        _currentLanguage = language;
      });
    }
  }

  Future<void> _changeLanguage(String language) async {
    // التحقق من أن اللغة مختلفة عن اللغة الحالية
    if (language == _currentLanguage) return;

    // إظهار رسالة تأكيد
    final shouldChange = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            AppLocalizations.translate(
                'language_change_title', _currentLanguage),
          ),
          content: Text(
            AppLocalizations.translate(
                'language_change_message', _currentLanguage),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                AppLocalizations.translate('cancel', _currentLanguage),
                style: const TextStyle(color: Colors.grey),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                AppLocalizations.translate('ok', _currentLanguage),
                style: const TextStyle(color: Color(0xFF7C3AED)),
              ),
            ),
          ],
        );
      },
    );

    // إذا اختار المستخدم موافق، قم بتغيير اللغة
    if (shouldChange == true && mounted) {
      final settingsService = SettingsService();
      await settingsService.setLanguage(language);
      if (mounted) {
        setState(() => _currentLanguage = language);
        widget.onLanguageChanged(language);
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
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(AppLocalizations.translate('settings', _currentLanguage)),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
                // تغيير اللغة
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.translate('language', _currentLanguage),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 15),
                        // زر تغيير اللغة بتصميم جميل
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.grey[300]!,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _buildLanguageOption(
                                  'ar',
                                  '🇵🇸',
                                  AppLocalizations.translate('arabic', _currentLanguage),
                                  _currentLanguage == 'ar',
                                  () => _changeLanguage('ar'),
                                ),
                              ),
                              Container(
                                width: 1.5,
                                height: 50,
                                color: Colors.grey[300],
                              ),
                              Expanded(
                                child: _buildLanguageOption(
                                  'en',
                                  '🇬🇧',
                                  AppLocalizations.translate('english', _currentLanguage),
                                  _currentLanguage == 'en',
                                  () => _changeLanguage('en'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // لوحة الإدارة
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.admin_panel_settings,
                      color: AppTheme.primaryColor,
                    ),
                    title: Text(AppLocalizations.translate('admin_panel', _currentLanguage)),
                    subtitle: Text(AppLocalizations.translate('admin_panel_description', _currentLanguage)),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AdminLoginScreen(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                // شرح نقاط الشهرة (Popularity)
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.trending_up_rounded,
                      color: AppTheme.primaryColor,
                    ),
                    title: Text(AppLocalizations.translate(
                        'popularity_guide_title', _currentLanguage)),
                    subtitle: Text(AppLocalizations.translate(
                        'popularity_guide_subtitle', _currentLanguage)),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              PopularityInfoScreen(language: _currentLanguage),
                        ),
                      );
                    },
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption(
    String languageCode,
    String flag,
    String label,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF7C3AED).withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: isSelected
              ? Border.all(
                  color: const Color(0xFF7C3AED),
                  width: 2,
                )
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              flag,
              style: const TextStyle(fontSize: 24),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected
                    ? const Color(0xFF7C3AED)
                    : Colors.grey[700],
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              const Icon(
                Icons.check_circle,
                color: Color(0xFF7C3AED),
                size: 20,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
