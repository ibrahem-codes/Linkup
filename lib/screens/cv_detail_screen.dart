import 'package:flutter/material.dart';
import 'dart:io';
import '../models/user_model.dart';
import '../models/post_model.dart';
import '../services/user_service.dart';
import '../services/post_service.dart';
import '../services/settings_service.dart';
import '../services/popularity_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../widgets/full_screen_image_viewer.dart';
import '../widgets/bot_icon.dart';
import 'payment_screen.dart';
import 'team_screen.dart';
import 'company_profile_screen.dart';
import 'chatbot_screen.dart';

class CVDetailScreen extends StatefulWidget {
  final UserModel employee;
  final UserModel company;

  const CVDetailScreen({
    super.key,
    required this.employee,
    required this.company,
  });

  @override
  State<CVDetailScreen> createState() => _CVDetailScreenState();
}

class _CVDetailScreenState extends State<CVDetailScreen>
    with SingleTickerProviderStateMixin {
  bool _isFavorite = false;
  bool _isViewed = false;
  bool _hasPaid = false;
  String _language = 'ar';
  int _viewsCount = 0;
  int _popularityScore = 0;
  List<PostModel> _employeePosts = [];
  late TabController _tabController;
  final Map<String, bool> _showAllComments =
      {}; // لتتبع أي منشور يعرض جميع التعليقات
  final Map<String, bool> _showComments = {}; // لتتبع أي منشور يعرض التعليقات
  final Map<String, bool> _showFullPost = {}; // لتتبع أي منشور يعرض النص الكامل

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _viewsCount = widget.employee.viewsCount;
    _loadPopularity();
    _loadLanguage();
    _markAsViewed();
    _loadEmployeePosts();
    _loadStatus();
  }

  Future<void> _loadPopularity() async {
    // Fast path: stored popularity_score in cv_data
    final raw = widget.employee.cvData?['popularity_score'];
    final stored =
        raw is num ? raw.toInt() : int.tryParse(raw?.toString() ?? '');
    if (mounted) {
      setState(() => _popularityScore = (stored ?? 0) < 0 ? 0 : (stored ?? 0));
    }

    // Fallback: compute from DB (expensive) if we have username
    final uname = widget.employee.username?.toString() ?? '';
    if (uname.trim().isEmpty) return;
    final computed = await PopularityService.getPopularityForUsername(uname);
    if (!mounted) return;
    setState(() => _popularityScore = computed);
  }

  Future<void> _loadEmployeePosts() async {
    try {
      if (widget.employee.username == null) {
        setState(() {
          _employeePosts = [];
        });
        return;
      }
      final posts =
          await PostService.getPostsByUsername(widget.employee.username!);
      if (mounted) {
        setState(() {
          _employeePosts = posts;
        });
      }
    } catch (e) {
      debugPrint('Error loading employee posts: $e');
    }
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() => _language = language);
    }
  }

  Future<void> _loadStatus() async {
    final currentUser = await UserService.getCurrentUser();
    // للملفات الإدارية بدون username، لا نحتاج لتحميل الحالة
    if (currentUser == null) return;
    if (widget.employee.username == null || currentUser.username == null) {
      // للملفات الإدارية بدون username، تعيين الحالة الافتراضية
      if (mounted) {
        setState(() {
          _isFavorite = false;
          _isViewed = false;
          _hasPaid = currentUser.hasPaid;
          _viewsCount = widget.employee.viewsCount;
        });
      }
      return;
    }

    final favorite = await UserService.isCVFavorite(
      widget.employee.username!,
      currentUser.username!,
    );
    final viewed = await UserService.isCVViewed(
      widget.employee.username!,
      currentUser.username!,
    );

    // تحديث بيانات الموظف للحصول على viewsCount المحدث
    final updatedEmployee =
        await UserService.getUserByUsername(widget.employee.username!);

    if (mounted) {
      setState(() {
        _isFavorite = favorite;
        _isViewed = viewed;
        _hasPaid = currentUser.hasPaid;
        if (updatedEmployee != null) {
          _viewsCount = updatedEmployee.viewsCount;
        } else {
          _viewsCount = widget.employee.viewsCount;
        }
      });
    }
  }

  Future<void> _markAsViewed() async {
    final currentUser = await UserService.getCurrentUser();
    // السماح بفتح السيرة الذاتية حتى بدون username للملفات الإدارية
    // لكن تسجيل المشاهدة يتطلب username
    if (currentUser != null &&
        widget.employee.username != null &&
        currentUser.username != null &&
        currentUser.username != widget.employee.username) {
      // السماح لجميع المستخدمين (شركات وموظفين) بمشاهدة السيرة الذاتية
      // لكن ليس للموظف نفسه أن يشاهد سيرته الذاتية
      try {
        final updatedCount = await UserService.markProfileAsViewed(
          targetUsername: widget.employee.username!,
          viewerUsername: currentUser.username!,
        );

        // انتظار قليل للتأكد من تحديث قاعدة البيانات
        await Future.delayed(const Duration(milliseconds: 300));

        if (mounted) {
          setState(() {
            _isViewed = true;
            if (updatedCount != null) {
              _viewsCount = updatedCount;
            }
          });
        }
      } catch (e) {
        debugPrint('Error in _markAsViewed: $e');
      }

      await _loadStatus();
    } else if (widget.employee.isAdminCreated &&
        widget.employee.username == null) {
      // للملفات الإدارية بدون username، لا نستطيع تسجيل المشاهدة
      // لكن نستطيع عرض السيرة الذاتية
      debugPrint('⚠️ ملف إداري بدون username - لا يمكن تسجيل المشاهدة');
    }
  }

  Future<void> _toggleFavorite() async {
    final currentUser = await UserService.getCurrentUser();
    // الملفات الإدارية بدون username لا يمكن إضافتها للمفضلة
    if (currentUser == null ||
        widget.employee.username == null ||
        currentUser.username == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.employee.isAdminCreated
                  ? 'الملفات الإدارية لا يمكن إضافتها للمفضلة'
                  : 'لا يمكن إضافة السيرة الذاتية للمفضلة',
            ),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    // السماح للموظفين أيضاً بإضافة السير الذاتية للمفضلة
    final wasFavorite = _isFavorite;

    // تنفيذ التبديل
    final result = await UserService.toggleFavoriteCV(
      widget.employee.username!,
      currentUser.username!,
    );

    // إعادة تحميل الحالة
    await _loadStatus();

    // إظهار رسالة تأكيد
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result
                ? AppLocalizations.translate('added_to_favorites', _language)
                : AppLocalizations.translate(
                    'removed_from_favorites', _language),
          ),
          backgroundColor: result ? Colors.green : Colors.orange,
          duration: const Duration(seconds: 2),
        ),
      );
    }

    // إرجاع نتيجة عند إزالة المفضلة
    if (wasFavorite && !_isFavorite && mounted) {
      Navigator.pop(context, 'removed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cvData = widget.employee.cvData;
    if (cvData == null || cvData.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.translate('cv', _language)),
          backgroundColor: AppTheme.primaryPurple,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.description_outlined,
                    size: 64, color: Colors.grey[400]),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.translate('no_cv', _language),
                  style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                  textAlign: TextAlign.center,
                ),
                if (widget.employee.isAdminCreated) ...[
                  const SizedBox(height: 8),
                  Text(
                    'هذا ملف إداري بدون بيانات سيرة ذاتية',
                    style: TextStyle(fontSize: 14, color: Colors.orange[700]),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(cvData['fullName'] ??
              widget.employee.username ??
              AppLocalizations.translate('cv', _language)),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.group),
              onPressed: () {
                showDialog(
                  context: context,
                  barrierColor: Colors.transparent,
                  builder: (context) => const TeamScreen(),
                );
              },
              tooltip: AppLocalizations.translate('team', _language),
            ),
            // زر المفضلة (القلب) - للجميع (الشركات والموظفين) إذا كان هناك username
            if (widget.employee.username != null)
              IconButton(
                icon: Icon(
                  _isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: _isFavorite ? Colors.red : Colors.white,
                ),
                onPressed: _toggleFavorite,
                tooltip: _isFavorite
                    ? AppLocalizations.translate(
                        'remove_from_favorites', _language)
                    : AppLocalizations.translate('add_to_favorites', _language),
              ),
            // أيقونة المشاهدات (عين) مع عدد المشاهدات
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_language == 'ar') ...[
                  Text(
                    '$_viewsCount',
                    style: TextStyle(
                      fontSize: 14,
                      color: _isViewed ? Colors.yellow : Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.visibility,
                    color: _isViewed ? Colors.yellow : Colors.white,
                    size: 24,
                  ),
                ] else ...[
                  Icon(
                    Icons.visibility,
                    color: _isViewed ? Colors.yellow : Colors.white,
                    size: 24,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$_viewsCount',
                    style: TextStyle(
                      fontSize: 14,
                      color: _isViewed ? Colors.yellow : Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            // Profile Card
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              decoration: AppTheme.cardDecoration,
              child: Stack(
                children: [
                  // Popularity badge (inside CV)
                  Positioned(
                    top: 0,
                    left: _language == 'ar' ? 0 : null,
                    right: _language == 'ar' ? null : 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.98),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.06),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.10),
                            blurRadius: 16,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$_popularityScore',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.trending_up_rounded,
                            size: 16,
                            color: AppTheme.primaryColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Column(
                    children: [
                      // علامة تمت المعاينة
                      if (_isViewed)
                        Container(
                          margin: const EdgeInsets.only(bottom: 15),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.green[100],
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.green),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle,
                                  color: Colors.green[700], size: 20),
                              const SizedBox(width: 5),
                              Text(
                                AppLocalizations.translate('viewed', _language),
                                style: TextStyle(
                                  color: Colors.green[700],
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      // ملاحظة للملفات الإدارية
                      if (widget.employee.isAdminCreated)
                        Container(
                          margin: const EdgeInsets.only(bottom: 15),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.orange[50],
                            borderRadius: BorderRadius.circular(12),
                            border:
                                Border.all(color: Colors.orange, width: 1.5),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline,
                                  color: Colors.orange[800], size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  AppLocalizations.translate(
                                      'admin_file_note', _language),
                                  style: TextStyle(
                                    color: Colors.orange[900],
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Row(
                        children: [
                          // الصورة الشخصية
                          Stack(
                            children: [
                              GestureDetector(
                                onTap: widget.employee.profileImageUrl !=
                                            null &&
                                        widget.employee.profileImageUrl!
                                            .isNotEmpty
                                    ? () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                FullScreenImageViewer(
                                              imageUrl: widget
                                                  .employee.profileImageUrl!,
                                              imageProvider: NetworkImage(widget
                                                  .employee.profileImageUrl!),
                                            ),
                                          ),
                                        );
                                      }
                                    : null,
                                child: CircleAvatar(
                                  radius: 40,
                                  backgroundColor: Colors.grey[300],
                                  backgroundImage:
                                      widget.employee.profileImageUrl != null &&
                                              widget.employee.profileImageUrl!
                                                  .isNotEmpty
                                          ? NetworkImage(
                                              widget.employee.profileImageUrl!)
                                          : null,
                                  child:
                                      widget.employee.profileImageUrl == null ||
                                              widget.employee.profileImageUrl!
                                                  .isEmpty
                                          ? const Icon(Icons.person, size: 40)
                                          : null,
                                ),
                              ),
                              // أيقونة التمييز (موظف)
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryGreen,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 2),
                                  ),
                                  child: const Icon(
                                    Icons.person,
                                    size: 20,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cvData['fullName'] ??
                                      widget.employee.username ??
                                      'موظف',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  cvData['major'] ?? '',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  // أيقونة القلم مع المشاهدات (لصاحب السيرة الذاتية فقط)
                  FutureBuilder<UserModel?>(
                    future: UserService.getCurrentUser(),
                    builder: (context, snapshot) {
                      final currentUser = snapshot.data;
                      final isOwner = currentUser != null &&
                          widget.employee.username != null &&
                          currentUser.username == widget.employee.username;

                      if (isOwner) {
                        return Positioned(
                          right: _language == 'en' ? 0 : null,
                          left: _language == 'ar' ? 0 : null,
                          top: 0,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit,
                                    color: Colors.grey, size: 20),
                                onPressed: () {
                                  // يمكن إضافة وظيفة التعديل هنا لاحقاً
                                },
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                              // عدد القراءات تحت أيقونة القلم
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.visibility,
                                    color: _isViewed
                                        ? Colors.yellow
                                        : Colors.grey[600],
                                    size: 14,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    '$_viewsCount',
                                    style: TextStyle(
                                      color: _isViewed
                                          ? Colors.yellow
                                          : Colors.grey[600],
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ],
              ),
            ),

            // Tabs
            TabBar(
              controller: _tabController,
              labelColor: AppTheme.primaryGreen,
              unselectedLabelColor: Colors.black,
              indicatorColor: AppTheme.primaryGreen,
              tabs: [
                Tab(text: AppLocalizations.translate('cv', _language)),
                Tab(text: AppLocalizations.translate('posts', _language)),
              ],
            ),

            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // CV Tab
                  _buildCVTab(cvData),
                  // Posts Tab
                  _buildPostsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Card(
      color: const Color(0xFFE0F2FE),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRowWithIcon(
      String label, String value, IconData icon, Color iconColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 20,
            color: iconColor,
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEducationSection(Map<String, dynamic> cvData) {
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.translate('education', _language),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(),
            const SizedBox(height: 8),
            _buildInfoRowWithIcon(
              AppLocalizations.translate('university', _language),
              cvData['university'] ??
                  AppLocalizations.translate('not_specified', _language),
              Icons.school,
              AppTheme.primaryPurple,
            ),
            _buildInfoRowWithIcon(
              AppLocalizations.translate('major', _language),
              cvData['major'] ??
                  AppLocalizations.translate('not_specified', _language),
              Icons.book,
              AppTheme.primaryPurple,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneLockedRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 120,
                child: Text(
                  AppLocalizations.translate('phone', _language),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.lock, color: Colors.orange[700]),
                    const SizedBox(width: 5),
                    Text(
                      AppLocalizations.translate('phone_locked', _language),
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.orange[700],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => PaymentScreen(company: widget.company),
                ),
              );
              if (result == true) {
                await _loadStatus();
              }
            },
            icon: const Icon(Icons.payment),
            label: Text(
                AppLocalizations.translate('pay_to_view_phone', _language)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCVTab(Map<String, dynamic> cvData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // البيانات الشخصية
          _buildSection(
            AppLocalizations.translate('personal_info', _language),
            [
              _buildInfoRow(
                AppLocalizations.translate('full_name', _language),
                cvData['fullName'] ??
                    AppLocalizations.translate('not_specified', _language),
              ),
              _buildInfoRow(
                AppLocalizations.translate('birth_date', _language),
                cvData['birthDate'] ??
                    AppLocalizations.translate('not_specified', _language),
              ),
              _buildInfoRowWithIcon(
                AppLocalizations.translate('location', _language),
                cvData['location'] ??
                    AppLocalizations.translate('not_specified', _language),
                Icons.location_on,
                AppTheme.primaryPurple,
              ),
            ],
          ),
          const SizedBox(height: 20),

          // التعليم - مع خلفية بنفسجية للحقول
          _buildEducationSection(cvData),
          const SizedBox(height: 20),

          // معلومات التواصل
          _buildSection(
            AppLocalizations.translate('contact_info', _language),
            [
              _hasPaid
                  ? _buildInfoRowWithIcon(
                      AppLocalizations.translate('phone', _language),
                      cvData['phone'] ??
                          AppLocalizations.translate(
                              'not_specified', _language),
                      Icons.phone,
                      AppTheme.primaryPurple,
                    )
                  : _buildPhoneLockedRow(),
            ],
          ),
          const SizedBox(height: 20),

          // النبذة الشخصية
          _buildSection(
            AppLocalizations.translate('bio', _language),
            [
              Text(
                cvData['bio'] ??
                    AppLocalizations.translate('no_bio', _language),
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // الصور الإضافية
          if (cvData['additionalImages'] != null &&
              (cvData['additionalImages'] as List).isNotEmpty)
            _buildSection(
              AppLocalizations.translate('additional', _language),
              [
                SizedBox(
                  height: 150,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: (cvData['additionalImages'] as List).length,
                    itemBuilder: (context, index) {
                      final imagePath =
                          (cvData['additionalImages'] as List)[index];
                      return Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: GestureDetector(
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (context) => Dialog(
                                backgroundColor: Colors.transparent,
                                child: Stack(
                                  children: [
                                    Center(
                                      child: Image.asset(
                                        imagePath,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                    Positioned(
                                      top: 10,
                                      right: 10,
                                      child: IconButton(
                                        icon: const Icon(Icons.close,
                                            color: Colors.white),
                                        onPressed: () => Navigator.pop(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset(
                              imagePath,
                              width: 150,
                              height: 150,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildPostsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _employeePosts.isEmpty
            ? [
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.article_outlined,
                          size: 50,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          AppLocalizations.translate('no_posts', _language),
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ]
            : _employeePosts.map((post) => _buildPostCard(post)).toList(),
      ),
    );
  }

  Widget _buildPostCard(PostModel post) {
    return FutureBuilder<UserModel?>(
      future: UserService.getCurrentUser(),
      builder: (context, currentUserSnapshot) {
        final currentUser = currentUserSnapshot.data ?? widget.company;
        final currentUsername = currentUser.username;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.05),
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with author info
                GestureDetector(
                  onTap: () async {
                    final author = await UserService.getUserByUsername(
                        post.authorUsername);
                    if (!mounted || author == null) return;
                    if (!context.mounted) return;

                    if (post.authorType == 'employee') {
                      final currentUser = await UserService.getCurrentUser();
                      if (!mounted ||
                          currentUser == null ||
                          author.cvData == null) {
                        return;
                      }
                      if (!context.mounted) return;

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => CVDetailScreen(
                            employee: author,
                            company: currentUser,
                          ),
                        ),
                      );
                    } else if (post.authorType == 'company') {
                      if (!context.mounted) return;

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              CompanyProfileScreen(company: author),
                        ),
                      );
                    }
                  },
                  child: FutureBuilder<UserModel?>(
                    future: UserService.getUserByUsername(post.authorUsername),
                    builder: (context, snapshot) {
                      final author = snapshot.data;
                      final imageUrl = post.authorType == 'company'
                          ? author?.companyImageUrl
                          : author?.profileImageUrl;
                      final authorName = post.authorType == 'employee'
                          ? (author?.cvData?['fullName'] ?? post.authorUsername)
                          : post.authorUsername;

                      return Row(
                        children: [
                          // Author avatar with profile image
                          Stack(
                            children: [
                              CircleAvatar(
                                radius: 25,
                                backgroundColor: post.authorType == 'company'
                                    ? AppTheme.primaryPurple
                                    : AppTheme.primaryGreen,
                                backgroundImage:
                                    imageUrl != null && imageUrl.isNotEmpty
                                        ? NetworkImage(imageUrl)
                                        : null,
                                child: imageUrl == null || imageUrl.isEmpty
                                    ? Icon(
                                        post.authorType == 'company'
                                            ? Icons.business
                                            : Icons.person,
                                        color: Colors.white,
                                        size: 25,
                                      )
                                    : null,
                              ),
                              // أيقونة التمييز (موظف/شركة)
                              Positioned(
                                bottom: -2,
                                right: -2,
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: post.authorType == 'company'
                                        ? AppTheme.primaryPurple
                                        : AppTheme.primaryGreen,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 2),
                                  ),
                                  child: Icon(
                                    post.authorType == 'company'
                                        ? Icons.business
                                        : Icons.person,
                                    size: 12,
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
                                Text(
                                  authorName.length > 1
                                      ? authorName
                                      : post.authorUsername,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1F2937),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatDate(post.createdAt),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF6B7280),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),

                // Post content
                if (post.content.isNotEmpty) ...[
                  // حساب عدد الأسطر
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final textSpan = TextSpan(
                        text: post.content,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Color(0xFF1F2937),
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                        ),
                      );
                      final textPainter = TextPainter(
                        text: textSpan,
                        maxLines: 2,
                        textDirection: TextDirection.ltr,
                      );
                      textPainter.layout(maxWidth: constraints.maxWidth);

                      final isLong = textPainter.didExceedMaxLines;
                      final shouldShowFull = _showFullPost[post.id] == true;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            shouldShowFull ? post.content : post.content,
                            style: const TextStyle(
                              fontSize: 16,
                              color: Color(0xFF1F2937),
                              fontWeight: FontWeight.w600,
                              height: 1.5,
                            ),
                            maxLines: shouldShowFull ? null : 2,
                            overflow:
                                shouldShowFull ? null : TextOverflow.ellipsis,
                          ),
                          if (isLong && !shouldShowFull)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _showFullPost[post.id] = true;
                                });
                              },
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                AppLocalizations.translate(
                                    'read_more', _language),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF6B46C1),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (isLong && shouldShowFull)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _showFullPost[post.id] = false;
                                });
                              },
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                AppLocalizations.translate(
                                    'show_less', _language),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF6B46C1),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
                if (post.content.isNotEmpty && post.imagePath != null)
                  const SizedBox(height: 12),

                // Post image
                if (post.imagePath != null)
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => FullScreenImageViewer(
                            imageUrl: '',
                            imageProvider: FileImage(File(post.imagePath!)),
                          ),
                        ),
                      );
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(post.imagePath!),
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            height: 200,
                            color: Colors.grey[300],
                            child: const Center(
                              child: Icon(Icons.broken_image, size: 50),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                if (post.imagePath != null) const SizedBox(height: 15),

                // Divider
                const Divider(height: 1),
                const SizedBox(height: 12),

                // Interactions
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    // Comments
                    Expanded(
                      child: InkWell(
                        onTap: () => _showCommentDialog(post.id),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.comment_outlined,
                                size: 20, color: Color(0xFF1F2937)),
                            const SizedBox(width: 6),
                            Text(
                              '${post.comments.length}',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF1F2937),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 20,
                      color: Colors.grey[300],
                    ),
                    // Bot (comment with context)
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          final snippet = post.content.length > 200
                              ? post.content.substring(0, 200)
                              : post.content;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ChatBotScreen(
                                contextPostId: post.id,
                                contextPostAuthorUsername: post.authorUsername,
                                contextPostSnippet: snippet,
                              ),
                            ),
                          );
                        },
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [BotIcon(size: 22)],
                        ),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 20,
                      color: Colors.grey[300],
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: currentUsername == null
                            ? null
                            : () async {
                                // تحديث الحالة محلياً فوراً
                                setState(() {
                                  final postIndex = _employeePosts
                                      .indexWhere((p) => p.id == post.id);
                                  if (postIndex != -1) {
                                    final updatedPost =
                                        _employeePosts[postIndex];
                                    final isLiked = updatedPost.likedBy
                                        .contains(currentUsername);
                                    final updatedLikedBy =
                                        List<String>.from(updatedPost.likedBy);
                                    final updatedDislikedBy = List<String>.from(
                                        updatedPost.dislikedBy);

                                    // إزالة من dislikedBy
                                    updatedDislikedBy.remove(currentUsername);

                                    // toggle likedBy
                                    if (isLiked) {
                                      updatedLikedBy.remove(currentUsername);
                                    } else {
                                      updatedLikedBy.add(currentUsername);
                                    }

                                    // إنشاء PostModel محدث
                                    _employeePosts[postIndex] = PostModel(
                                      id: updatedPost.id,
                                      authorUsername:
                                          updatedPost.authorUsername,
                                      authorType: updatedPost.authorType,
                                      content: updatedPost.content,
                                      imagePath: updatedPost.imagePath,
                                      createdAt: updatedPost.createdAt,
                                      comments: updatedPost.comments,
                                      likedBy: updatedLikedBy,
                                      dislikedBy: updatedDislikedBy,
                                    );
                                  }
                                });

                                // ثم تحديث قاعدة البيانات
                                try {
                                  final uname = currentUsername;
                                  final wasLikedBefore =
                                      post.likedBy.contains(uname);
                                  final wasDislikedBefore =
                                      post.dislikedBy.contains(uname);
                                  await PostService.togglePostLike(
                                    postId: post.id,
                                    username: currentUsername,
                                    wasLikedBefore: wasLikedBefore,
                                    wasDislikedBefore: wasDislikedBefore,
                                  );
                                } catch (error) {
                                  debugPrint(
                                      'Error toggling post like: $error');
                                  // في حالة الخطأ، إعادة التحميل
                                  if (mounted) {
                                    _loadEmployeePosts();
                                  }
                                }
                              },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              post.likedBy.contains(currentUsername)
                                  ? Icons.thumb_up
                                  : Icons.thumb_up_outlined,
                              size: 20,
                              color: post.likedBy.contains(currentUsername)
                                  ? Colors.blue
                                  : const Color(0xFF1F2937),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${post.likedBy.length}',
                              style: TextStyle(
                                fontSize: 14,
                                color: post.likedBy.contains(currentUsername)
                                    ? Colors.blue
                                    : const Color(0xFF1F2937),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 20,
                      color: Colors.grey[300],
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: currentUsername == null
                            ? null
                            : () async {
                                // تحديث الحالة محلياً فوراً
                                setState(() {
                                  final postIndex = _employeePosts
                                      .indexWhere((p) => p.id == post.id);
                                  if (postIndex != -1) {
                                    final updatedPost =
                                        _employeePosts[postIndex];
                                    final isDisliked = updatedPost.dislikedBy
                                        .contains(currentUsername);
                                    final updatedLikedBy =
                                        List<String>.from(updatedPost.likedBy);
                                    final updatedDislikedBy = List<String>.from(
                                        updatedPost.dislikedBy);

                                    // إزالة من likedBy
                                    updatedLikedBy.remove(currentUsername);

                                    // toggle dislikedBy
                                    if (isDisliked) {
                                      updatedDislikedBy.remove(currentUsername);
                                    } else {
                                      updatedDislikedBy.add(currentUsername);
                                    }

                                    // إنشاء PostModel محدث
                                    _employeePosts[postIndex] = PostModel(
                                      id: updatedPost.id,
                                      authorUsername:
                                          updatedPost.authorUsername,
                                      authorType: updatedPost.authorType,
                                      content: updatedPost.content,
                                      imagePath: updatedPost.imagePath,
                                      createdAt: updatedPost.createdAt,
                                      comments: updatedPost.comments,
                                      likedBy: updatedLikedBy,
                                      dislikedBy: updatedDislikedBy,
                                    );
                                  }
                                });

                                // ثم تحديث قاعدة البيانات
                                try {
                                  final uname = currentUsername;
                                  final wasLikedBefore =
                                      post.likedBy.contains(uname);
                                  final wasDislikedBefore =
                                      post.dislikedBy.contains(uname);
                                  await PostService.togglePostDislike(
                                    postId: post.id,
                                    username: currentUsername,
                                    wasLikedBefore: wasLikedBefore,
                                    wasDislikedBefore: wasDislikedBefore,
                                  );
                                } catch (error) {
                                  debugPrint(
                                      'Error toggling post dislike: $error');
                                  // في حالة الخطأ، إعادة التحميل
                                  if (mounted) {
                                    _loadEmployeePosts();
                                  }
                                }
                              },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              post.dislikedBy.contains(currentUsername)
                                  ? Icons.thumb_down
                                  : Icons.thumb_down_outlined,
                              size: 20,
                              color: post.dislikedBy.contains(currentUsername)
                                  ? Colors.red
                                  : const Color(0xFF1F2937),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${post.dislikedBy.length}',
                              style: TextStyle(
                                fontSize: 14,
                                color: post.dislikedBy.contains(currentUsername)
                                    ? Colors.red
                                    : const Color(0xFF1F2937),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Comments button
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_showComments[post.id] == true) {
                        _showComments[post.id] = false;
                        _showAllComments[post.id] = false;
                      } else {
                        _showComments[post.id] = true;
                      }
                    });
                  },
                  child: Text(
                    _showComments[post.id] == true
                        ? AppLocalizations.translate('hide_comments', _language)
                        : '${AppLocalizations.translate('comments', _language)} (${post.comments.length})',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF1F2937),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

                // Comments section
                if (post.comments.isNotEmpty &&
                    _showComments[post.id] == true) ...[
                  const Divider(),
                  const SizedBox(height: 8),
                  // إظهار تعليق واحد فقط أو جميع التعليقات
                  ...(_showAllComments[post.id] == true
                      ? post.comments
                          .map((comment) => _buildComment(post.id, comment))
                      : [post.comments.first]
                          .map((comment) => _buildComment(post.id, comment))),
                  // زر إظهار المزيد إذا كان هناك أكثر من تعليق واحد
                  if (post.comments.length > 1 &&
                      _showAllComments[post.id] != true)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _showAllComments[post.id] = true;
                        });
                      },
                      child: Text(
                        AppLocalizations.translate('show_more', _language)
                            .replaceAll(
                                '{count}', '${post.comments.length - 1}'),
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF1F2937),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  // زر إخفاء التعليقات
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _showComments[post.id] = false;
                        _showAllComments[post.id] = false;
                      });
                    },
                    child: Text(
                      AppLocalizations.translate('hide_comments', _language),
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF1F2937),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showCommentDialog(String postId,
      {String? parentCommentId, String? replyToUsername}) async {
    if (!mounted || !context.mounted) return;

    final commentController = TextEditingController();
    final language = await SettingsService.getLanguage();
    if (!mounted || !context.mounted) return;

    showDialog(
      context: context,
      builder: (dialogContext) {
        final titleText = parentCommentId != null
            ? '${AppLocalizations.translate('reply_to', language)} $replyToUsername'
            : AppLocalizations.translate('add_comment', language);

        Widget gradientActionButton({
          required String text,
          required VoidCallback onPressed,
        }) {
          return Container(
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                text,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          );
        }

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Container(
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromRGBO(0, 0, 0, 0.25),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Container(
              margin: const EdgeInsets.all(2),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titleText,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                    textDirection:
                        language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      gradient: AppTheme.primaryGradient,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    padding: const EdgeInsets.all(2),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            child: TextField(
                              controller: commentController,
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                              ),
                              maxLines: 3,
                              textDirection: language == 'ar'
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,
                              textAlign: language == 'ar'
                                  ? TextAlign.right
                                  : TextAlign.left,
                              keyboardType: TextInputType.multiline,
                              enableSuggestions: true,
                              autocorrect: true,
                              style: const TextStyle(
                                color: Color(0xFF1F2937),
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Positioned(
                            top: -10,
                            left: language == 'ar' ? null : 12,
                            right: language == 'ar' ? 12 : null,
                            child: IgnorePointer(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  gradient: AppTheme.primaryGradient,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  AppLocalizations.translate('comment', language),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: gradientActionButton(
                          text: AppLocalizations.translate('back', language),
                          onPressed: () => Navigator.pop(dialogContext),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: gradientActionButton(
                          text: AppLocalizations.translate('add_comment', language),
                          onPressed: () async {
                            if (commentController.text.trim().isEmpty) return;
                            final currentUser =
                                await UserService.getCurrentUser();
                            if (currentUser != null &&
                                currentUser.username != null) {
                              try {
                                await PostService.addComment(
                                  postId: postId,
                                  authorUsername: currentUser.username!,
                                  authorType: currentUser.userType,
                                  content: commentController.text,
                                  parentCommentId: parentCommentId,
                                );
                                if (mounted && context.mounted) {
                                  Navigator.pop(dialogContext);
                                  await _loadEmployeePosts();
                                }
                              } catch (e) {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      language == 'ar'
                                          ? 'فشل إضافة التعليق'
                                          : 'Failed to add comment',
                                    ),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildComment(String postId, CommentModel comment) {
    return FutureBuilder<UserModel?>(
      future: UserService.getCurrentUser(),
      builder: (context, snapshot) {
        final currentUser = snapshot.data ?? widget.company;
        final isLiked = currentUser.username != null &&
            comment.likedBy.contains(currentUser.username!);
        final isDisliked = currentUser.username != null &&
            comment.dislikedBy.contains(currentUser.username!);

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () async {
                  if (comment.authorType == 'employee') {
                    final employee = await UserService.getUserByUsername(
                        comment.authorUsername);
                    if (employee != null &&
                        employee.cvData != null &&
                        mounted) {
                      final currentUser = await UserService.getCurrentUser();
                      if (currentUser != null && mounted && context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CVDetailScreen(
                              employee: employee,
                              company: currentUser,
                            ),
                          ),
                        );
                      }
                    }
                  } else if (comment.authorType == 'company') {
                    final company = await UserService.getUserByUsername(
                        comment.authorUsername);
                    if (company != null && mounted && context.mounted) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              CompanyProfileScreen(company: company),
                        ),
                      );
                    }
                  }
                },
                child: FutureBuilder<UserModel?>(
                  future: UserService.getUserByUsername(comment.authorUsername),
                  builder: (context, snapshot) {
                    final user = snapshot.data;
                    final imageUrl = comment.authorType == 'company'
                        ? user?.companyImageUrl
                        : user?.profileImageUrl;

                    return CircleAvatar(
                      radius: 15,
                      backgroundColor: comment.authorType == 'company'
                          ? Colors.blue[100]
                          : Colors.green[100],
                      backgroundImage: imageUrl != null && imageUrl.isNotEmpty
                          ? NetworkImage(imageUrl)
                          : null,
                      child: imageUrl == null || imageUrl.isEmpty
                          ? Icon(
                              comment.authorType == 'company'
                                  ? Icons.business
                                  : Icons.person,
                              size: 15,
                              color: comment.authorType == 'company'
                                  ? Colors.blue
                                  : Colors.green,
                            )
                          : null,
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () async {
                        if (comment.authorType == 'employee') {
                          final employee = await UserService.getUserByUsername(
                              comment.authorUsername);
                          if (employee != null &&
                              employee.cvData != null &&
                              mounted) {
                            final currentUser =
                                await UserService.getCurrentUser();
                            if (currentUser != null &&
                                mounted &&
                                context.mounted) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => CVDetailScreen(
                                    employee: employee,
                                    company: currentUser,
                                  ),
                                ),
                              );
                            }
                          }
                        } else if (comment.authorType == 'company') {
                          final company = await UserService.getUserByUsername(
                              comment.authorUsername);
                          if (company != null && mounted && context.mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    CompanyProfileScreen(company: company),
                              ),
                            );
                          }
                        }
                      },
                      child: Text(
                        comment.authorUsername,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Color(0xFF1F2937),
                        ),
                      ),
                    ),
                    Text(
                      comment.content,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF1F2937),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      _formatDate(comment.createdAt),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF6B7280),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        InkWell(
                          onTap: currentUser.username == null
                              ? null
                              : () async {
                                  // تحديث الحالة محلياً فوراً
                                  setState(() {
                                    final postIndex = _employeePosts
                                        .indexWhere((p) => p.id == postId);
                                    if (postIndex != -1) {
                                      final post = _employeePosts[postIndex];
                                      final updatedComments =
                                          post.comments.map((c) {
                                        if (c.id == comment.id) {
                                          final isLiked = c.likedBy
                                              .contains(currentUser.username);
                                          final updatedLikedBy =
                                              List<String>.from(c.likedBy);
                                          final updatedDislikedBy =
                                              List<String>.from(c.dislikedBy);
                                          updatedDislikedBy
                                              .remove(currentUser.username);
                                          if (isLiked) {
                                            updatedLikedBy
                                                .remove(currentUser.username!);
                                          } else {
                                            updatedLikedBy
                                                .add(currentUser.username!);
                                          }
                                          return CommentModel(
                                            id: c.id,
                                            authorUsername: c.authorUsername,
                                            authorType: c.authorType,
                                            content: c.content,
                                            createdAt: c.createdAt,
                                            likedBy: updatedLikedBy,
                                            dislikedBy: updatedDislikedBy,
                                            parentCommentId: c.parentCommentId,
                                            replies: c.replies,
                                          );
                                        }
                                        return c;
                                      }).toList();
                                      _employeePosts[postIndex] = PostModel(
                                        id: post.id,
                                        authorUsername: post.authorUsername,
                                        authorType: post.authorType,
                                        content: post.content,
                                        imagePath: post.imagePath,
                                        createdAt: post.createdAt,
                                        comments: updatedComments,
                                        likedBy: post.likedBy,
                                        dislikedBy: post.dislikedBy,
                                      );
                                    }
                                  });
                                  // تحديث قاعدة البيانات في الخلفية
                                  PostService.toggleCommentLike(
                                    postId: postId,
                                    commentId: comment.id,
                                    username: currentUser.username!,
                                    wasLikedBefore: isLiked,
                                    wasDislikedBefore: isDisliked,
                                  ).catchError((error) {
                                    debugPrint(
                                        'Error toggling comment like: $error');
                                  });
                                },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isLiked
                                    ? Icons.thumb_up
                                    : Icons.thumb_up_outlined,
                                size: 16,
                                color: isLiked
                                    ? Colors.blue
                                    : const Color(0xFF6B7280),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${comment.likedBy.length}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isLiked
                                      ? Colors.blue
                                      : const Color(0xFF6B7280),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        InkWell(
                          onTap: currentUser.username == null
                              ? null
                              : () async {
                                  // تحديث الحالة محلياً فوراً
                                  setState(() {
                                    final postIndex = _employeePosts
                                        .indexWhere((p) => p.id == postId);
                                    if (postIndex != -1) {
                                      final post = _employeePosts[postIndex];
                                      final updatedComments =
                                          post.comments.map((c) {
                                        if (c.id == comment.id) {
                                          final isDisliked = c.dislikedBy
                                              .contains(currentUser.username);
                                          final updatedLikedBy =
                                              List<String>.from(c.likedBy);
                                          final updatedDislikedBy =
                                              List<String>.from(c.dislikedBy);
                                          updatedLikedBy
                                              .remove(currentUser.username);
                                          if (isDisliked) {
                                            updatedDislikedBy
                                                .remove(currentUser.username!);
                                          } else {
                                            updatedDislikedBy
                                                .add(currentUser.username!);
                                          }
                                          return CommentModel(
                                            id: c.id,
                                            authorUsername: c.authorUsername,
                                            authorType: c.authorType,
                                            content: c.content,
                                            createdAt: c.createdAt,
                                            likedBy: updatedLikedBy,
                                            dislikedBy: updatedDislikedBy,
                                            parentCommentId: c.parentCommentId,
                                            replies: c.replies,
                                          );
                                        }
                                        return c;
                                      }).toList();
                                      _employeePosts[postIndex] = PostModel(
                                        id: post.id,
                                        authorUsername: post.authorUsername,
                                        authorType: post.authorType,
                                        content: post.content,
                                        imagePath: post.imagePath,
                                        createdAt: post.createdAt,
                                        comments: updatedComments,
                                        likedBy: post.likedBy,
                                        dislikedBy: post.dislikedBy,
                                      );
                                    }
                                  });
                                  // تحديث قاعدة البيانات في الخلفية
                                  PostService.toggleCommentDislike(
                                    postId: postId,
                                    commentId: comment.id,
                                    username: currentUser.username!,
                                    wasLikedBefore: isLiked,
                                    wasDislikedBefore: isDisliked,
                                  ).catchError((error) {
                                    debugPrint(
                                        'Error toggling comment dislike: $error');
                                  });
                                },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isDisliked
                                    ? Icons.thumb_down
                                    : Icons.thumb_down_outlined,
                                size: 16,
                                color: isDisliked
                                    ? Colors.red
                                    : const Color(0xFF6B7280),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${comment.dislikedBy.length}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDisliked
                                      ? Colors.red
                                      : const Color(0xFF6B7280),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        InkWell(
                          onTap: () => _showCommentDialog(
                            postId,
                            parentCommentId: comment.id,
                            replyToUsername: comment.authorUsername,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.reply,
                                  size: 16, color: Color(0xFF6B7280)),
                              const SizedBox(width: 4),
                              Text(
                                AppLocalizations.translate('reply', _language),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF6B7280),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (comment.replies.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(left: 20),
                        child: Column(
                          children: comment.replies
                              .map((reply) => _buildComment(postId, reply))
                              .toList(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays > 0) {
      return '${difference.inDays} ${AppLocalizations.translate(difference.inDays == 1 ? 'day' : 'days', _language)} ${AppLocalizations.translate('ago', _language)}';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ${AppLocalizations.translate(difference.inHours == 1 ? 'hour' : 'hours', _language)} ${AppLocalizations.translate('ago', _language)}';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} ${AppLocalizations.translate(difference.inMinutes == 1 ? 'minute' : 'minutes', _language)} ${AppLocalizations.translate('ago', _language)}';
    } else {
      return AppLocalizations.translate('just_now', _language);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
}
