import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/user_service.dart';
import '../services/popularity_service.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../utils/universities_data.dart';
import '../widgets/full_screen_image_viewer.dart';
import 'cv_detail_screen.dart';
import 'payment_screen.dart';
import 'chat_screen.dart';

class CVListScreen extends StatefulWidget {
  final UserModel user;

  const CVListScreen({super.key, required this.user});

  @override
  State<CVListScreen> createState() => _CVListScreenState();
}

class _CVListScreenState extends State<CVListScreen>
    with SingleTickerProviderStateMixin {
  List<UserModel> _employees = [];
  List<UserModel> _filteredEmployees = [];
  List<UserModel> _favoriteEmployees = [];
  bool _isLoading = true;
  late TabController _tabController;
  String _language = 'ar';
  final Map<String, int> _popularityByUsername = {};
  late UserModel _currentUser;

  String? _selectedUniversity;
  String? _selectedMajor;
  String? _selectedLocation;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {});
    });
    _loadEmployees();
    _loadLanguage();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    setState(() => _language = language);
  }

  Future<void> _loadEmployees() async {
    setState(() => _isLoading = true);

    final employees = await UserService.getAllEmployeesWithCV();
    final fetchedCurrentUser = await UserService.getCurrentUser();
    final currentUser = fetchedCurrentUser ?? widget.user;

    // إزالة المستخدم الحالي من القائمة (فقط إذا كان موظف)
    final filteredEmployees = widget.user.userType == 'employee'
        ? employees
            .where((emp) => emp.username != widget.user.username)
            .toList()
        : employees;

    setState(() {
      _employees = filteredEmployees;
      _filteredEmployees = filteredEmployees;
      _currentUser = currentUser;
      _favoriteEmployees = filteredEmployees
          .where((emp) =>
              emp.username != null &&
              currentUser.favoriteCVs.contains(emp.username))
          .toList();
      _isLoading = false;
    });
    // Fast path: use stored popularity_score in cv_data if available.
    _popularityByUsername.clear();
    final missing = <String>[];
    final refreshAll = <String>[];
    for (final e in filteredEmployees) {
      final uname = e.username?.toString() ?? '';
      if (uname.trim().isEmpty) continue;
      final raw = e.cvData?['popularity_score'];
      final stored =
          raw is num ? raw.toInt() : int.tryParse(raw?.toString() ?? '');
      if (stored != null) {
        _popularityByUsername[uname] = stored < 0 ? 0 : stored;
        refreshAll.add(uname);
      } else {
        _popularityByUsername[uname] = 0;
        missing.add(uname);
        refreshAll.add(uname);
      }
    }
    if (mounted) {
      setState(() {
        _employees.sort((a, b) {
          final au = a.username?.toString() ?? '';
          final bu = b.username?.toString() ?? '';
          final ap = _popularityByUsername[au] ?? 0;
          final bp = _popularityByUsername[bu] ?? 0;
          return bp.compareTo(ap);
        });
        _filteredEmployees.sort((a, b) {
          final au = a.username?.toString() ?? '';
          final bu = b.username?.toString() ?? '';
          final ap = _popularityByUsername[au] ?? 0;
          final bp = _popularityByUsername[bu] ?? 0;
          return bp.compareTo(ap);
        });
        _favoriteEmployees.sort((a, b) {
          final au = a.username?.toString() ?? '';
          final bu = b.username?.toString() ?? '';
          final ap = _popularityByUsername[au] ?? 0;
          final bp = _popularityByUsername[bu] ?? 0;
          return bp.compareTo(ap);
        });
      });
    }
    _applyFilters();

    // Background: ensure popularity numbers are "real":
    // - fill missing
    // - refresh stored values too (PopularityService is cached + de-duped)
    // ignore: unawaited_futures
    Future(() async {
      for (final uname in refreshAll) {
        final p = await PopularityService.getPopularityForUsername(uname);
        _popularityByUsername[uname] = p < 0 ? 0 : p;
      }
      if (!mounted) return;
      setState(() {
        _employees.sort((a, b) {
          final au = a.username?.toString() ?? '';
          final bu = b.username?.toString() ?? '';
          final ap = _popularityByUsername[au] ?? 0;
          final bp = _popularityByUsername[bu] ?? 0;
          return bp.compareTo(ap);
        });
        _filteredEmployees.sort((a, b) {
          final au = a.username?.toString() ?? '';
          final bu = b.username?.toString() ?? '';
          final ap = _popularityByUsername[au] ?? 0;
          final bp = _popularityByUsername[bu] ?? 0;
          return bp.compareTo(ap);
        });
        _favoriteEmployees.sort((a, b) {
          final au = a.username?.toString() ?? '';
          final bu = b.username?.toString() ?? '';
          final ap = _popularityByUsername[au] ?? 0;
          final bp = _popularityByUsername[bu] ?? 0;
          return bp.compareTo(ap);
        });
      });
    });
  }

  void _applyFilters() {
    setState(() {
      _filteredEmployees = _employees.where((employee) {
        final cvData = employee.cvData;
        if (cvData == null) return false;

        final university = cvData['university']?.toString() ?? '';
        final major = cvData['major']?.toString() ?? '';
        final location = cvData['location']?.toString() ?? '';

        final matchesUniversity =
            _selectedUniversity == null || university == _selectedUniversity;
        final matchesMajor = _selectedMajor == null || major == _selectedMajor;
        final matchesLocation =
            _selectedLocation == null || location == _selectedLocation;

        return matchesUniversity && matchesMajor && matchesLocation;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: Column(
        children: [
          // TabBar مباشرة بدون AppBar
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFF5596FF), // #5596FF - اليسار (All CVs)
                  Color(0xFF448AFF), // #448AFF - اليمين (Favorites)
                ],
              ),
            ),
            child: Column(
              children: [
                // العنوان وأيقونة الدفع
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    textDirection:
                        TextDirection.ltr, // keep payment icon on left
                    children: [
                      (!_currentUser.hasPaid)
                          ? IconButton(
                              onPressed: () async {
                                final result = await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        PaymentScreen(company: _currentUser),
                                  ),
                                );
                                if (result == true) {
                                  await _loadEmployees();
                                }
                              },
                              icon: Icon(Icons.payment_rounded,
                                  color: Colors.orange[700]),
                              iconSize: 24,
                              tooltip: AppLocalizations.translate(
                                  'payment_to_view_phones', _language),
                            )
                          : const SizedBox(width: 24),
                      Expanded(
                        child: Align(
                          alignment: _language == 'ar'
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Text(
                            AppLocalizations.translate('cvs', _language),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // TabBar
                TabBar(
                  controller: _tabController,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white70,
                  indicatorColor: Colors.white,
                  tabs: [
                    Tab(text: AppLocalizations.translate('all_cvs', _language)),
                    Tab(
                        text:
                            AppLocalizations.translate('favorites', _language)),
                  ],
                ),
              ],
            ),
          ),
          // TabBarView
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    children: [
                      Column(
                        children: [
                          _buildSearchBar(),
                          Expanded(
                            child: _buildCVList(_filteredEmployees),
                          ),
                        ],
                      ),
                      _buildCVList(_favoriteEmployees),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Flexible(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return DropdownButtonFormField<String>(
                  key: ValueKey(
                      'university_filter_${_selectedUniversity}_$_language'),
                  selectedItemBuilder: (context) {
                    List<Widget> items = [];
                    // العنصر الأول (All) - يعرض اسم القائمة إذا لم يتم الاختيار، أو "All" إذا تم اختيار All
                    items.add(
                      Text(
                        _selectedUniversity == null
                            ? AppLocalizations.translate(
                                'university', _language)
                            : AppLocalizations.translate('all', _language),
                        style:
                            const TextStyle(fontSize: 14, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                    // بقية العناصر (الجامعات)
                    items.addAll(
                      UniversitiesData.getUniversities(_language).map(
                        (university) => Text(
                          university,
                          style: const TextStyle(
                              fontSize: 14, color: Colors.white),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    );
                    return items;
                  },
                  initialValue: _selectedUniversity,
                  menuMaxHeight: 200,
                  borderRadius: BorderRadius.circular(12),
                  decoration: InputDecoration(
                    labelText:
                        AppLocalizations.translate('university', _language),
                    labelStyle:
                        const TextStyle(color: Colors.white, fontSize: 14),
                    prefixIcon: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10.0, vertical: 8.0),
                      child: Image.asset(
                        'assets/images/قبعة تخرج-01.png',
                        width: 10,
                        height: 10,
                        fit: BoxFit.contain,
                      ),
                    ),
                    filled: true,
                    fillColor: Colors.transparent,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: const TextStyle(fontSize: 14, color: Colors.white),
                  iconSize: 10,
                  iconEnabledColor: Colors.white,
                  dropdownColor: AppTheme.primaryColor,
                  isExpanded: true,
                  items: [
                    DropdownMenuItem<String>(
                      value: null,
                      child: Text(
                        AppLocalizations.translate('all', _language),
                        style:
                            const TextStyle(fontSize: 14, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ...UniversitiesData.getUniversities(_language).map(
                      (university) {
                        final arabicUniversity = _language == 'ar'
                            ? university
                            : UniversitiesData.translateUniversity(
                                    university, 'ar') ??
                                university;
                        return DropdownMenuItem<String>(
                          value: arabicUniversity, // نحفظ بالعربية للبحث
                          child: Text(
                            university, // نعرض حسب اللغة
                            style: const TextStyle(
                                fontSize: 14, color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        );
                      },
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedUniversity = value;
                      _selectedMajor = null;
                    });
                    _applyFilters();
                  },
                );
              },
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return DropdownButtonFormField<String>(
                  key: ValueKey(
                      'major_filter_${_selectedUniversity}_${_selectedMajor}_$_language'),
                  selectedItemBuilder: (context) {
                    List<Widget> items = [
                      Text(
                        _selectedMajor == null
                            ? AppLocalizations.translate('major', _language)
                            : AppLocalizations.translate('all', _language),
                        style:
                            const TextStyle(fontSize: 14, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ];
                    if (_selectedUniversity != null) {
                      items.addAll(
                        UniversitiesData.getMajorsForUniversity(
                                _selectedUniversity!, _language)
                            .map(
                          (major) => Text(
                            major,
                            style: const TextStyle(
                                fontSize: 14, color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      );
                    }
                    return items;
                  },
                  initialValue: _selectedMajor,
                  menuMaxHeight: 200,
                  borderRadius: BorderRadius.circular(12),
                  decoration: InputDecoration(
                    labelText: AppLocalizations.translate('major', _language),
                    labelStyle:
                        const TextStyle(color: Colors.white, fontSize: 14),
                    prefixIcon: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10.0, vertical: 8.0),
                      child: Image.asset(
                        'assets/images/شيء ما-01.png',
                        width: 10,
                        height: 10,
                        fit: BoxFit.contain,
                      ),
                    ),
                    filled: true,
                    fillColor: Colors.transparent,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: const TextStyle(fontSize: 14, color: Colors.white),
                  iconSize: 10,
                  iconEnabledColor: Colors.white,
                  dropdownColor: AppTheme.primaryColor,
                  isExpanded: true,
                  items: [
                    DropdownMenuItem<String>(
                      value: null,
                      child: Text(
                        AppLocalizations.translate('all', _language),
                        style:
                            const TextStyle(fontSize: 14, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (_selectedUniversity != null)
                      ...UniversitiesData.getMajorsForUniversity(
                              _selectedUniversity!, _language)
                          .map(
                        (major) {
                          final arabicMajor = _language == 'ar'
                              ? major
                              : UniversitiesData.translateMajor(major, 'ar') ??
                                  major;
                          return DropdownMenuItem<String>(
                            value: arabicMajor, // نحفظ بالعربية للبحث
                            child: Text(
                              major, // نعرض حسب اللغة
                              style: const TextStyle(
                                  fontSize: 14, color: Colors.white),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          );
                        },
                      ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedMajor = value;
                    });
                    _applyFilters();
                  },
                );
              },
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return DropdownButtonFormField<String>(
                  key: ValueKey(
                      'location_filter_${_selectedLocation}_$_language'),
                  selectedItemBuilder: (context) {
                    List<Widget> items = [];
                    // العنصر الأول (All) - يعرض اسم القائمة إذا لم يتم الاختيار، أو "All" إذا تم اختيار All
                    items.add(
                      Text(
                        _selectedLocation == null
                            ? AppLocalizations.translate('location', _language)
                            : AppLocalizations.translate('all', _language),
                        style:
                            const TextStyle(fontSize: 14, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                    // بقية العناصر (المدن)
                    items.addAll(
                      UniversitiesData.getCities(_language).map(
                        (city) => Text(
                          city,
                          style: const TextStyle(
                              fontSize: 14, color: Colors.white),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    );
                    return items;
                  },
                  initialValue: _selectedLocation,
                  menuMaxHeight: 200,
                  borderRadius: BorderRadius.circular(12),
                  decoration: InputDecoration(
                    labelText:
                        AppLocalizations.translate('location', _language),
                    labelStyle:
                        const TextStyle(color: Colors.white, fontSize: 14),
                    prefixIcon: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10.0, vertical: 8.0),
                      child: Image.asset(
                        'assets/images/لوكيشن-01.png',
                        width: 10,
                        height: 10,
                        fit: BoxFit.contain,
                      ),
                    ),
                    filled: true,
                    fillColor: Colors.transparent,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: const TextStyle(fontSize: 14, color: Colors.white),
                  iconSize: 10,
                  iconEnabledColor: Colors.white,
                  dropdownColor: AppTheme.primaryColor,
                  isExpanded: true,
                  items: [
                    DropdownMenuItem<String>(
                      value: null,
                      child: Text(
                        AppLocalizations.translate('all', _language),
                        style:
                            const TextStyle(fontSize: 14, color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ...UniversitiesData.getCities(_language).map(
                      (city) {
                        final arabicCity = _language == 'ar'
                            ? city
                            : UniversitiesData.translateCity(city, 'ar') ??
                                city;
                        return DropdownMenuItem<String>(
                          value: arabicCity, // نحفظ بالعربية للبحث
                          child: Text(
                            city, // نعرض حسب اللغة
                            style: const TextStyle(
                                fontSize: 14, color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        );
                      },
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedLocation = value;
                    });
                    _applyFilters();
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCVList(List<UserModel> employees) {
    if (employees.isEmpty) {
      return Center(
        child: Text(
          _tabController.index == 0
              ? AppLocalizations.translate('no_cvs_available', _language)
              : AppLocalizations.translate('no_favorite_cvs', _language),
          style: const TextStyle(fontSize: 18, color: Colors.grey),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadEmployees,
      child: ListView.builder(
        padding: const EdgeInsets.all(10),
        itemCount: employees.length,
        itemBuilder: (context, index) {
          final employee = employees[index];
          return _buildCVCard(employee);
        },
      ),
    );
  }

  Widget _buildCVCard(UserModel employee) {
    final cvData = employee.cvData;
    final uname = employee.username?.toString() ?? '';
    final popularity = _popularityByUsername[uname] ?? 0;

    // إخفاء السيرة الذاتية إذا لم يكن هناك بيانات
    if (cvData == null || cvData.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: AppTheme.cardDecoration,
      child: InkWell(
        onTap: () async {
          try {
            // التحقق من وجود cvData قبل فتح الصفحة
            if (employee.cvData == null || employee.cvData!.isEmpty) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        AppLocalizations.translate('cv_no_data', _language)),
                    backgroundColor: Colors.orange,
                    duration: const Duration(seconds: 3),
                  ),
                );
              }
              return;
            }

            // ملاحظة: تسجيل المشاهدة يتم داخل صفحة التفاصيل نفسها (CVDetailScreen)
            // حتى لا تُحسب مرتين (من القائمة ومن صفحة التفاصيل).

            // فتح صفحة التفاصيل (حتى بدون username للملفات الإدارية)
            if (mounted) {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CVDetailScreen(
                    employee: employee,
                    company: widget.user,
                  ),
                ),
              );
              // تحديث القائمة بعد العودة
              if (mounted) {
                await _loadEmployees();
              }
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                      '❌ خطأ في فتح السيرة الذاتية: ${e.toString().length > 100 ? "${e.toString().substring(0, 100)}..." : e.toString()}'),
                  backgroundColor: Colors.red,
                  duration: const Duration(seconds: 5),
                ),
              );
            }
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Popularity medal (moves with language)
            Positioned(
              top: -10,
              left: _language == 'ar' ? -10 : null,
              right: _language == 'ar' ? null : -10,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.98),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.08),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      popularity > 999 ? '999+' : '$popularity',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        color: Color(0xFF0F172A),
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Icon(
                      Icons.trending_up_rounded,
                      size: 14,
                      color: AppTheme.primaryColor,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(
                left: _language == 'ar' ? 80 : 16, // مساحة للأيقونات في RTL
                right: _language == 'ar' ? 16 : 80, // مساحة للأيقونات في LTR
                top: 16,
                bottom: 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // الصورة الشخصية
                      Stack(
                        children: [
                          GestureDetector(
                            onTap: employee.profileImageUrl != null &&
                                    employee.profileImageUrl!.isNotEmpty
                                ? () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            FullScreenImageViewer(
                                          imageUrl: employee.profileImageUrl!,
                                          imageProvider: NetworkImage(
                                              employee.profileImageUrl!),
                                        ),
                                      ),
                                    );
                                  }
                                : null,
                            child: CircleAvatar(
                              radius: 30,
                              backgroundColor: Colors.grey[300],
                              backgroundImage:
                                  employee.profileImageUrl != null &&
                                          employee.profileImageUrl!.isNotEmpty
                                      ? NetworkImage(employee.profileImageUrl!)
                                      : null,
                              child: employee.profileImageUrl == null ||
                                      employee.profileImageUrl!.isEmpty
                                  ? Text(
                                      ((cvData['fullName'] ??
                                                      employee.username ??
                                                      'U')
                                                  .toString()
                                                  .isNotEmpty
                                              ? (cvData['fullName'] ??
                                                      employee.username ??
                                                      'U')
                                                  .toString()
                                                  .substring(0, 1)
                                              : 'U')
                                          .toUpperCase(),
                                      style: const TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                          // أيقونة التمييز (موظف)
                          Positioned(
                            bottom: 0,
                            right: _language == 'ar' ? null : 0,
                            left: _language == 'ar' ? 0 : null,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryLight,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 2),
                              ),
                              child: const Icon(
                                Icons.person,
                                size: 10,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          // علامة ملف إداري (إذا كان ملف أنشأته الإدارة)
                          if (employee.isAdminCreated)
                            Positioned(
                              top: 0,
                              left: _language == 'ar' ? null : 0,
                              right: _language == 'ar' ? 0 : null,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.orange,
                                  shape: BoxShape.circle,
                                  border:
                                      Border.all(color: Colors.white, width: 2),
                                ),
                                child: const Icon(
                                  Icons.admin_panel_settings,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    cvData['fullName'] ??
                                        employee.username ??
                                        'موظف',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.trending_up_rounded,
                                    size: 16,
                                    color: AppTheme.primaryColor,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '${AppLocalizations.translate('popularity', _language)}: $popularity',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (cvData['bio'] != null &&
                                cvData['bio'].toString().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  cvData['bio'].toString(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // University and Major
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${AppLocalizations.translate('university', _language)}: ${cvData['university'] ?? ''}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${AppLocalizations.translate('major', _language)}: ${cvData['major'] ?? ''}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Phone number with lock icon (أو بدون قفل إذا كان الحساب دافع)
                  Builder(builder: (context) {
                    final isPaid = _currentUser.hasPaid;
                    final phone = (cvData['phone'] ?? '').toString();

                    return Row(
                      children: [
                        Icon(
                          isPaid ? Icons.phone : Icons.lock,
                          color: isPaid ? Colors.green : Colors.orange,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isPaid && phone.isNotEmpty
                                ? phone
                                : phone.isEmpty
                                    ? '******'
                                    : phone.length < 4
                                        ? '$phone******'
                                        : '${phone.substring(0, 4)}******',
                            style: TextStyle(
                              fontSize: 14,
                              color: isPaid ? Colors.green[700] : Colors.black,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
            // الأيقونات على الجانب (الشات، القلب، المشاهدات)
            Positioned(
              top: 16,
              right: _language == 'ar' ? null : 16,
              left: _language == 'ar' ? 16 : null,
              child: Builder(
                builder: (context) {
                  final currentUser = _currentUser;

                  // إظهار الأيقونات للشركات والموظفين
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // أيقونة الشات (فقط للشركات)
                      if (currentUser.userType == 'company' &&
                          employee.username != null)
                        IconButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ChatScreen(
                                  currentUser: currentUser,
                                  otherUser: employee,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.chat,
                            color: AppTheme.primaryPurple,
                          ),
                          iconSize: 24,
                          tooltip: AppLocalizations.translate(
                              'start_chat', _language),
                        ),

                      // أيقونة المفضلة (قلب) - للجميع (بدون FutureBuilder)
                      if (employee.username != null &&
                          currentUser.username != null)
                        Builder(builder: (context) {
                          final isFavorite = currentUser.favoriteCVs
                              .contains(employee.username);
                          return IconButton(
                            onPressed: () async {
                              await UserService.toggleFavoriteCV(
                                employee.username!,
                                currentUser.username!,
                              );
                              if (!mounted) return;
                              await _loadEmployees();
                            },
                            icon: Icon(
                              isFavorite
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: isFavorite ? Colors.red : Colors.grey,
                            ),
                            iconSize: 24,
                            tooltip: isFavorite
                                ? AppLocalizations.translate(
                                    'remove_from_favorites', _language)
                                : AppLocalizations.translate(
                                    'add_to_favorites', _language),
                          );
                        }),

                      // أيقونة المشاهدات (عين) - للجميع (بدون FutureBuilder)
                      if (employee.username != null &&
                          currentUser.username != null)
                        Builder(builder: (context) {
                          final isViewed =
                              employee.viewedBy.contains(currentUser.username);
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_language == 'ar') ...[
                                    Text(
                                      '${employee.viewsCount}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: isViewed
                                            ? AppTheme.primaryPurple
                                            : Colors.grey,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: null, // فقط للعرض
                                      icon: Icon(
                                        Icons.visibility,
                                        color: isViewed
                                            ? AppTheme.primaryPurple
                                            : Colors.grey,
                                        size: 24,
                                      ),
                                      tooltip: AppLocalizations.translate(
                                          'views', _language),
                                    ),
                                  ] else ...[
                                    IconButton(
                                      onPressed: null, // فقط للعرض
                                      icon: Icon(
                                        Icons.visibility,
                                        color: isViewed
                                            ? AppTheme.primaryPurple
                                            : Colors.grey,
                                        size: 24,
                                      ),
                                      tooltip: AppLocalizations.translate(
                                          'views', _language),
                                    ),
                                    Text(
                                      '${employee.viewsCount}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: isViewed
                                            ? AppTheme.primaryPurple
                                            : Colors.grey,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (employee.isAdminCreated)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.orange.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: Colors.orange, width: 1),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.verified,
                                          size: 10,
                                          color: Colors.orange,
                                        ),
                                        const SizedBox(width: 2),
                                        Text(
                                          'إداري',
                                          style: TextStyle(
                                            fontSize: 9,
                                            color: Colors.orange[800],
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          );
                        })
                      else
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_language == 'ar') ...[
                                  Text(
                                    '${employee.viewsCount}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.visibility,
                                    color: Colors.grey,
                                    size: 20,
                                  ),
                                ] else ...[
                                  const Icon(
                                    Icons.visibility,
                                    color: Colors.grey,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${employee.viewsCount}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (employee.isAdminCreated)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: Colors.orange, width: 1),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.verified,
                                        size: 10,
                                        color: Colors.orange,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        'إداري',
                                        style: TextStyle(
                                          fontSize: 9,
                                          color: Colors.orange[800],
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
