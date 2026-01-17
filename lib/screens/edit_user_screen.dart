import 'package:flutter/material.dart';
import '../services/admin_service.dart';
import '../models/user_model.dart';
import '../utils/app_theme.dart';
import '../utils/universities_data.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';

class EditUserScreen extends StatefulWidget {
  final UserModel user;

  const EditUserScreen({super.key, required this.user});

  @override
  State<EditUserScreen> createState() => _EditUserScreenState();
}

class _EditUserScreenState extends State<EditUserScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _usernameController;
  late TextEditingController _emailController;
  late TextEditingController _fullNameController;
  late TextEditingController _birthDateController;
  late TextEditingController _phoneController;
  late TextEditingController _bioController;
  late TextEditingController _profileImageUrlController;
  late TextEditingController _companyImageUrlController;
  late TextEditingController _companyDescriptionController;

  bool _isLoading = false;
  String? _selectedLocation;
  String? _selectedUniversity;
  String? _selectedMajor;
  String _language = 'ar';
  late SettingsService _settingsService;

  // دالة لاختيار تاريخ الميلاد
  Future<void> _selectBirthDate() async {
    DateTime? initialDate;
    if (_birthDateController.text.isNotEmpty) {
      try {
        // محاولة تحليل التاريخ الموجود
        final parts = _birthDateController.text.split('/');
        if (parts.length == 3) {
          initialDate = DateTime(
            int.parse(parts[2]),
            int.parse(parts[1]),
            int.parse(parts[0]),
          );
        }
      } catch (e) {
        // إذا فشل التحليل، استخدم تاريخ افتراضي
        initialDate = DateTime.now().subtract(const Duration(days: 365 * 25));
      }
    } else {
      initialDate = DateTime.now().subtract(const Duration(days: 365 * 25));
    }

    final date = await showDatePicker(
      context: context,
      initialDate: initialDate ??
          DateTime.now().subtract(const Duration(days: 365 * 25)),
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
  void initState() {
    super.initState();
    _settingsService = SettingsService();
    _settingsService.addListener(_onLanguageChanged);
    _loadLanguage();

    final cvData = widget.user.cvData ?? {};

    _usernameController = TextEditingController(text: widget.user.username);
    _emailController = TextEditingController(text: widget.user.email);
    _fullNameController = TextEditingController(text: cvData['fullName'] ?? '');

    // تحويل تاريخ الميلاد من YYYY-MM-DD إلى DD/MM/YYYY إذا لزم الأمر
    String birthDateText = cvData['birthDate'] ?? '';
    if (birthDateText.isNotEmpty && birthDateText.contains('-')) {
      final parts = birthDateText.split('-');
      if (parts.length == 3) {
        birthDateText = '${parts[2]}/${parts[1]}/${parts[0]}';
      }
    }
    _birthDateController = TextEditingController(text: birthDateText);

    _phoneController = TextEditingController(text: cvData['phone'] ?? '');
    _bioController = TextEditingController(text: cvData['bio'] ?? '');
    _profileImageUrlController =
        TextEditingController(text: widget.user.profileImageUrl ?? '');
    _companyImageUrlController =
        TextEditingController(text: widget.user.companyImageUrl ?? '');
    _companyDescriptionController =
        TextEditingController(text: widget.user.companyDescription ?? '');

    _selectedLocation = cvData['location'];
    _selectedUniversity = cvData['university'];
    _selectedMajor = cvData['major'];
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
    _companyImageUrlController.dispose();
    _companyDescriptionController.dispose();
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
          title: Text(AppLocalizations.translate('edit_user_data', _language)),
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
              tooltip: AppLocalizations.translate('exit', _language),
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
                            labelText:
                                '${AppLocalizations.translate('username', _language)} *',
                            prefixIcon: Icons.person,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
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
                                '${AppLocalizations.translate('email', _language)} *',
                            prefixIcon: Icons.email,
                          ),
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppLocalizations.translate(
                                  'email_required', _language);
                            }
                            if (!value.contains('@')) {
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

                // البيانات الشخصية (للموظفين)
                if (widget.user.userType == 'employee') ...[
                  Card(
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
                              labelText: AppLocalizations.translate(
                                  'full_name', _language),
                              prefixIcon: Icons.badge,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _birthDateController,
                            decoration: AppTheme.inputDecorationWith(
                              labelText: AppLocalizations.translate(
                                  'birth_date', _language),
                              prefixIcon: Icons.calendar_today,
                              hintText: AppLocalizations.translate(
                                  'click_to_select_date', _language),
                            ),
                            readOnly: true,
                            onTap: _selectBirthDate,
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            key: ValueKey(
                                'location_${_selectedLocation}_$_language'),
                            initialValue: _selectedLocation,
                            selectedItemBuilder: (context) {
                              return UniversitiesData.getCities(_language)
                                  .map((city) => Text(city))
                                  .toList();
                            },
                            decoration: AppTheme.inputDecoration.copyWith(
                              labelText: AppLocalizations.translate(
                                  'location', _language),
                              prefixIcon: const Icon(Icons.location_on,
                                  color: AppTheme.primaryPurple),
                            ),
                            hint: Text(AppLocalizations.translate(
                                'select_city', _language)),
                            items: UniversitiesData.getCities(_language)
                                .map((city) {
                              final arabicCity = _language == 'ar'
                                  ? city
                                  : UniversitiesData.translateCity(
                                          city, 'ar') ??
                                      city;
                              return DropdownMenuItem(
                                value: arabicCity,
                                child: Text(city),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedLocation = value;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // التعليم
                  Card(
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
                            selectedItemBuilder: (context) {
                              return UniversitiesData.getUniversities(_language)
                                  .map((university) => Text(university))
                                  .toList();
                            },
                            decoration: AppTheme.inputDecorationWith(
                              labelText: AppLocalizations.translate(
                                  'university', _language),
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
                                child: Text(university),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedUniversity = value;
                                _selectedMajor =
                                    null; // إعادة تعيين التخصص عند تغيير الجامعة
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          if (_selectedUniversity != null)
                            DropdownButtonFormField<String>(
                              key: ValueKey(
                                  'major_${_selectedUniversity}_${_selectedMajor}_$_language'),
                              initialValue: _selectedMajor,
                              selectedItemBuilder: (context) {
                                return UniversitiesData.getMajorsForUniversity(
                                        _selectedUniversity!, _language)
                                    .map((major) => Text(major))
                                    .toList();
                              },
                              decoration: AppTheme.inputDecorationWith(
                                labelText: AppLocalizations.translate(
                                    'major', _language),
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
                                  child: Text(major),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  _selectedMajor = value;
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // معلومات التواصل
                  Card(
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
                              labelText: AppLocalizations.translate(
                                  'phone', _language),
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
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSectionTitle(AppLocalizations.translate(
                              'bio_title', _language)),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _bioController,
                            decoration: AppTheme.inputDecorationWith(
                              labelText: AppLocalizations.translate(
                                  'bio_about_employee', _language),
                              prefixIcon: Icons.description,
                            ),
                            maxLines: 4,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // بيانات الشركة
                if (widget.user.userType == 'company') ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSectionTitle(AppLocalizations.translate(
                              'company_data', _language)),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _companyImageUrlController,
                            decoration: AppTheme.inputDecorationWith(
                              labelText: AppLocalizations.translate(
                                  'company_image_url', _language),
                              prefixIcon: Icons.image,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _companyDescriptionController,
                            decoration: AppTheme.inputDecorationWith(
                              labelText: AppLocalizations.translate(
                                  'company_description_label', _language),
                              prefixIcon: Icons.description,
                            ),
                            maxLines: 4,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                // زر الحفظ
                ElevatedButton(
                  onPressed: _isLoading ? null : _updateUser,
                  style: AppTheme.purpleButtonStyle,
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          AppLocalizations.translate('save_changes', _language),
                          style: const TextStyle(fontSize: 18),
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

  Future<void> _updateUser() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final updateData = <String, dynamic>{
        'email': _emailController.text,
        'username': _usernameController.text,
      };

      if (widget.user.userType == 'employee') {
        // بناء بيانات السيرة الذاتية
        final cvData = <String, dynamic>{};

        if (_fullNameController.text.isNotEmpty) {
          cvData['fullName'] = _fullNameController.text;
        }
        if (_birthDateController.text.isNotEmpty) {
          // تحويل التاريخ من DD/MM/YYYY إلى YYYY-MM-DD إذا لزم الأمر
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
        if (_selectedLocation != null) {
          cvData['location'] = _selectedLocation;
        }
        if (_selectedUniversity != null) {
          cvData['university'] = _selectedUniversity;
        }
        if (_selectedMajor != null) {
          cvData['major'] = _selectedMajor;
        }
        if (_phoneController.text.isNotEmpty) {
          cvData['phone'] = _phoneController.text;
        }
        if (_bioController.text.isNotEmpty) {
          cvData['bio'] = _bioController.text;
        }

        updateData['cv_data'] = cvData;
        updateData['profile_image_url'] =
            _profileImageUrlController.text.isNotEmpty
                ? _profileImageUrlController.text
                : null;
      } else {
        updateData['company_image_url'] =
            _companyImageUrlController.text.isNotEmpty
                ? _companyImageUrlController.text
                : null;
        updateData['company_description'] =
            _companyDescriptionController.text.isNotEmpty
                ? _companyDescriptionController.text
                : null;
      }

      if (widget.user.username == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  AppLocalizations.translate('cannot_update_user', _language)),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final success = await AdminService.updateUser(
        username: widget.user.username!,
        data: updateData,
      );

      if (mounted) {
        setState(() => _isLoading = false);

        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.translate(
                  'data_updated_success', _language)),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text(AppLocalizations.translate('update_failed', _language)),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '${AppLocalizations.translate('error_occurred', _language)}: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
