import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/splash_screen.dart';
import 'utils/app_theme.dart';
import 'services/settings_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final SettingsService _settingsService = SettingsService();
  String _language = 'ar';

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    // الاستماع لتغييرات اللغة
    _settingsService.addListener(_onLanguageChanged);
  }

  @override
  void dispose() {
    _settingsService.removeListener(_onLanguageChanged);
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      key: ValueKey(_language),
      title: 'LinkUp | لينك اب',
      locale: Locale(_language),
      supportedLocales: const [
        Locale('ar', ''),
        Locale('en', ''),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        primaryColor: AppTheme.primaryPurple,
        primarySwatch: Colors.purple,
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: Colors.transparent,
        textTheme: GoogleFonts.poppinsTextTheme(),
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppTheme.primaryPurple,
          primary: AppTheme.primaryPurple,
          secondary: AppTheme.primaryGreen,
          brightness: Brightness.light,
          surface: Colors.white,
        ),
      ),
      themeMode: ThemeMode.light,
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        return Directionality(
          textDirection:
              _language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: child ?? const SizedBox(),
        );
      },
      home: const SplashScreen(),
    );
  }
}
