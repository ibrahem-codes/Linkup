import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService extends ChangeNotifier {
  static const String _languageKey = 'language';
  static final SettingsService _instance = SettingsService._internal();
  factory SettingsService() => _instance;
  SettingsService._internal();

  String _language = 'ar';
  String get language => _language;

  // تهيئة اللغة عند بدء التطبيق
  Future<void> initialize() async {
    _language = await getLanguage();
    notifyListeners();
  }

  // الحصول على اللغة الحالية (static للتوافق مع الكود الحالي)
  static Future<String> getLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_languageKey) ?? 'ar';
  }

  // حفظ اللغة وتحديث الـ state
  Future<void> setLanguage(String language) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, language);
    _language = language;
    notifyListeners();
  }
}
