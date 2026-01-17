import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';
import 'dart:io';
import '../models/user_model.dart';
import '../models/post_model.dart';
import '../services/user_service.dart';
import '../services/post_service.dart';
import '../services/settings_service.dart';
import '../services/popularity_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../utils/universities_data.dart';
import '../widgets/full_screen_image_viewer.dart';
import '../widgets/bot_icon.dart';
import '../config/supabase_config.dart';
import 'cv_detail_screen.dart';
import 'company_profile_screen.dart';
import 'chatbot_screen.dart';

class CVScreen extends StatefulWidget {
  final UserModel user;

  const CVScreen({super.key, required this.user});

  @override
  State<CVScreen> createState() => _CVScreenState();
}

class _CVScreenState extends State<CVScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  bool _hasCV = false;
  bool _isEditing = false;
  late TabController _tabController;

  // Controllers
  final _fullNameController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _phoneController = TextEditingController();
  final _bioController = TextEditingController();

  String? _selectedUniversity;
  String? _selectedMajor;
  String? _selectedLocation;
  File? _profileImage;
  final List<File> _additionalImages = [];
  String _language = 'ar';
  int _popularityScore = 0;
  List<PostModel> _userPosts = [];
  bool _isLoadingPosts = false;
  final Map<String, bool> _showAllComments =
      {}; // لتتبع أي منشور يعرض جميع التعليقات
  final Map<String, bool> _showComments = {}; // لتتبع أي منشور يعرض التعليقات
  final Map<String, bool> _showFullPost = {}; // لتتبع أي منشور يعرض النص الكامل
  StreamSubscription<UserModel>? _userUpdatesSub;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadCVData();
    _loadLanguage();
    _loadUserPosts();
    _loadPopularity();

    _userUpdatesSub = UserService.userUpdates.stream.listen((u) {
      // Update only if this screen belongs to the same user.
      final sameUsername =
          widget.user.username != null && widget.user.username == u.username;
      final sameEmail = widget.user.email != null && widget.user.email == u.email;
      if (!sameUsername && !sameEmail) return;

      final bio = u.cvData?['bio']?.toString() ?? '';
      if (!mounted) return;
      setState(() {
        if (bio != _bioController.text) {
          _bioController.text = bio;
        }
      });
      // Recompute popularity from DB (likes/comments/views).
      _loadPopularity();
    });
  }

  Future<void> _loadPopularity() async {
    final uname = widget.user.username?.toString() ?? '';
    if (uname.trim().isEmpty) return;
    final p = await PopularityService.getPopularityForUsername(uname);
    if (!mounted) return;
    setState(() => _popularityScore = p);
  }

  Future<void> _loadUserPosts() async {
    setState(() => _isLoadingPosts = true);
    try {
      if (widget.user.username == null) {
        setState(() {
          _userPosts = [];
          _isLoadingPosts = false;
        });
        return;
      }
      final posts = await PostService.getPostsByUsername(widget.user.username!);
      setState(() {
        _userPosts = posts;
        _isLoadingPosts = false;
      });
      _loadPopularity();
    } catch (e) {
      debugPrint('Error loading user posts: $e');
      if (mounted) {
        setState(() => _isLoadingPosts = false);
      }
    }
  }

  Future<void> _showEditPostDialog(PostModel post) async {
    if (!mounted) return;
    final controller = TextEditingController(text: post.content);

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_language == 'ar' ? 'تعديل المنشور' : 'Edit post'),
        content: TextField(
          controller: controller,
          maxLines: 6,
          textDirection: _language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          textAlign: _language == 'ar' ? TextAlign.right : TextAlign.left,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel', _language)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppLocalizations.translate('save', _language)),
          ),
        ],
      ),
    );

    if (shouldSave != true) return;

    try {
      await PostService.updatePost(postId: post.id, content: controller.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_language == 'ar' ? 'تم تعديل المنشور.' : 'Post updated.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadUserPosts();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _language == 'ar'
                ? 'فشل تعديل المنشور: ${e.toString()}'
                : 'Failed to update post: ${e.toString()}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _confirmDeletePost(PostModel post) async {
    if (!mounted) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.translate('confirm_delete', _language)),
        content: Text(
          _language == 'ar'
              ? 'هل أنت متأكد من حذف هذا المنشور؟ سيتم حذف كل التعليقات التابعة له.'
              : 'Are you sure you want to delete this post? All related comments will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel', _language)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(AppLocalizations.translate('delete', _language)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await PostService.deletePost(post.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_language == 'ar' ? 'تم حذف المنشور.' : 'Post deleted.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadUserPosts();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _language == 'ar'
                ? 'فشل حذف المنشور: ${e.toString()}'
                : 'Failed to delete post: ${e.toString()}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ===== Owner Comment Menu (edit/delete) =====
  Widget _buildOwnerCommentMenuButton(String postId, CommentModel comment) {
    return Builder(
      builder: (buttonContext) => IconButton(
        onPressed: () => _showOwnerCommentMenu(buttonContext, postId, comment),
        icon: const Icon(Icons.more_vert, color: AppTheme.primaryColor),
        splashRadius: 18,
        tooltip: _language == 'ar' ? 'خيارات' : 'Options',
      ),
    );
  }

  Future<void> _showEditCommentDialog(String postId, CommentModel comment) async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final controller = TextEditingController(text: comment.content);

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_language == 'ar' ? 'تعديل التعليق' : 'Edit comment'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          textDirection: _language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          textAlign: _language == 'ar' ? TextAlign.right : TextAlign.left,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel', _language)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppLocalizations.translate('save', _language)),
          ),
        ],
      ),
    );
    if (shouldSave != true) return;

    try {
      await PostService.updateComment(
        commentId: comment.id,
        content: controller.text,
      );
      if (!mounted) return;
      await _loadUserPosts();
      messenger.showSnackBar(
        SnackBar(
          content: Text(_language == 'ar' ? 'تم تعديل التعليق.' : 'Comment updated.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _language == 'ar'
                ? 'فشل تعديل التعليق: ${e.toString()}'
                : 'Failed to update comment: ${e.toString()}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _confirmDeleteComment(String postId, CommentModel comment) async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.translate('confirm_delete', _language)),
        content: Text(
          _language == 'ar'
              ? 'هل أنت متأكد من حذف هذا التعليق؟ سيتم حذف الردود التابعة له.'
              : 'Are you sure you want to delete this comment? Its replies will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel', _language)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(AppLocalizations.translate('delete', _language)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await PostService.deleteComment(comment.id);
      if (!mounted) return;
      await _loadUserPosts();
      messenger.showSnackBar(
        SnackBar(
          content: Text(_language == 'ar' ? 'تم حذف التعليق.' : 'Comment deleted.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _language == 'ar'
                ? 'فشل حذف التعليق: ${e.toString()}'
                : 'Failed to delete comment: ${e.toString()}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showOwnerCommentMenu(
    BuildContext buttonContext,
    String postId,
    CommentModel comment,
  ) async {
    final overlay =
        Overlay.of(buttonContext).context.findRenderObject() as RenderBox;
    final box = buttonContext.findRenderObject() as RenderBox;
    final position = RelativeRect.fromRect(
      Rect.fromPoints(
        box.localToGlobal(Offset.zero, ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );

    final action = await showMenu<String>(
      context: context,
      position: position,
      color: Colors.transparent,
      elevation: 0,
      items: [
        PopupMenuItem<String>(
          value: 'edit',
          padding: EdgeInsets.zero,
          child: _menuItem(
            label: _language == 'ar' ? 'تعديل التعليق' : 'Edit comment',
            icon: Icons.edit,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
          ),
        ),
        PopupMenuItem<String>(
          value: 'delete',
          padding: const EdgeInsets.only(top: 2),
          child: _menuItem(
            label: _language == 'ar' ? 'حذف التعليق' : 'Delete comment',
            icon: Icons.delete_outline,
            iconColor: const Color(0xFFFFE4E6),
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(14)),
          ),
        ),
      ],
    );

    if (action == 'edit') await _showEditCommentDialog(postId, comment);
    if (action == 'delete') await _confirmDeleteComment(postId, comment);
  }

  Widget _buildOwnerPostMenuButton(PostModel post) {
    return Builder(
      builder: (buttonContext) => IconButton(
        onPressed: () => _showOwnerPostMenu(buttonContext, post),
        icon: const Icon(Icons.more_vert, color: AppTheme.primaryColor),
        splashRadius: 20,
        tooltip: _language == 'ar' ? 'خيارات' : 'Options',
      ),
    );
  }

  Widget _menuItem({
    required String label,
    required IconData icon,
    required BorderRadius borderRadius,
    Color? iconColor,
  }) {
    return Container(
      width: 210,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: borderRadius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor ?? Colors.white, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showOwnerPostMenu(
    BuildContext buttonContext,
    PostModel post,
  ) async {
    final overlay =
        Overlay.of(buttonContext).context.findRenderObject() as RenderBox;
    final box = buttonContext.findRenderObject() as RenderBox;
    final position = RelativeRect.fromRect(
      Rect.fromPoints(
        box.localToGlobal(Offset.zero, ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );

    final action = await showMenu<String>(
      context: context,
      position: position,
      color: Colors.transparent,
      elevation: 0,
      items: [
        PopupMenuItem<String>(
          value: 'edit',
          padding: EdgeInsets.zero,
          child: _menuItem(
            label: AppLocalizations.translate('edit', _language),
            icon: Icons.edit,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
          ),
        ),
        PopupMenuItem<String>(
          value: 'delete',
          padding: const EdgeInsets.only(top: 2),
          child: _menuItem(
            label: AppLocalizations.translate('delete', _language),
            icon: Icons.delete_outline,
            iconColor: const Color(0xFFFFE4E6),
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(14)),
          ),
        ),
      ],
    );

    if (action == 'edit') await _showEditPostDialog(post);
    if (action == 'delete') await _confirmDeletePost(post);
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    setState(() => _language = language);
  }

  void _loadCVData() {
    if (widget.user.cvData != null) {
      setState(() {
        _hasCV = true;
        _fullNameController.text = widget.user.cvData!['fullName'] ?? '';
        _birthDateController.text = widget.user.cvData!['birthDate'] ?? '';

        final savedLocation = widget.user.cvData!['location'];
        // البيانات محفوظة بالعربية، نستخدمها مباشرة
        if (savedLocation != null) {
          _selectedLocation = savedLocation;
        } else {
          _selectedLocation = null;
        }

        _phoneController.text = widget.user.cvData!['phone'] ?? '';
        _bioController.text = widget.user.cvData!['bio'] ?? '';
        // البيانات محفوظة بالعربية
        _selectedUniversity = widget.user.cvData!['university'];
        _selectedMajor = widget.user.cvData!['major'];
      });
    }
  }

  Future<void> _pickProfileImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null && mounted) {
      setState(() {
        _profileImage = File(pickedFile.path);
      });
    }
  }

  Future<void> _pickAdditionalImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null && mounted) {
      setState(() {
        _additionalImages.add(File(pickedFile.path));
      });
    }
  }

  Future<void> _saveCV() async {
    if (!_formKey.currentState!.validate()) return;

    String? profileImageUrl = widget.user.profileImageUrl;

    if (_profileImage != null) {
      try {
        final fileName =
            '${widget.user.username}_${DateTime.now().millisecondsSinceEpoch}.jpg';

        await SupabaseConfig.client.storage
            .from('images')
            .upload('profile/$fileName', _profileImage!);

        profileImageUrl = SupabaseConfig.client.storage
            .from('images')
            .getPublicUrl('profile/$fileName');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    '${AppLocalizations.translate('error_uploading_image_msg', _language)}: $e')),
          );
        }
        return;
      }
    }

    final cvData = {
      'fullName': _fullNameController.text,
      'birthDate': _birthDateController.text,
      'location': _selectedLocation,
      'phone': _phoneController.text,
      'bio': _bioController.text,
      'university': _selectedUniversity,
      'major': _selectedMajor,
      'profileImagePath': _profileImage?.path,
      'additionalImagesPaths':
          _additionalImages.map((img) => img.path).toList(),
    };

    final updatedUser = widget.user.copyWith(
      cvData: cvData,
      viewsCount: widget.user.viewsCount,
      viewedBy: widget.user.viewedBy,
      favoritedBy: widget.user.favoritedBy,
      profileImageUrl: profileImageUrl,
    );

    await UserService.updateUser(updatedUser);

    if (mounted) {
      setState(() {
        _hasCV = true;
        _isEditing = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.translate('cv_saved', _language))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasCV && !_isEditing) {
      return Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.primaryGradient,
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                AppLocalizations.translate('no_cv_message', _language),
                style: TextStyle(
                  fontSize: 20,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _isEditing = true;
                });
              },
              icon: const Icon(Icons.add),
              label: Text(AppLocalizations.translate('create_cv', _language)),
              style: AppTheme.greenButtonStyle,
            ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: Column(
        children: [
          // Profile Card + High score badge (outside)
          Builder(
            builder: (context) {
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
              Stack(
                children: [
                  GestureDetector(
                    onTap: (_profileImage != null ||
                            (widget.user.profileImageUrl != null &&
                                widget.user.profileImageUrl!.isNotEmpty))
                        ? () {
                            if (_profileImage != null) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => FullScreenImageViewer(
                                    imageUrl: '',
                                    imageProvider: FileImage(_profileImage!),
                                  ),
                                ),
                              );
                            } else if (widget.user.profileImageUrl != null &&
                                widget.user.profileImageUrl!.isNotEmpty) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => FullScreenImageViewer(
                                    imageUrl: widget.user.profileImageUrl!,
                                    imageProvider: NetworkImage(
                                        widget.user.profileImageUrl!),
                                  ),
                                ),
                              );
                            }
                          }
                        : null,
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.grey[300],
                      backgroundImage: _profileImage != null
                          ? FileImage(_profileImage!) as ImageProvider
                          : (widget.user.profileImageUrl != null &&
                                  widget.user.profileImageUrl!.isNotEmpty
                              ? NetworkImage(widget.user.profileImageUrl!)
                                  as ImageProvider
                              : null),
                      child: _profileImage == null &&
                              (widget.user.profileImageUrl == null ||
                                  widget.user.profileImageUrl!.isEmpty)
                          ? const Icon(Icons.person, size: 40)
                          : null,
                    ),
                  ),
                  if (_isEditing || !_hasCV)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: AppTheme.primaryPurple,
                        child: IconButton(
                          icon: const Icon(Icons.camera_alt,
                              size: 12, color: Colors.white),
                          onPressed: _pickProfileImage,
                          padding: EdgeInsets.zero,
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
                      _fullNameController.text.isNotEmpty
                          ? _fullNameController.text
                          : (widget.user.username ?? 'موظف'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.user.userType == 'employee'
                          ? (widget.user.cvData?['major'] ?? '')
                          : '',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.trending_up_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${AppLocalizations.translate('popularity', _language)}: $_popularityScore',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.95),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_hasCV && !_isEditing)
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.white),
                  onPressed: () {
                    setState(() {
                      _isEditing = true;
                    });
                    _tabController.animateTo(1);
                  },
                  tooltip: AppLocalizations.translate('edit', _language),
                ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 18,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.trending_up_rounded,
                              size: 16, color: AppTheme.primaryColor),
                          const SizedBox(width: 6),
                          Text(
                            '$_popularityScore',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

        Container(
          color: Colors.white.withValues(alpha: 0.1),
          child: TabBar(
            controller: _tabController,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white.withValues(alpha: 0.6),
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: AppLocalizations.translate('personal_info', _language)),
              Tab(text: AppLocalizations.translate('cv', _language)),
              Tab(text: _language == 'ar' ? 'منشوراتي' : 'My posts'),
            ],
          ),
        ),

        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildPersonalInfoTab(),
              _buildCVTab(),
              _buildPostsTab(),
            ],
          ),
        ),
        ],
      ),
    );
  }

  Widget _buildPersonalInfoTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoSection(
              title: 'Personal Information',
              onEdit: _isEditing || !_hasCV
                  ? null
                  : () {
                      setState(() => _isEditing = true);
                    },
              children: [
                _buildInfoField(
                  'Username',
                  widget.user.username ?? 'بدون اسم',
                  showEditIcon: false,
                ),
                _buildInfoField(
                  'Email Address',
                  widget.user.email ?? 'بدون إيميل',
                  showEditIcon: false,
                ),
                _buildInfoField(
                  'Phone Number',
                  _phoneController.text.isNotEmpty
                      ? _phoneController.text
                      : (widget.user.cvData?['phone'] ?? '-'),
                  showEditIcon: _hasCV && !_isEditing,
                ),
                _buildInfoField(
                  'Location',
                  widget.user.cvData?['location'] ?? '-',
                  showEditIcon: _hasCV && !_isEditing,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCVTab() {
    final cvHeader = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: _language == 'ar'
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: Text(
                AppLocalizations.translate('cv', _language),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (_hasCV && !_isEditing) {
      return Column(
        children: [
          cvHeader,
          Expanded(child: _buildCVDisplayMode()),
        ],
      );
    }

    return Column(
      children: [
        cvHeader,
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 20),

            Stack(
              alignment: Alignment.center,
              children: [
                GestureDetector(
                  onTap: (_profileImage != null ||
                          (widget.user.profileImageUrl != null &&
                              widget.user.profileImageUrl!.isNotEmpty))
                      ? () {
                          if (_profileImage != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FullScreenImageViewer(
                                  imageUrl: '',
                                  imageProvider: FileImage(_profileImage!),
                                ),
                              ),
                            );
                          } else if (widget.user.profileImageUrl != null &&
                              widget.user.profileImageUrl!.isNotEmpty) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FullScreenImageViewer(
                                  imageUrl: widget.user.profileImageUrl!,
                                  imageProvider: NetworkImage(
                                      widget.user.profileImageUrl!),
                                ),
                              ),
                            );
                          }
                        }
                      : _pickProfileImage,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.primaryPurple,
                        width: 2,
                      ),
                    ),
                    child: _profileImage != null
                        ? ClipOval(
                            child: Image.file(
                              _profileImage!,
                              fit: BoxFit.cover,
                            ),
                          )
                        : (widget.user.profileImageUrl != null &&
                                widget.user.profileImageUrl!.isNotEmpty
                            ? ClipOval(
                                child: Image.network(
                                  widget.user.profileImageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Icon(
                                      Icons.person,
                                      size: 60,
                                      color: AppTheme.primaryPurple,
                                    );
                                  },
                                ),
                              )
                            : const Icon(
                                Icons.person,
                                size: 60,
                                color: AppTheme.primaryPurple,
                              )),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: _pickProfileImage,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryPurple,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.camera_alt,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _language == 'ar'
                  ? 'اضغط لإضافة صورة شخصية'
                  : 'Tap to add profile picture',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 30),

            Text(
              AppLocalizations.translate('personal_info', _language),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 15),

            TextFormField(
              controller: _fullNameController,
              textDirection:
                  _language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
              textAlign: _language == 'ar' ? TextAlign.right : TextAlign.left,
              keyboardType: TextInputType.name,
              enableSuggestions: true,
              autocorrect: true,
              decoration: AppTheme.inputDecorationWith(
                labelText: AppLocalizations.translate('full_name', _language),
                prefixIcon: Icons.person,
                fillColor: Colors.white,
              ),
              enabled: _isEditing || !_hasCV,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return AppLocalizations.translate('enter_email', _language)
                      .replaceAll('email', 'full name');
                }
                return null;
              },
            ),
            const SizedBox(height: 15),

            TextFormField(
              controller: _birthDateController,
              decoration: AppTheme.inputDecorationWith(
                labelText: AppLocalizations.translate('birth_date', _language),
                prefixIcon: Icons.calendar_today,
                fillColor: Colors.white,
              ),
              enabled: _isEditing || !_hasCV,
              readOnly: true,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              onTap: _isEditing || !_hasCV
                  ? () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now(),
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
                      if (date != null) {
                        _birthDateController.text =
                            '${date.day}/${date.month}/${date.year}';
                      }
                    }
                  : null,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return AppLocalizations.translate(
                      'select_birth_date', _language);
                }
                return null;
              },
            ),
            const SizedBox(height: 15),

            DropdownButtonFormField<String>(
              key: ValueKey('location_${_selectedLocation}_$_language'),
              initialValue: _selectedLocation,
              selectedItemBuilder: (context) {
                return UniversitiesData.getCities(_language).map((city) {
                  return Text(
                    city,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  );
                }).toList();
              },
              decoration: AppTheme.inputDecorationWith(
                labelText: AppLocalizations.translate('location', _language),
                prefixIcon: Icons.location_on,
                fillColor: Colors.white,
                hintText: AppLocalizations.translate('select_city', _language),
              ).copyWith(
                prefixIcon: const Icon(Icons.location_on, color: AppTheme.primaryColor, size: 11),
              ),
              items: UniversitiesData.getCities(_language).map((city) {
                // نحول المدينة المعروضة للعربية للحفظ
                final arabicCity = _language == 'ar'
                    ? city
                    : UniversitiesData.translateCity(city, 'ar') ?? city;
                return DropdownMenuItem(
                  value: arabicCity, // نحفظ بالعربية دائماً
                  child: Text(
                    city,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ), // نعرض حسب اللغة
                );
              }).toList(),
              onChanged: (_isEditing || !_hasCV)
                  ? (value) {
                      setState(() {
                        // value هو الاسم العربي المحفوظ
                        _selectedLocation = value;
                      });
                    }
                  : null,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return AppLocalizations.translate(
                      'enter_location', _language);
                }
                return null;
              },
              iconEnabledColor: AppTheme.primaryColor,
              dropdownColor: Colors.white,
              borderRadius: BorderRadius.circular(16),
              menuMaxHeight: 300,
              isExpanded: true,
            ),
            const SizedBox(height: 30),

            Text(
              AppLocalizations.translate('education', _language),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 15),

            DropdownButtonFormField<String>(
              key: ValueKey('university_${_selectedUniversity}_$_language'),
              initialValue: _selectedUniversity,
              selectedItemBuilder: (context) {
                return UniversitiesData.getUniversities(_language)
                    .map((university) {
                  return Text(university, overflow: TextOverflow.ellipsis);
                }).toList();
              },
              decoration: AppTheme.inputDecorationWith(
                labelText: AppLocalizations.translate('university', _language),
                prefixIcon: Icons.school,
                fillColor: Colors.white,
                hintText:
                    AppLocalizations.translate('select_university', _language),
              ).copyWith(
                prefixIcon: const Icon(Icons.school, color: AppTheme.primaryColor, size: 11),
                contentPadding: const EdgeInsets.fromLTRB(15, 16, 40, 16),
              ),
              items:
                  UniversitiesData.getUniversities(_language).map((university) {
                // نحول الجامعة المعروضة للعربية للحفظ
                final arabicUniversity = _language == 'ar'
                    ? university
                    : UniversitiesData.translateUniversity(university, 'ar') ??
                        university;
                return DropdownMenuItem(
                  value: arabicUniversity, // نحفظ بالعربية دائماً
                  child: Text(
                    university,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ), // نعرض حسب اللغة
                );
              }).toList(),
              onChanged: (_isEditing || !_hasCV)
                  ? (value) {
                      setState(() {
                        // value هو الاسم العربي المحفوظ
                        _selectedUniversity = value;
                        _selectedMajor = null;
                      });
                    }
                  : null,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return AppLocalizations.translate(
                      'select_university', _language);
                }
                return null;
              },
              iconEnabledColor: AppTheme.primaryColor,
              dropdownColor: Colors.white,
              borderRadius: BorderRadius.circular(16),
              menuMaxHeight: 300,
              isExpanded: true,
            ),
            const SizedBox(height: 15),

            if (_selectedUniversity != null)
              DropdownButtonFormField<String>(
                key: ValueKey(
                    'major_${_selectedUniversity}_${_selectedMajor}_$_language'),
                initialValue: _selectedMajor,
                selectedItemBuilder: (context) {
                  return UniversitiesData.getMajorsForUniversity(
                          _selectedUniversity!, _language)
                      .map((major) {
                    return Text(major, overflow: TextOverflow.ellipsis);
                  }).toList();
                },
                decoration: AppTheme.inputDecorationWith(
                  labelText: AppLocalizations.translate('major', _language),
                  prefixIcon: Icons.book,
                  fillColor: Colors.white,
                  hintText:
                      AppLocalizations.translate('select_major', _language),
                ).copyWith(
                  prefixIcon: const Icon(Icons.book, color: AppTheme.primaryColor, size: 11),
                  contentPadding: const EdgeInsets.fromLTRB(15, 16, 40, 16),
                ),
                items: UniversitiesData.getMajorsForUniversity(
                        _selectedUniversity!, _language)
                    .map((major) {
                  // نحول التخصص المعروض للعربية للحفظ
                  final arabicMajor = _language == 'ar'
                      ? major
                      : UniversitiesData.translateMajor(major, 'ar') ?? major;
                  return DropdownMenuItem(
                    value: arabicMajor, // نحفظ بالعربية دائماً
                    child: Text(
                      major,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ), // نعرض حسب اللغة
                  );
                }).toList(),
                onChanged: (_isEditing || !_hasCV)
                    ? (value) {
                        setState(() {
                          // value هو الاسم العربي المحفوظ
                          _selectedMajor = value;
                        });
                      }
                    : null,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return AppLocalizations.translate(
                        'select_major', _language);
                  }
                  return null;
                },
                iconEnabledColor: AppTheme.primaryColor,
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(16),
                menuMaxHeight: 300,
                isExpanded: true,
              ),
            const SizedBox(height: 30),

            Text(
              AppLocalizations.translate('contact_info', _language),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 15),

            TextFormField(
              controller: _phoneController,
              textDirection:
                  _language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
              textAlign: _language == 'ar' ? TextAlign.right : TextAlign.left,
              decoration: AppTheme.inputDecorationWith(
                labelText: AppLocalizations.translate('phone', _language),
                prefixIcon: Icons.phone,
                fillColor: Colors.white,
              ),
              enabled: _isEditing || !_hasCV,
              keyboardType: TextInputType.phone,
              style: const TextStyle(
                color: Colors.black,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return AppLocalizations.translate('enter_phone', _language);
                }
                return null;
              },
            ),
            const SizedBox(height: 30),

            Text(
              AppLocalizations.translate('bio', _language),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),

            TextFormField(
              controller: _bioController,
              textDirection:
                  _language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
              textAlign: _language == 'ar' ? TextAlign.right : TextAlign.left,
              keyboardType: TextInputType.multiline,
              enableSuggestions: true,
              autocorrect: true,
              decoration: AppTheme.inputDecorationWith(
                labelText: AppLocalizations.translate('write_bio', _language),
                fillColor: Colors.white,
              ).copyWith(
                alignLabelWithHint: true,
              ),
              enabled: _isEditing || !_hasCV,
              maxLines: 5,
              style: const TextStyle(
                color: Color(0xFF1F2937),
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return AppLocalizations.translate('enter_bio', _language);
                }
                return null;
              },
            ),
            const SizedBox(height: 30),

            if (_isEditing || !_hasCV) ...[
              Text(
                AppLocalizations.translate('additional', _language),
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),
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
                child: ElevatedButton.icon(
                  onPressed: _pickAdditionalImage,
                  icon: const Icon(Icons.add_photo_alternate,
                      color: Colors.white),
                  label: Text(
                    AppLocalizations.translate('add_image', _language),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],

            if (_additionalImages.isNotEmpty)
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _additionalImages.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Stack(
                        children: [
                          Image.file(
                            _additionalImages[index],
                            width: 100,
                            height: 100,
                            fit: BoxFit.cover,
                          ),
                          if (_isEditing || !_hasCV)
                            Positioned(
                              top: 0,
                              right: 0,
                              child: IconButton(
                                icon:
                                    const Icon(Icons.close, color: Colors.red),
                                onPressed: () {
                                  setState(() {
                                    _additionalImages.removeAt(index);
                                  });
                                },
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 30),

            // الأزرار
            if (_isEditing || !_hasCV)
              Row(
                children: [
                  Expanded(
                    child: Container(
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
                        onPressed: _saveCV,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          AppLocalizations.translate('submit', _language),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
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
                  onPressed: () {
                    setState(() {
                      _isEditing = true;
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 30, vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    AppLocalizations.translate('edit', _language),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCVDisplayMode() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 20),
          Stack(
            alignment: Alignment.center,
            children: [
              GestureDetector(
                onTap: (_profileImage != null ||
                        (widget.user.profileImageUrl != null &&
                            widget.user.profileImageUrl!.isNotEmpty))
                    ? () {
                        if (_profileImage != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => FullScreenImageViewer(
                                imageUrl: '',
                                imageProvider: FileImage(_profileImage!),
                              ),
                            ),
                          );
                        } else if (widget.user.profileImageUrl != null &&
                            widget.user.profileImageUrl!.isNotEmpty) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => FullScreenImageViewer(
                                imageUrl: widget.user.profileImageUrl!,
                                imageProvider:
                                    NetworkImage(widget.user.profileImageUrl!),
                              ),
                            ),
                          );
                        }
                      }
                    : null,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.primaryPurple,
                      width: 2,
                    ),
                  ),
                  child: _profileImage != null
                      ? ClipOval(
                          child: Image.file(
                            _profileImage!,
                            fit: BoxFit.cover,
                          ),
                        )
                      : (widget.user.profileImageUrl != null &&
                              widget.user.profileImageUrl!.isNotEmpty
                          ? ClipOval(
                              child: Image.network(
                                widget.user.profileImageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return const Icon(
                                    Icons.person,
                                    size: 60,
                                    color: AppTheme.primaryPurple,
                                  );
                                },
                              ),
                            )
                          : const Icon(
                              Icons.person,
                              size: 60,
                              color: AppTheme.primaryPurple,
                            )),
                ),
              ),
              // Popularity badge (inside CV tab)
              Positioned(
                top: 2,
                left: _language == 'ar' ? 2 : null,
                right: _language == 'ar' ? null : 2,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
            ],
          ),
          const SizedBox(height: 20),
          Card(
            color: Colors.blue[50],
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_language == 'ar') ...[
                    Text(
                      '${AppLocalizations.translate('views_count', _language)}: ${widget.user.viewsCount}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(Icons.visibility, color: Colors.blue),
                  ] else ...[
                    const Icon(Icons.visibility, color: Colors.blue),
                    const SizedBox(width: 10),
                    Text(
                      '${AppLocalizations.translate('views_count', _language)}: ${widget.user.viewsCount}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 30),
          _buildDisplaySection(
            title: AppLocalizations.translate('personal_info', _language),
            icon: Icons.person,
            children: [
              _buildDisplayItem(
                label: AppLocalizations.translate('full_name', _language),
                value: _fullNameController.text.isNotEmpty
                    ? _fullNameController.text
                    : (widget.user.username ?? 'موظف'),
                icon: Icons.person,
              ),
              _buildDisplayItem(
                label: AppLocalizations.translate('birth_date', _language),
                value: _birthDateController.text.isNotEmpty
                    ? _birthDateController.text
                    : '-',
                icon: Icons.calendar_today,
              ),
              _buildDisplayItem(
                label: AppLocalizations.translate('location', _language),
                value: _selectedLocation ?? '-',
                icon: Icons.location_on,
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildDisplaySection(
            title: AppLocalizations.translate('education', _language),
            icon: Icons.school,
            children: [
              _buildDisplayItem(
                label: AppLocalizations.translate('university', _language),
                value: _selectedUniversity ?? '-',
                icon: Icons.school,
              ),
              _buildDisplayItem(
                label: AppLocalizations.translate('major', _language),
                value: _selectedMajor ?? '-',
                icon: Icons.book,
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildDisplaySection(
            title: AppLocalizations.translate('contact_info', _language),
            icon: Icons.phone,
            children: [
              _buildDisplayItem(
                label: AppLocalizations.translate('phone', _language),
                value: _phoneController.text.isNotEmpty
                    ? _phoneController.text
                    : '-',
                icon: Icons.phone,
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_bioController.text.isNotEmpty)
            _buildDisplaySection(
              title: AppLocalizations.translate('bio', _language),
              icon: Icons.description,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _bioController.text,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF1F2937),
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 20),
          if (_additionalImages.isNotEmpty)
            _buildDisplaySection(
              title: AppLocalizations.translate('additional', _language),
              icon: Icons.photo_library,
              children: [
                SizedBox(
                  height: 150,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _additionalImages.length,
                    itemBuilder: (context, index) {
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
                                      child: Image.file(
                                        _additionalImages[index],
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                    Positioned(
                                      top: 10,
                                      right: 10,
                                      child: IconButton(
                                        icon: const Icon(Icons.close,
                                            color: Colors.white, size: 30),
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
                            child: Image.file(
                              _additionalImages[index],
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
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildDisplaySection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppTheme.primaryPurple, size: 24),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F2937),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDisplayItem({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.primaryPurple, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B7280),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF1F2937),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoSection({
    required String title,
    required List<Widget> children,
    VoidCallback? onEdit,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.lightGrey,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.translate('personal_info', _language),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoField(String label, String value,
      {bool showEditIcon = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B7280),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF1F2937),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (showEditIcon)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: GestureDetector(
                onTap: () {
                  setState(() => _isEditing = true);
                  _tabController.animateTo(1);
                },
                child: const Icon(
                  Icons.edit,
                  size: 18,
                  color: Color(0xFF6B46C1),
                ),
              ),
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
        children: [
          if (_isLoadingPosts)
            const Padding(
              padding: EdgeInsets.all(20.0),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_userPosts.isEmpty)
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
            )
          else
            ..._userPosts.map((post) => _buildPostCard(post)),
        ],
      ),
    );
  }

  Widget _buildPostCard(PostModel post) {
    return FutureBuilder<UserModel?>(
      future: UserService.getCurrentUser(),
      builder: (context, currentUserSnapshot) {
        final currentUsername =
            currentUserSnapshot.data?.username ?? widget.user.username;
        final isOwner = currentUserSnapshot.hasData &&
            currentUserSnapshot.data?.username != null &&
            currentUserSnapshot.data!.username == post.authorUsername;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: AppTheme.cardDecoration,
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
                          if (isOwner)
                            _buildOwnerPostMenuButton(post),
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
                                final uname = currentUsername;
                                final wasLikedBefore = post.likedBy.contains(uname);
                                final wasDislikedBefore =
                                    post.dislikedBy.contains(uname);
                                // تحديث الحالة محلياً فوراً
                                setState(() {
                                  final postIndex = _userPosts
                                      .indexWhere((p) => p.id == post.id);
                                  if (postIndex != -1) {
                                    final updatedPost = _userPosts[postIndex];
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
                                    _userPosts[postIndex] = PostModel(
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
                                    _loadUserPosts();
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
                                final uname = currentUsername;
                                final wasLikedBefore = post.likedBy.contains(uname);
                                final wasDislikedBefore =
                                    post.dislikedBy.contains(uname);
                                // تحديث الحالة محلياً فوراً
                                setState(() {
                                  final postIndex = _userPosts
                                      .indexWhere((p) => p.id == post.id);
                                  if (postIndex != -1) {
                                    final updatedPost = _userPosts[postIndex];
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
                                    _userPosts[postIndex] = PostModel(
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
                                    _loadUserPosts();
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
                                  await _loadUserPosts();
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
        final currentUser = snapshot.data ?? widget.user;
        final isLiked = currentUser.username != null &&
            comment.likedBy.contains(currentUser.username!);
        final isDisliked = currentUser.username != null &&
            comment.dislikedBy.contains(currentUser.username!);
        final isOwnerComment = currentUser.username != null &&
            currentUser.username == comment.authorUsername &&
            currentUser.userType == comment.authorType;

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
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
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
                        ),
                        if (isOwnerComment)
                          _buildOwnerCommentMenuButton(postId, comment),
                      ],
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
                                    final postIndex = _userPosts
                                        .indexWhere((p) => p.id == postId);
                                    if (postIndex != -1) {
                                      final post = _userPosts[postIndex];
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
                                      _userPosts[postIndex] = PostModel(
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
                                    final postIndex = _userPosts
                                        .indexWhere((p) => p.id == postId);
                                    if (postIndex != -1) {
                                      final post = _userPosts[postIndex];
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
                                      _userPosts[postIndex] = PostModel(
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
    _userUpdatesSub?.cancel();
    _userUpdatesSub = null;
    _tabController.dispose();
    _fullNameController.dispose();
    _birthDateController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    super.dispose();
  }
}
