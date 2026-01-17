import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/user_service.dart';
import '../services/popularity_service.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../widgets/full_screen_image_viewer.dart';
import 'company_profile_screen.dart';
import 'chat_screen.dart';

class CompaniesListScreen extends StatefulWidget {
  final UserModel user;

  const CompaniesListScreen({super.key, required this.user});

  @override
  State<CompaniesListScreen> createState() => _CompaniesListScreenState();
}

class _CompaniesListScreenState extends State<CompaniesListScreen>
    with SingleTickerProviderStateMixin {
  List<UserModel> _companies = [];
  List<UserModel> _favoriteCompanies = [];
  bool _isLoading = true;
  String _language = 'ar';
  late TabController _tabController;
  final Map<String, int> _popularityByUsername = {};
  late UserModel _currentUser;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _tabController = TabController(length: 2, vsync: this);
    _loadLanguage();
    _loadCompanies();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() => _language = language);
    }
  }

  Future<void> _loadCompanies() async {
    setState(() => _isLoading = true);

    try {
      final allUsers = await UserService.getAllUsers();
      final companies =
          allUsers.where((user) => user.userType == 'company').toList();
      
      // إزالة المستخدم الحالي من القائمة إذا كان شركة
      final filteredCompanies = companies
          .where((company) => company.username != widget.user.username)
          .toList();

      // Fast path: use stored popularity_score in cv_data if available.
      _popularityByUsername.clear();
      final missing = <String>[];
      final refreshAll = <String>[];
      for (final c in filteredCompanies) {
        final uname = c.username?.toString() ?? '';
        if (uname.trim().isEmpty) continue;
        final raw = c.cvData?['popularity_score'];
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
      filteredCompanies.sort((a, b) {
        final au = a.username?.toString() ?? '';
        final bu = b.username?.toString() ?? '';
        final ap = _popularityByUsername[au] ?? 0;
        final bp = _popularityByUsername[bu] ?? 0;
        return bp.compareTo(ap);
      });

      // تحميل قائمة المفضلة
      final fetchedCurrentUser = await UserService.getCurrentUser();
      final currentUser = fetchedCurrentUser ?? widget.user;
      _currentUser = currentUser;
      if (currentUser.favoriteCVs.isNotEmpty) {
        _favoriteCompanies = filteredCompanies
            .where((company) =>
                company.username != null &&
                currentUser.favoriteCVs.contains(company.username))
            .toList();
      } else {
        _favoriteCompanies = [];
      }

      if (mounted) {
        setState(() {
          _companies = filteredCompanies;
          _isLoading = false;
        });
      }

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
          _companies.sort((a, b) {
            final au = a.username?.toString() ?? '';
            final bu = b.username?.toString() ?? '';
            final ap = _popularityByUsername[au] ?? 0;
            final bp = _popularityByUsername[bu] ?? 0;
            return bp.compareTo(ap);
          });
          _favoriteCompanies.sort((a, b) {
            final au = a.username?.toString() ?? '';
            final bu = b.username?.toString() ?? '';
            final ap = _popularityByUsername[au] ?? 0;
            final bp = _popularityByUsername[bu] ?? 0;
            return bp.compareTo(ap);
          });
        });
      });
    } catch (e) {
      debugPrint('Error loading companies: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildCompanyCard(UserModel company) {
    final uname = company.username?.toString() ?? '';
    final popularity = _popularityByUsername[uname] ?? 0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: AppTheme.cardDecoration,
      constraints: const BoxConstraints(minHeight: 140),
      child: InkWell(
        onTap: () async {
          // ملاحظة: تسجيل المشاهدة يتم داخل صفحة البروفايل نفسها (CompanyProfileScreen)
          // حتى لا تُحسب مرتين (من القائمة ومن صفحة البروفايل).

          if (mounted) {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => CompanyProfileScreen(company: company),
              ),
            );
            if (mounted) {
              await _loadCompanies();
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
                left: _language == 'ar' ? 56 : 16,
                right: _language == 'en' ? 56 : 16,
                top: 16,
                bottom: 16,
              ),
              child: Row(
                children: [
                  // صورة الشركة
                  GestureDetector(
                    onTap: company.companyImageUrl != null &&
                            company.companyImageUrl!.isNotEmpty
                        ? () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FullScreenImageViewer(
                                  imageUrl: company.companyImageUrl!,
                                ),
                              ),
                            );
                          }
                        : null,
                    child: Stack(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.grey[300],
                            image: company.companyImageUrl != null &&
                                    company.companyImageUrl!.isNotEmpty
                                ? DecorationImage(
                                    image: NetworkImage(company.companyImageUrl!),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: company.companyImageUrl == null ||
                                  company.companyImageUrl!.isEmpty
                              ? Icon(Icons.business,
                                  size: 30, color: Colors.white.withValues(alpha: 0.7))
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryLight,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.business,
                              size: 10,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // معلومات الشركة
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          company.cvData?['companyName']?.toString() ??
                              AppLocalizations.translate('companies', _language),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                        const SizedBox(height: 4),
                        Row(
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
                        const SizedBox(height: 6),
                        if (company.companyDescription != null &&
                            company.companyDescription!.isNotEmpty)
                          Text(
                            company.companyDescription!,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.black87,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 3,
                          )
                        else
                          Text(
                            AppLocalizations.translate('no_description', _language),
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.black54,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // الأيقونات على الجانب (اليمين للإنجليزية، اليسار للعربية)
            Positioned(
              top: 8,
              right: _language == 'en' ? 8 : null,
              left: _language == 'ar' ? 8 : null,
              child: Builder(
                builder: (context) {
                  final currentUser = _currentUser;

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // أيقونة المفضلة (قلب) - بدون FutureBuilder
                      if (company.username != null &&
                          currentUser.username != null &&
                          currentUser.username != company.username)
                        Builder(builder: (context) {
                          final isFavorite = currentUser.favoriteCVs
                              .contains(company.username);
                          return IconButton(
                            onPressed: () async {
                              await UserService.toggleFavoriteCV(
                                company.username!,
                                currentUser.username!,
                              );
                              if (!mounted) return;
                              await _loadCompanies();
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

                      // أيقونة المشاهدات (عين) مع عدد المشاهدات - بدون FutureBuilder
                      if (company.username != null && currentUser.username != null)
                        Builder(builder: (context) {
                          final isViewed =
                              company.viewedBy.contains(currentUser.username);
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.visibility,
                                color: isViewed ? Colors.blue : Colors.grey,
                                size: 24,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${company.viewsCount}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isViewed ? Colors.blue : Colors.grey,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          );
                        })
                      else
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.visibility,
                              color: Colors.grey,
                              size: 24,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${company.viewsCount}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),

                      // أيقونة المحادثة (فقط للموظفين)
                      if (currentUser.userType == 'employee' &&
                          company.username != null &&
                          currentUser.username != null &&
                          currentUser.username != company.username)
                        IconButton(
                          onPressed: () async {
                            if (mounted && context.mounted) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChatScreen(
                                    currentUser: currentUser,
                                    otherUser: company,
                                  ),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.chat),
                          iconSize: 24,
                          color: Colors.blue,
                          tooltip: AppLocalizations.translate('chat', _language),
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

  Widget _buildCompaniesList(List<UserModel> companies) {
    if (companies.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.translate('no_companies', _language),
          style: TextStyle(
            fontSize: 18,
            color: Colors.white.withValues(alpha: 0.8),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCompanies,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: companies.length,
        itemBuilder: (context, index) {
          return _buildCompanyCard(companies[index]);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: Column(
        children: [
          // TabBar
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFF5596FF),
                  Color(0xFF448AFF),
                ],
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppLocalizations.translate('companies', _language),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                TabBar(
                  controller: _tabController,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white70,
                  indicatorColor: Colors.white,
                  tabs: [
                    Tab(
                        text: AppLocalizations.translate('all_companies', _language)),
                    Tab(
                        text: AppLocalizations.translate('favorites', _language)),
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
                      _buildCompaniesList(_companies),
                      _buildCompaniesList(_favoriteCompanies),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
