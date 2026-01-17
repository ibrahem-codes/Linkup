import 'package:flutter/material.dart';
import '../services/admin_service.dart';
import '../models/user_model.dart';
import '../utils/app_theme.dart';
import '../utils/universities_data.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';

class AddEmployeeScreen extends StatefulWidget {
  const AddEmployeeScreen({super.key});

  @override
  State<AddEmployeeScreen> createState() => _AddEmployeeScreenState();
}

class _AddEmployeeScreenState extends State<AddEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _phoneController = TextEditingController();
  final _bioController = TextEditingController();
  final _profileImageUrlController = TextEditingController();

  bool _isLoading = false;
  String? _selectedLocation;
  String? _selectedUniversity;
  String? _selectedMajor;
  String _language = 'ar';
  late SettingsService _settingsService;

  @override
  void initState() {
    super.initState();
    _settingsService = SettingsService();
    _settingsService.addListener(_onLanguageChanged);
    _loadLanguage();
  }

  @override
  void dispose() {
    _settingsService.removeListener(_onLanguageChanged);
    _usernameController.dispose();
    _emailController.dispose();
    _fullNameController.dispose();
    _birthDateController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    _profileImageUrlController.dispose();
    super.dispose();
  }

  void _onLanguageChanged() {
    if (mounted) {
      setState(() {
        _language = _settingsService.language;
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

  // دالة لاختيار تاريخ الميلاد
  Future<void> _selectBirthDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 365 * 25)),
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
      locale: _language == 'ar'
          ? const Locale('ar', 'SA')
          : const Locale('en', 'US'),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.primaryColor,
            ),
          ),
          child: child!,
        );
      },
    );
    if (date != null && mounted) {
      setState(() {
        _birthDateController.text = '${date.day}/${date.month}/${date.year}';
      });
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
          title:
              Text(AppLocalizations.translate('add_new_employee', _language)),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.logout, color: Colors.white),
              ),
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              tooltip: 'خروج',
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // معلومات الحساب
                Card(
                  color: const Color(0xFFE0F2FE),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSectionTitle(AppLocalizations.translate(
                            'account_info', _language)),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _usernameController,
                          decoration: AppTheme.inputDecorationWith(
                            labelText: AppLocalizations.translate(
                                'username', _language),
                            prefixIcon: Icons.person,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1F2937),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          validator: (value) {
                            if (value == null ||
                                value.isEmpty ||
                                value.trim().isEmpty) {
                              return AppLocalizations.translate(
                                  'username_required', _language);
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _emailController,
                          decoration: AppTheme.inputDecorationWith(
                            labelText:
                                AppLocalizations.translate('email', _language),
                            prefixIcon: Icons.email,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1F2937),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppLocalizations.translate(
                                  'email_required', _language);
                            }
                            if (!value.contains('@') || !value.contains('.')) {
                              return AppLocalizations.translate(
                                  'email_invalid', _language);
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // البيانات الشخصية
                Card(
                  color: const Color(0xFFE0F2FE),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSectionTitle(AppLocalizations.translate(
                            'personal_info_title', _language)),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _fullNameController,
                          decoration: AppTheme.inputDecorationWith(
                            labelText:
                                '${AppLocalizations.translate('full_name', _language)} *',
                            prefixIcon: Icons.badge,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1F2937),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppLocalizations.translate(
                                  'full_name_required', _language);
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _birthDateController,
                          decoration: AppTheme.inputDecorationWith(
                            labelText: AppLocalizations.translate(
                                'birth_date', _language),
                            prefixIcon: Icons.calendar_today,
                            hintText: 'اضغط لاختيار التاريخ',
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1F2937),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          readOnly: true,
                          onTap: _selectBirthDate,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'الرجاء اختيار تاريخ الميلاد';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          key: ValueKey(
                              'location_${_selectedLocation}_$_language'),
                          initialValue: _selectedLocation,
                          isExpanded: true,
                          selectedItemBuilder: (context) {
                            return UniversitiesData.getCities(_language)
                                .map(
                                  (city) => Text(
                                    city,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                                .toList();
                          },
                          decoration: AppTheme.inputDecorationWith(
                            labelText:
                                '${AppLocalizations.translate('location', _language)} *',
                            prefixIcon: Icons.location_on,
                          ),
                          hint: Text(AppLocalizations.translate(
                              'select_city', _language)),
                          items:
                              UniversitiesData.getCities(_language).map((city) {
                            final arabicCity = _language == 'ar'
                                ? city
                                : UniversitiesData.translateCity(city, 'ar') ??
                                    city;
                            return DropdownMenuItem(
                              value: arabicCity,
                              child: Text(
                                city,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedLocation = value;
                            });
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppLocalizations.translate(
                                  'enter_location', _language);
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // التعليم
                Card(
                  color: const Color(0xFFE0F2FE),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSectionTitle(AppLocalizations.translate(
                            'education_title', _language)),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          key: ValueKey(
                              'university_${_selectedUniversity}_$_language'),
                          initialValue: _selectedUniversity,
                          isExpanded: true,
                          selectedItemBuilder: (context) {
                            return UniversitiesData.getUniversities(_language)
                                .map(
                                  (university) => Text(
                                    university,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                                .toList();
                          },
                          decoration: AppTheme.inputDecorationWith(
                            labelText:
                                '${AppLocalizations.translate('university', _language)} *',
                            prefixIcon: Icons.school,
                          ),
                          hint: Text(AppLocalizations.translate(
                              'select_university', _language)),
                          items: UniversitiesData.getUniversities(_language)
                              .map((university) {
                            final arabicUniversity = _language == 'ar'
                                ? university
                                : UniversitiesData.translateUniversity(
                                        university, 'ar') ??
                                    university;
                            return DropdownMenuItem(
                              value: arabicUniversity,
                              child: Text(
                                university,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedUniversity = value;
                              _selectedMajor = null;
                            });
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppLocalizations.translate(
                                  'select_university', _language);
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        if (_selectedUniversity != null)
                          DropdownButtonFormField<String>(
                            key: ValueKey(
                                'major_${_selectedUniversity}_${_selectedMajor}_$_language'),
                            initialValue: _selectedMajor,
                            isExpanded: true,
                            selectedItemBuilder: (context) {
                              return UniversitiesData.getMajorsForUniversity(
                                      _selectedUniversity!, _language)
                                  .map(
                                    (major) => Text(
                                      major,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  )
                                  .toList();
                            },
                            decoration: AppTheme.inputDecorationWith(
                              labelText:
                                  '${AppLocalizations.translate('major', _language)} *',
                              prefixIcon: Icons.book,
                            ),
                            hint: Text(AppLocalizations.translate(
                                'select_major', _language)),
                            items: UniversitiesData.getMajorsForUniversity(
                                    _selectedUniversity!, _language)
                                .map((major) {
                              final arabicMajor = _language == 'ar'
                                  ? major
                                  : UniversitiesData.translateMajor(
                                          major, 'ar') ??
                                      major;
                              return DropdownMenuItem(
                                value: arabicMajor,
                                child: Text(
                                  major,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedMajor = value;
                              });
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return AppLocalizations.translate(
                                    'select_major', _language);
                              }
                              return null;
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // معلومات التواصل
                Card(
                  color: const Color(0xFFE0F2FE),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSectionTitle(AppLocalizations.translate(
                            'contact_info_title', _language)),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _phoneController,
                          decoration: AppTheme.inputDecorationWith(
                            labelText:
                                AppLocalizations.translate('phone', _language),
                            prefixIcon: Icons.phone,
                          ),
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _profileImageUrlController,
                          decoration: AppTheme.inputDecorationWith(
                            labelText: AppLocalizations.translate(
                                'profile_image_url', _language),
                            prefixIcon: Icons.image,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // النبذة الشخصية
                Card(
                  color: const Color(0xFFE0F2FE),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSectionTitle(
                            AppLocalizations.translate('bio_title', _language)),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _bioController,
                          decoration: AppTheme.inputDecorationWith(
                            labelText: AppLocalizations.translate(
                                'bio_about_employee', _language),
                            prefixIcon: Icons.description,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF1F2937),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 4,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // زر الحفظ
                Container(
                  decoration: BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryColor.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveEmployee,
                    style: AppTheme.primaryButtonStyle,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                            AppLocalizations.translate(
                                'add_employee', _language),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: AppTheme.primaryPurple,
      ),
    );
  }

  Future<void> _saveEmployee() async {
    // التحقق من البيانات المطلوبة أولاً
    final fullName = _fullNameController.text.trim();
    final university = _selectedUniversity?.trim() ?? '';
    final major = _selectedMajor?.trim() ?? '';
    final location = _selectedLocation?.trim() ?? '';

    if (fullName.isEmpty ||
        university.isEmpty ||
        major.isEmpty ||
        location.isEmpty) {
      debugPrint('❌ التحقق من البيانات المطلوبة فشل:');
      debugPrint(
          '   - fullName: ${fullName.isEmpty ? "❌ فارغ" : "✅ $fullName"}');
      debugPrint(
          '   - university: ${university.isEmpty ? "❌ فارغ" : "✅ $university"}');
      debugPrint('   - major: ${major.isEmpty ? "❌ فارغ" : "✅ $major"}');
      debugPrint(
          '   - location: ${location.isEmpty ? "❌ فارغ" : "✅ $location"}');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              AppLocalizations.translate('required_fields_missing', _language)),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    // التحقق من صحة النموذج
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.translate('invalid_data', _language)),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final cvData = <String, dynamic>{};

      // إضافة البيانات المطلوبة (يجب أن تكون موجودة لأننا تحققنا منها)
      cvData['fullName'] = fullName;
      cvData['university'] = university;
      cvData['major'] = major;
      cvData['location'] = location;

      debugPrint('📝 البيانات المراد حفظها:');
      debugPrint('📝 fullName: ${cvData['fullName']}');
      debugPrint('📝 university: ${cvData['university']}');
      debugPrint('📝 major: ${cvData['major']}');
      debugPrint('📝 location: ${cvData['location']}');

      // إضافة البيانات الاختيارية
      if (_birthDateController.text.isNotEmpty) {
        final dateText = _birthDateController.text;
        if (dateText.contains('/')) {
          final parts = dateText.split('/');
          if (parts.length == 3) {
            cvData['birthDate'] =
                '${parts[2]}-${parts[1].padLeft(2, '0')}-${parts[0].padLeft(2, '0')}';
          } else {
            cvData['birthDate'] = dateText;
          }
        } else {
          cvData['birthDate'] = dateText;
        }
      }
      if (_phoneController.text.trim().isNotEmpty) {
        cvData['phone'] = _phoneController.text.trim();
      }
      if (_bioController.text.trim().isNotEmpty) {
        cvData['bio'] = _bioController.text.trim();
      }

      final user = UserModel(
        email: _emailController.text.trim().isNotEmpty
            ? _emailController.text.trim()
            : null,
        username: _usernameController.text.trim().isNotEmpty
            ? _usernameController.text.trim()
            : null,
        password: '',
        userType: 'employee',
        cvData: cvData, // دائماً سيكون له بيانات لأننا أضفنا المطلوب
        profileImageUrl: _profileImageUrlController.text.trim().isNotEmpty
            ? _profileImageUrlController.text.trim()
            : null,
        isAdminCreated:
            true, // جميع الملفات التي تنشأ من لوحة الإدارة هي ملفات إدارية
      );

      debugPrint('📤 بدء إنشاء الموظف...');
      debugPrint('📤 البيانات المرسلة:');
      debugPrint('   - email: ${user.email ?? "null"}');
      debugPrint('   - username: ${user.username ?? "null"}');
      debugPrint('   - cvData keys: ${user.cvData?.keys.toList() ?? "null"}');
      debugPrint('   - fullName: ${user.cvData?['fullName'] ?? "null"}');
      debugPrint('   - university: ${user.cvData?['university'] ?? "null"}');
      debugPrint('   - major: ${user.cvData?['major'] ?? "null"}');
      debugPrint('   - location: ${user.cvData?['location'] ?? "null"}');

      final success = await AdminService.createUserWithoutAuth(user);

      if (mounted) {
        setState(() => _isLoading = false);

        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.translate(
                  'employee_added_success', _language)),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
          Navigator.pop(context);
        } else {
          // رسالة خطأ واضحة
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  AppLocalizations.translate('add_employee_failed', _language)),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 6),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        String errorMessage = '❌ فشل إضافة الموظف';

        final errorString = e.toString().toLowerCase();
        debugPrint('🔍 تحليل الخطأ: $errorString');

        if (errorString.contains('401') ||
            errorString.contains('unauthorized') ||
            errorString.contains('admin_unauthorized')) {
          errorMessage =
              '❌ صلاحية الأدمن غير مفعّلة. سجّل دخول الأدمن وتأكد أن سيرفر الأدمن شغال.';
        } else if (errorString.contains('admin_token_secret') ||
            errorString.contains('admin_password') ||
            errorString.contains('supabase_service_role_key')) {
          errorMessage =
              '❌ إعدادات سيرفر الأدمن ناقصة. تأكد من ملف `server/.env` ثم أعد تشغيل السيرفر.';
        } else if (errorString.contains('username') &&
            (errorString.contains('already') ||
                errorString.contains('مستخدم') ||
                errorString.contains('duplicate'))) {
          errorMessage = '❌ اسم المستخدم مستخدم بالفعل';
        } else if (errorString.contains('email') &&
            (errorString.contains('already') ||
                errorString.contains('مستخدم') ||
                errorString.contains('duplicate'))) {
          errorMessage = '❌ البريد الإلكتروني مستخدم بالفعل';
        } else if (errorString.contains('cv_data') ||
            errorString.contains('cv data') ||
            errorString.contains('sيرة')) {
          errorMessage =
              '❌ يجب إدخال البيانات المطلوبة على الأقل (الاسم الكامل، الجامعة، التخصص، المكان)';
        } else if (errorString.contains('constraint') ||
            errorString.contains('unique') ||
            errorString.contains('duplicate')) {
          errorMessage = '❌ البيانات المدخلة مستخدمة بالفعل. جرب قيماً أخرى';
        } else if (errorString.contains('uuid') ||
            errorString.contains('invalid input') ||
            errorString.contains('invalid uuid')) {
          errorMessage = '❌ خطأ في إنشاء المعرف. حاول مرة أخرى';
        } else if (errorString.contains('foreign key') ||
            errorString.contains('violates foreign key')) {
          errorMessage = '❌ خطأ في قاعدة البيانات. تحقق من الإعدادات';
        } else {
          // عرض رسالة الخطأ الكاملة للمساعدة في التشخيص
          final fullError = e.toString();
          errorMessage =
              '❌ خطأ في إضافة الموظف\n${fullError.length > 150 ? "${fullError.substring(0, 150)}..." : fullError}';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 7),
          ),
        );
      }
    }
  }
}
