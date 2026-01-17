import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';
import 'dart:io';
import '../models/user_model.dart';
import '../models/post_model.dart';
import '../services/user_service.dart';
import '../services/post_service.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../utils/universities_data.dart';
import '../widgets/full_screen_image_viewer.dart';
import '../widgets/bot_icon.dart';
import '../config/supabase_config.dart';
import 'cv_detail_screen.dart';
import 'chat_screen.dart';
import 'chatbot_screen.dart';

class CompanyProfileScreen extends StatefulWidget {
  final UserModel company;

  const CompanyProfileScreen({super.key, required this.company});

  @override
  State<CompanyProfileScreen> createState() => _CompanyProfileScreenState();
}

class _CompanyProfileScreenState extends State<CompanyProfileScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _companyNameController = TextEditingController();
  File? _companyImage;
  String? _imageUrl;
  final List<File> _bioImages = []; // صور البايو
  List<String> _bioImageUrls = []; // روابط صور البايو المحفوظة
  String? _selectedLocation; // موقع الشركة
  bool _isLoading = false;
  bool _isOwner = false; // هل المستخدم الحالي هو صاحب الشركة؟
  bool _isEditing = false; // حالة التعديل
  String _language = 'ar';
  List<PostModel> _userPosts = [];
  bool _isLoadingPosts = false;
  late TabController _tabController;
  bool _isFavorite = false;
  bool _isViewed = false;
  int _viewsCount = 0;
  final Map<String, bool> _showAllComments =
      {}; // لتتبع أي منشور يعرض جميع التعليقات
  final Map<String, bool> _showComments = {}; // لتتبع أي منشور يعرض التعليقات
  final Map<String, bool> _showFullPost = {}; // لتتبع أي منشور يعرض النص الكامل
  StreamSubscription<UserModel>? _userUpdatesSub;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadLanguage();
    _loadCompanyData();
    _loadUserPosts();
    _viewsCount = widget.company.viewsCount;
    _markAsViewed();
    _loadStatus();

    _userUpdatesSub = UserService.userUpdates.stream.listen((u) {
      final sameCompany =
          widget.company.username != null && widget.company.username == u.username;
      if (!sameCompany) return;

      final newDesc = u.companyDescription ?? '';
      if (newDesc != _descriptionController.text) {
        if (!mounted) return;
        setState(() {
          _descriptionController.text = newDesc;
        });
      }
    });
  }

  Future<void> _loadUserPosts() async {
    if (mounted) {
      setState(() => _isLoadingPosts = true);
    }
    try {
      if (widget.company.username == null) {
        if (mounted) {
          setState(() {
            _isLoadingPosts = false;
          });
        }
        return;
      }
      final posts =
          await PostService.getPostsByUsername(widget.company.username!);
      if (mounted) {
        setState(() {
          _userPosts = posts;
          _isLoadingPosts = false;
        });
      }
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
          textDirection:
              _language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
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
          content:
              Text(_language == 'ar' ? 'تم تعديل المنشور.' : 'Post updated.'),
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
          content:
              Text(_language == 'ar' ? 'تم حذف المنشور.' : 'Post deleted.'),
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

  Future<void> _showEditCommentDialog(
      String postId, CommentModel comment) async {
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
          textDirection:
              _language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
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
          content: Text(
              _language == 'ar' ? 'تم تعديل التعليق.' : 'Comment updated.'),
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

  Future<void> _confirmDeleteComment(
      String postId, CommentModel comment) async {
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
          content:
              Text(_language == 'ar' ? 'تم حذف التعليق.' : 'Comment deleted.'),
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
    if (mounted) {
      setState(() => _language = language);
    }
  }

  Future<void> _loadStatus() async {
    final currentUser = await UserService.getCurrentUser();
    if (currentUser == null) return;
    if (widget.company.username == null || currentUser.username == null) {
      if (mounted) {
        setState(() {
          _isFavorite = false;
          _isViewed = false;
          _viewsCount = widget.company.viewsCount;
        });
      }
      return;
    }

    // للشركات: نتحقق إذا كان المستخدم الحالي (موظف) أضاف الشركة للمفضلة
    // favoriteCVs في حساب الموظف تحتوي على usernames الشركات المفضلة
    final currentUserData =
        await UserService.getUserByUsername(currentUser.username!);
    final favorite =
        currentUserData?.favoriteCVs.contains(widget.company.username!) ??
            false;

    // للتحقق من المشاهدة: نتحقق إذا كان المستخدم الحالي موجود في viewedBy للشركة
    final viewed = await UserService.isCVViewed(
      widget.company.username!,
      currentUser.username!,
    );

    final updatedCompany =
        await UserService.getUserByUsername(widget.company.username!);

    if (mounted) {
      setState(() {
        _isFavorite = favorite;
        _isViewed = viewed;
        if (updatedCompany != null) {
          _viewsCount = updatedCompany.viewsCount;
        } else {
          _viewsCount = widget.company.viewsCount;
        }
      });
    }

    // تحديث عدد القراءات بعد تحميل الحالة
    if (mounted && widget.company.username != null) {
      final latestCompany =
          await UserService.getUserByUsername(widget.company.username!);
      if (latestCompany != null && mounted) {
        setState(() {
          _viewsCount = latestCompany.viewsCount;
        });
      }
    }
  }

  Future<void> _markAsViewed() async {
    final currentUser = await UserService.getCurrentUser();
    if (currentUser == null ||
        widget.company.username == null ||
        currentUser.username == null ||
        currentUser.username == widget.company.username) {
      return;
    }

    try {
      final updatedCount = await UserService.markProfileAsViewed(
        targetUsername: widget.company.username!,
        viewerUsername: currentUser.username!,
      );

      if (!mounted) return;

      setState(() {
        _isViewed = true;
        if (updatedCount != null) {
          _viewsCount = updatedCount;
        }
      });
    } catch (e) {
      debugPrint('Error in _markAsViewed: $e');
    }
  }

  Future<void> _toggleFavorite() async {
    final currentUser = await UserService.getCurrentUser();
    if (currentUser == null ||
        widget.company.username == null ||
        currentUser.username == null ||
        currentUser.username == widget.company.username) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'لا يمكن إضافة الشركة للمفضلة',
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    try {
      final currentUserData =
          await UserService.getUserByUsername(currentUser.username!);
      if (currentUserData == null) return;

      final isFavorite =
          currentUserData.favoriteCVs.contains(widget.company.username!);
      final updatedFavoriteCVs = isFavorite
          ? currentUserData.favoriteCVs
              .where((u) => u != widget.company.username!)
              .toList()
          : [...currentUserData.favoriteCVs, widget.company.username!];

      // تحديث قائمة المفضلة للمستخدم الحالي
      await SupabaseConfig.client.from('users').update({
        'favorite_cvs': updatedFavoriteCVs,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('username', currentUser.username!);

      // تحديث قائمة favoritedBy للشركة
      final companyData =
          await UserService.getUserByUsername(widget.company.username!);
      if (companyData != null) {
        final updatedFavoritedBy = isFavorite
            ? companyData.favoritedBy
                .where((u) => u != currentUser.username!)
                .toList()
            : [...companyData.favoritedBy, currentUser.username!];

        await SupabaseConfig.client.from('users').update({
          'favorited_by': updatedFavoritedBy,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('username', widget.company.username!);
      }

      final wasFavorite = _isFavorite;
      await _loadStatus();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              !isFavorite
                  ? AppLocalizations.translate('added_to_favorites', _language)
                  : AppLocalizations.translate(
                      'removed_from_favorites', _language),
            ),
            backgroundColor: !isFavorite ? Colors.green : Colors.orange,
            duration: const Duration(seconds: 2),
          ),
        );
      }

      if (wasFavorite && !_isFavorite && mounted) {
        Navigator.pop(context, 'removed');
      }
    } catch (e) {
      debugPrint('Error toggling favorite company: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _loadCompanyData() async {
    final currentUser = await UserService.getCurrentUser();
    if (currentUser != null) {
      final isOwner = currentUser.username == widget.company.username;
      setState(() {
        _isOwner = isOwner;
        if (isOwner) {
          // إذا كان صاحب الشركة، نحمّل بياناته
          _descriptionController.text = currentUser.companyDescription ?? '';
          _imageUrl = currentUser.companyImageUrl;
          // تحميل صور البايو من cvData إذا كانت موجودة
          if (currentUser.cvData != null &&
              currentUser.cvData!['bioImages'] != null) {
            _bioImageUrls = List<String>.from(currentUser.cvData!['bioImages']);
          }
          // تحميل موقع الشركة من cvData
          if (currentUser.cvData != null &&
              currentUser.cvData!['location'] != null) {
            _selectedLocation = currentUser.cvData!['location'];
          }
          // تحميل اسم الشركة من cvData
          if (currentUser.cvData != null &&
              currentUser.cvData!['companyName'] != null) {
            _companyNameController.text = currentUser.cvData!['companyName'];
          }
        } else {
          // إذا كان زائر، نعرض بيانات الشركة المعروضة
          _descriptionController.text = widget.company.companyDescription ?? '';
          _imageUrl = widget.company.companyImageUrl;
          // تحميل صور البايو من cvData إذا كانت موجودة
          if (widget.company.cvData != null &&
              widget.company.cvData!['bioImages'] != null) {
            _bioImageUrls =
                List<String>.from(widget.company.cvData!['bioImages']);
          }
          // تحميل موقع الشركة من cvData
          if (widget.company.cvData != null &&
              widget.company.cvData!['location'] != null) {
            _selectedLocation = widget.company.cvData!['location'];
          }
          // تحميل اسم الشركة من cvData
          if (widget.company.cvData != null &&
              widget.company.cvData!['companyName'] != null) {
            _companyNameController.text = widget.company.cvData!['companyName'];
          }
        }
      });
    } else {
      // إذا لم يكن هناك مستخدم حالي (زائر)، نعرض بيانات الشركة المعروضة
      setState(() {
        _isOwner = false;
        _descriptionController.text = widget.company.companyDescription ?? '';
        _imageUrl = widget.company.companyImageUrl;
        // تحميل صور البايو من cvData إذا كانت موجودة
        if (widget.company.cvData != null &&
            widget.company.cvData!['bioImages'] != null) {
          _bioImageUrls =
              List<String>.from(widget.company.cvData!['bioImages']);
        }
        // تحميل موقع الشركة من cvData
        if (widget.company.cvData != null &&
            widget.company.cvData!['location'] != null) {
          _selectedLocation = widget.company.cvData!['location'];
        }
        // تحميل اسم الشركة من cvData
        if (widget.company.cvData != null &&
            widget.company.cvData!['companyName'] != null) {
          _companyNameController.text = widget.company.cvData!['companyName'];
        }
      });
    }
  }

  Future<void> _pickBioImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null && mounted) {
      setState(() {
        _bioImages.add(File(pickedFile.path));
      });
    }
  }

  Future<String?> _uploadImage() async {
    if (_companyImage == null) return null;

    try {
      final fileName =
          '${widget.company.username}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final fileBytes = await _companyImage!.readAsBytes();

      // التحقق من حجم الملف (حد أقصى 5MB)
      if (fileBytes.length > 5 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  AppLocalizations.translate('image_too_large', _language)),
              backgroundColor: Colors.red,
            ),
          );
        }
        return null;
      }

      // رفع الصورة إلى Supabase Storage (استخدام bucket موحد)
      await SupabaseConfig.client.storage
          .from('images')
          .upload('company/$fileName', _companyImage!);

      // الحصول على رابط الصورة
      final imageUrl = SupabaseConfig.client.storage
          .from('images')
          .getPublicUrl('company/$fileName');

      return imageUrl;
    } catch (e) {
      debugPrint('Error uploading image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '${AppLocalizations.translate('error_uploading_image', _language)}: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
      return null;
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      String? uploadedImageUrl = _imageUrl;

      // رفع الصورة إذا تم اختيار واحدة جديدة
      if (_companyImage != null) {
        uploadedImageUrl = await _uploadImage();
        if (uploadedImageUrl == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content: Text(AppLocalizations.translate(
                      'error_uploading_image', _language))),
            );
            setState(() => _isLoading = false);
          }
          return;
        }
      }

      // رفع صور البايو
      List<String> uploadedBioImageUrls = List.from(_bioImageUrls);
      for (var bioImage in _bioImages) {
        try {
          final fileName =
              '${widget.company.username}_bio_${DateTime.now().millisecondsSinceEpoch}.jpg';
          await SupabaseConfig.client.storage
              .from('images')
              .upload('company/bio/$fileName', bioImage);

          final bioImageUrl = SupabaseConfig.client.storage
              .from('images')
              .getPublicUrl('company/bio/$fileName');

          uploadedBioImageUrls.add(bioImageUrl);
        } catch (e) {
          debugPrint('Error uploading bio image: $e');
        }
      }

      // تحديث بيانات الشركة
      final currentCompany = await UserService.getCurrentUser();
      if (!mounted) return;

      // إضافة صور البايو والموقع واسم الشركة إلى cvData
      final updatedCvData = currentCompany?.cvData ?? {};
      updatedCvData['bioImages'] = uploadedBioImageUrls;
      if (_selectedLocation != null) {
        updatedCvData['location'] = _selectedLocation;
      }
      if (_companyNameController.text.isNotEmpty) {
        updatedCvData['companyName'] = _companyNameController.text.trim();
      }

      if (currentCompany != null) {
        final updatedCompany = currentCompany.copyWith(
          companyImageUrl: uploadedImageUrl,
          companyDescription: _descriptionController.text.trim(),
          cvData: updatedCvData,
        );

        await UserService.updateUser(updatedCompany);

        // مسح قائمة الصور المحلية بعد الرفع الناجح
        if (mounted) {
          setState(() {
            _bioImages.clear();
          });
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    AppLocalizations.translate('profile_updated', _language))),
          );
          // تحديث البيانات وإخفاء وضع التعديل
          await _loadCompanyData();
          if (mounted) {
            setState(() {
              _isEditing = false;
            });
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  '${AppLocalizations.translate('error_msg', _language)}: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _userUpdatesSub?.cancel();
    _userUpdatesSub = null;
    _tabController.dispose();
    _descriptionController.dispose();
    _companyNameController.dispose();
    super.dispose();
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
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            // زر المفضلة (القلب) والعين - للجميع إذا كان هناك username
            if (widget.company.username != null && !_isOwner)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      _isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: _isFavorite ? Colors.red : Colors.white,
                    ),
                    onPressed: _toggleFavorite,
                    tooltip: _isFavorite
                        ? AppLocalizations.translate(
                            'remove_from_favorites', _language)
                        : AppLocalizations.translate(
                            'add_to_favorites', _language),
                  ),
                  // أيقونة المشاهدات (عين) مع عدد المشاهدات
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
                  ),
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
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: Stack(
                children: [
                  Column(
                    children: [
                      Row(
                        children: [
                          Stack(
                            children: [
                              GestureDetector(
                                onTap: (_companyImage != null ||
                                        (_imageUrl != null &&
                                            _imageUrl!.isNotEmpty))
                                    ? () {
                                        if (_companyImage != null) {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  FullScreenImageViewer(
                                                imageUrl: '',
                                                imageProvider:
                                                    FileImage(_companyImage!),
                                              ),
                                            ),
                                          );
                                        } else if (_imageUrl != null &&
                                            _imageUrl!.isNotEmpty) {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  FullScreenImageViewer(
                                                imageUrl: _imageUrl!,
                                                imageProvider:
                                                    NetworkImage(_imageUrl!),
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    : null,
                                child: CircleAvatar(
                                  radius: 40,
                                  backgroundColor: Colors.grey[300],
                                  backgroundImage: _companyImage != null
                                      ? FileImage(_companyImage!)
                                      : (_imageUrl != null &&
                                              _imageUrl!.isNotEmpty
                                          ? NetworkImage(_imageUrl!)
                                              as ImageProvider
                                          : null),
                                  child: _companyImage == null &&
                                          (_imageUrl == null ||
                                              _imageUrl!.isEmpty)
                                      ? const Icon(Icons.business,
                                          size: 40, color: Colors.grey)
                                      : null,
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
                                  _getCompanyDisplayName().isNotEmpty
                                      ? _getCompanyDisplayName()
                                      : AppLocalizations.translate(
                                          'company_profile', _language),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                // أيقونة المحادثة (للموظفين فقط)
                                FutureBuilder<UserModel?>(
                                  future: UserService.getCurrentUser(),
                                  builder: (context, snapshot) {
                                    final currentUser = snapshot.data;
                                    if (currentUser != null &&
                                        currentUser.userType == 'employee' &&
                                        !_isOwner &&
                                        widget.company.username != null &&
                                        currentUser.username != null &&
                                        currentUser.username !=
                                            widget.company.username) {
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(top: 8.0),
                                        child: IconButton(
                                          onPressed: () {
                                            if (mounted && context.mounted) {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      ChatScreen(
                                                    currentUser: currentUser,
                                                    otherUser: widget.company,
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                          icon: const Icon(
                                            Icons.chat,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                          tooltip: AppLocalizations.translate(
                                              'chat', _language),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                        ),
                                      );
                                    }
                                    return const SizedBox.shrink();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (_isOwner && !_isEditing)
                    Positioned(
                      right: _language == 'en' ? 0 : null,
                      left: _language == 'ar' ? 0 : null,
                      top: 0,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit,
                                color: Colors.white, size: 20),
                            onPressed: () {
                              setState(() {
                                _isEditing = true;
                              });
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
                                color:
                                    _isViewed ? Colors.yellow : Colors.white70,
                                size: 16,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '$_viewsCount',
                                style: TextStyle(
                                  color: _isViewed
                                      ? Colors.yellow
                                      : Colors.white70,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Container(
              color: Colors.white.withValues(alpha: 0.1),
              child: TabBar(
                controller: _tabController,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white.withValues(alpha: 0.6),
                indicatorColor: Colors.white,
                tabs: [
                  Tab(
                      text: AppLocalizations.translate(
                          'company_profile', _language)),
                  Tab(
                    text: _isOwner
                        ? (_language == 'ar' ? 'منشوراتي' : 'My posts')
                        : AppLocalizations.translate('posts', _language),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildProfileTab(),
                  _buildPostsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getCompanyDisplayName() {
    return widget.company.cvData?['companyName']?.toString() ?? '';
  }

  Widget _buildProfileTab() {
    final companyData = {
      'name': _getCompanyDisplayName(),
      'location': _selectedLocation,
      'bio': _descriptionController.text,
      'bioImages': _bioImageUrls,
    };

    if (_isOwner && _isEditing) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _companyNameController,
                decoration: AppTheme.inputDecorationWith(
                  labelText: _language == 'ar' ? 'اسم الشركة' : 'Company Name',
                  prefixIcon: Icons.business,
                  fillColor: Colors.white,
                ).copyWith(
                  prefixIcon: const Icon(Icons.business,
                      color: AppTheme.primaryColor, size: 11),
                ),
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return _language == 'ar'
                        ? 'الرجاء إدخال اسم الشركة'
                        : 'Please enter company name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 15),

              // موقع الشركة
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
                  hintText:
                      AppLocalizations.translate('select_city', _language),
                ).copyWith(
                  prefixIcon: const Icon(Icons.location_on,
                      color: AppTheme.primaryColor, size: 11),
                ),
                items: UniversitiesData.getCities(_language).map((city) {
                  final arabicCity = _language == 'ar'
                      ? city
                      : UniversitiesData.translateCity(city, 'ar') ?? city;
                  return DropdownMenuItem(
                    value: arabicCity,
                    child: Text(
                      city,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedLocation = value;
                  });
                },
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                iconEnabledColor: AppTheme.primaryColor,
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(16),
                menuMaxHeight: 300,
                isExpanded: true,
              ),
              const SizedBox(height: 30),
              Text(
                AppLocalizations.translate('bio', _language),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 15),
              TextFormField(
                controller: _descriptionController,
                maxLines: 6,
                textDirection:
                    _language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                textAlign: _language == 'ar' ? TextAlign.right : TextAlign.left,
                keyboardType: TextInputType.multiline,
                enableSuggestions: true,
                autocorrect: true,
                decoration: AppTheme.inputDecorationWith(
                  labelText: AppLocalizations.translate('bio', _language),
                  prefixIcon: Icons.description,
                  fillColor: Colors.white,
                  hintText: AppLocalizations.translate(
                      'company_description_hint', _language),
                ),
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return AppLocalizations.translate(
                        'description_required', _language);
                  }
                  if (value.trim().length < 10) {
                    return AppLocalizations.translate(
                        'description_too_short', _language);
                  }
                  return null;
                },
              ),
              const SizedBox(height: 30),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ElevatedButton.icon(
                    onPressed: _pickBioImage,
                    icon: const Icon(Icons.add_photo_alternate,
                        color: Colors.white),
                    label: Text(
                      AppLocalizations.translate('add_image', _language),
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              if (_bioImages.isNotEmpty || _bioImageUrls.isNotEmpty)
                SizedBox(
                  height: 150,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _bioImages.length + _bioImageUrls.length,
                    itemBuilder: (context, index) {
                      if (index < _bioImages.length) {
                        return Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(
                                  _bioImages[index],
                                  width: 150,
                                  height: 150,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: IconButton(
                                  icon: const Icon(Icons.close,
                                      color: Colors.red, size: 20),
                                  onPressed: () {
                                    setState(() {
                                      _bioImages.removeAt(index);
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        );
                      } else {
                        final urlIndex = index - _bioImages.length;
                        return Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Stack(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          FullScreenImageViewer(
                                        imageUrl: _bioImageUrls[urlIndex],
                                      ),
                                    ),
                                  );
                                },
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    _bioImageUrls[urlIndex],
                                    width: 150,
                                    height: 150,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        width: 150,
                                        height: 150,
                                        color: Colors.grey[300],
                                        child: const Icon(Icons.broken_image),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: IconButton(
                                  icon: const Icon(Icons.close,
                                      color: Colors.red, size: 20),
                                  onPressed: () {
                                    setState(() {
                                      _bioImageUrls.removeAt(urlIndex);
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                    },
                  ),
                ),
              const SizedBox(height: 30),

              // زر الحفظ
              ElevatedButton(
                onPressed: _isLoading ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        AppLocalizations.translate('save', _language),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    } else {
      return _buildDisplayProfileTab(companyData);
    }
  }

  Widget _buildDisplayProfileTab(Map<String, dynamic> companyData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSection(
            AppLocalizations.translate('company_profile', _language),
            [
              _buildInfoRow(
                _language == 'ar' ? 'اسم الشركة' : 'Company Name',
                companyData['name']?.toString().isNotEmpty == true
                    ? companyData['name'] as String
                    : AppLocalizations.translate('not_specified', _language),
              ),
              _buildInfoRow(
                AppLocalizations.translate('location', _language),
                companyData['location'] ??
                    AppLocalizations.translate('not_specified', _language),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildSection(
            AppLocalizations.translate('bio', _language),
            [
              Text(
                companyData['bio']?.isNotEmpty == true
                    ? companyData['bio'] as String
                    : AppLocalizations.translate('no_bio', _language),
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (companyData['bioImages'] != null &&
              (companyData['bioImages'] as List).isNotEmpty)
            _buildSection(
              '',
              [
                SizedBox(
                  height: 150,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: (companyData['bioImages'] as List).length,
                    itemBuilder: (context, index) {
                      final imageUrl =
                          (companyData['bioImages'] as List)[index];
                      return Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FullScreenImageViewer(
                                  imageUrl: imageUrl,
                                ),
                              ),
                            );
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              imageUrl,
                              width: 150,
                              height: 150,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: 150,
                                  height: 150,
                                  color: Colors.grey[300],
                                  child: const Icon(Icons.broken_image),
                                );
                              },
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

  Widget _buildSection(String title, List<Widget> children) {
    return Card(
      color: const Color(0xFFE0F2FE),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title.isNotEmpty) ...[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Divider(),
            ],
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

  Widget _buildPostsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _isLoadingPosts
            ? [
                const Padding(
                  padding: EdgeInsets.all(20.0),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ]
            : _userPosts.isEmpty
                ? [
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(
                              Icons.article_outlined,
                              size: 50,
                              color: Colors.white.withValues(alpha: 0.6),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              AppLocalizations.translate('no_posts', _language),
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ]
                : _userPosts.map((post) => _buildPostCard(post)).toList(),
      ),
    );
  }

  Widget _buildPostCard(PostModel post) {
    return FutureBuilder<UserModel?>(
      future: UserService.getCurrentUser(),
      builder: (context, currentUserSnapshot) {
        final currentUsername = currentUserSnapshot.data?.username;
        final isOwner = currentUserSnapshot.hasData &&
            currentUsername != null &&
            currentUsername == post.authorUsername;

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
                          if (isOwner) _buildOwnerPostMenuButton(post),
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
                          color: Color(0xFF111827),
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
                              color: Color(0xFF111827),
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
                                  color: AppTheme.primaryDark,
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
                                  color: AppTheme.primaryDark,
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
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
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
                    textDirection: language == 'ar'
                        ? TextDirection.rtl
                        : TextDirection.ltr,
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
                          text: AppLocalizations.translate(
                              'add_comment', language),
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
        final currentUser = snapshot.data ?? widget.company;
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
                                final employee =
                                    await UserService.getUserByUsername(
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
                                final company =
                                    await UserService.getUserByUsername(
                                        comment.authorUsername);
                                if (company != null &&
                                    mounted &&
                                    context.mounted) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          CompanyProfileScreen(
                                              company: company),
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
}
