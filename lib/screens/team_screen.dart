import 'package:flutter/material.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';

class TeamScreen extends StatefulWidget {
  final bool asPopup;
  final double widthFactor;

  const TeamScreen({
    super.key,
    this.asPopup = false,
    this.widthFactor = 0.85,
  });

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  String _language = 'ar';
  String? _zoomedMemberName;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() => _language = language);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPopup = widget.asPopup;
    final size = MediaQuery.of(context).size;

    final titleStyle = TextStyle(
      fontSize: isPopup ? 18 : 24,
      fontWeight: FontWeight.bold,
      color: Colors.white,
    );

    final content = Material(
      color: Colors.transparent,
      child: Container(
        width: size.width * (isPopup ? widget.widthFactor : 0.85),
        decoration: BoxDecoration(
          gradient: AppTheme.primaryGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.2),
              blurRadius: 20,
              offset: Offset(0, 10),
            ),
          ],
        ),
        padding: EdgeInsets.all(isPopup ? 14 : 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppLocalizations.translate('team_title', _language),
                  style: titleStyle,
                ),
                IconButton(
                  // X only (no box around it)
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                  splashRadius: 18,
                  iconSize: isPopup ? 18 : 24,
                  tooltip: AppLocalizations.translate('close', _language),
                ),
              ],
            ),
            SizedBox(height: isPopup ? 16 : 30),

            // محمد
            _buildTeamMember(
              name: 'محمد',
              image: 'assets/images/8dbea749-1a0a-4348-817e-56f4bf76bdb8.jpg',
              role: 'مطور ومصمم التطبيق',
              university: 'جامعة القدس المفتوحة',
              major: 'انظمة معلومات حاسوبية',
              alignTop: false,
              isCompact: isPopup,
            ),

            SizedBox(height: isPopup ? 12 : 20),

            // إبراهيم
            _buildTeamMember(
              name: 'إبراهيم',
              image: 'assets/images/07bc4e99-78d3-4d02-bcfb-83b027c4f834.jpg',
              role: 'مطور ومصمم التطبيق',
              university: 'جامعة القدس المفتوحة',
              major: 'انظمة معلومات حاسوبية / امن معلومات',
              alignTop: true,
              isCompact: isPopup,
            ),

            // No bottom close button (X is enough)
          ],
        ),
      ),
    );

    if (isPopup) return content;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: content,
    );
  }

  Widget _buildTeamMember({
    required String name,
    required String image,
    required String role,
    required String university,
    required String major,
    bool alignTop = false,
    bool isCompact = false,
  }) {
    final isZoomed = _zoomedMemberName == name;

    return Container(
      padding: EdgeInsets.all(isCompact ? 12 : 15),
      decoration: BoxDecoration(
        gradient: AppTheme.cardGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.primaryLight.withValues(alpha: 0.35),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.14),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          // الصورة الشخصية
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: isZoomed ? 1 : 0),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            builder: (context, t, child) {
              final scale = 1.0 + (0.25 * t); // تكبير بسيط (حتى 1.25x)
              final dx = -8.0 * t; // تطلع لبرا شوي (يسار)
              final dy = -8.0 * t; // تطلع لبرا شوي (فوق)
              return Transform.translate(
                offset: Offset(dx, dy),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.center,
                  child: child,
                ),
              );
            },
            child: GestureDetector(
              onTap: image.isEmpty
                  ? null
                  : () async {
                      setState(() {
                        _zoomedMemberName = isZoomed ? null : name;
                      });
                    },
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppTheme.primaryGradient,
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryColor
                          .withValues(alpha: isZoomed ? 0.30 : 0.18),
                      blurRadius: isZoomed ? 18 : 10,
                      offset: Offset(0, isZoomed ? 10 : 6),
                    ),
                    if (isZoomed)
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 18,
                        offset: const Offset(0, 10),
                      ),
                  ],
                ),
                child: Stack(
                  children: [
                    alignTop
                        ? ClipOval(
                            child: SizedBox(
                              width: isCompact ? 56 : 80,
                              height: isCompact ? 56 : 80,
                              child: Image.asset(
                                image,
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    child: Icon(
                                      Icons.person,
                                      size: isCompact ? 30 : 40,
                                      color: AppTheme.darkGrey,
                                    ),
                                  );
                                },
                              ),
                            ),
                          )
                        : CircleAvatar(
                            radius: isCompact ? 28 : 40,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.7),
                            backgroundImage: AssetImage(image),
                            onBackgroundImageError: (exception, stackTrace) {
                              // ignore
                            },
                            child: image.isEmpty
                                ? Icon(
                                    Icons.person,
                                    size: isCompact ? 30 : 40,
                                    color: AppTheme.darkGrey,
                                  )
                                : null,
                          ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(width: isCompact ? 10 : 15),

          // الاسم والمعلومات
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: isCompact ? 16 : 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                SizedBox(height: isCompact ? 3 : 5),
                _infoRow(
                  icon: Icons.work_outline,
                  text: role,
                  isCompact: isCompact,
                ),
                SizedBox(height: isCompact ? 4 : 6),
                _infoRow(
                  icon: Icons.school_outlined,
                  text: _language == 'ar'
                      ? 'خريج $university'
                      : 'Graduate of $university',
                  isCompact: isCompact,
                ),
                SizedBox(height: isCompact ? 2 : 4),
                _infoRow(
                  icon: Icons.book_outlined,
                  text: _language == 'ar' ? 'تخصص $major' : 'Major: $major',
                  isCompact: isCompact,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String text,
    required bool isCompact,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: isCompact ? 14 : 16,
          color: AppTheme.primaryDark,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: isCompact ? 12 : 14,
              color: const Color(0xFF1F2937),
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }
}
