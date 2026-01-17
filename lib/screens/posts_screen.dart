import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:async';
import '../models/user_model.dart';
import '../models/post_model.dart';
import '../services/post_service.dart';
import '../services/user_service.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';
import '../widgets/full_screen_image_viewer.dart';
import '../widgets/bot_icon.dart';
import 'chatbot_screen.dart';
import 'cv_detail_screen.dart';
import 'company_profile_screen.dart';
import 'cv_screen.dart';

class PostsScreen extends StatefulWidget {
  final UserModel user;
  final String? highlightPostId;
  final String? highlightCommentId;

  const PostsScreen({
    super.key,
    required this.user,
    this.highlightPostId,
    this.highlightCommentId,
  });

  @override
  State<PostsScreen> createState() => _PostsScreenState();
}

class _PostsScreenState extends State<PostsScreen> {
  List<PostModel> _posts = [];
  List<PostModel> _filteredPosts = [];
  bool _isLoading = true;
  String _language = 'ar';
  String? _selectedAuthorTypeFilter; // 'all', 'employee', 'company'
  final Map<String, bool> _showAllComments =
      {}; // لتتبع أي منشور يعرض جميع التعليقات
  final Map<String, bool> _showComments = {}; // لتتبع أي منشور يعرض التعليقات
  final Map<String, bool> _showFullPost = {}; // لتتبع أي منشور يعرض النص الكامل
  final Map<String, GlobalKey> _postKeys = {};
  final Map<String, GlobalKey> _commentKeys = {};

  String? _highlightPostId;
  String? _highlightCommentId;
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    _selectedAuthorTypeFilter = 'all'; // تعيين القيمة الافتراضية
    _loadLanguage();
    _loadPosts();
  }

  @override
  void didUpdateWidget(covariant PostsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.highlightPostId != null &&
        widget.highlightPostId != oldWidget.highlightPostId) {
      _handleHighlight(widget.highlightPostId!, widget.highlightCommentId);
    }
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    super.dispose();
  }

  GlobalKey _postKey(String postId) =>
      _postKeys.putIfAbsent(postId, () => GlobalKey());

  GlobalKey _commentKey(String commentId) =>
      _commentKeys.putIfAbsent(commentId, () => GlobalKey());

  void _setHighlight(String postId, String? commentId) {
    _highlightTimer?.cancel();
    setState(() {
      _highlightPostId = postId;
      _highlightCommentId = commentId;
    });
    _highlightTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      setState(() {
        _highlightPostId = null;
        _highlightCommentId = null;
      });
    });
  }

  Future<void> _handleHighlight(String postId, String? commentId) async {
    // Ensure the highlighted post is visible regardless of the current filter.
    if (_selectedAuthorTypeFilter != 'all') {
      setState(() {
        _selectedAuthorTypeFilter = 'all';
        _filteredPosts = _posts;
      });
    }

    _setHighlight(postId, commentId);

    // Open comments and (if needed) show all, then scroll into view.
    setState(() {
      _showComments[postId] = true;
      if (commentId != null) _showAllComments[postId] = true;
    });

    // Give the UI a moment to build keys.
    await Future.delayed(const Duration(milliseconds: 50));
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final postCtx = _postKeys[postId]?.currentContext;
      if (postCtx != null) {
        Scrollable.ensureVisible(
          postCtx,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
          alignment: 0.12,
        ).then((_) {
          if (!mounted) return;
          if (commentId == null) return;
          Future.delayed(const Duration(milliseconds: 60)).then((_) {
            if (!mounted) return;
            final commentCtx = _commentKeys[commentId]?.currentContext;
            if (commentCtx != null) {
              Scrollable.ensureVisible(
                // ignore: use_build_context_synchronously
                commentCtx,
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeInOut,
                alignment: 0.25,
              );
            }
          });
        });
        return;
      }

      // Fallback: try scrolling to comment if post context isn't ready.
      if (commentId != null) {
        Future.delayed(const Duration(milliseconds: 60)).then((_) {
          if (!mounted) return;
          final commentCtx = _commentKeys[commentId]?.currentContext;
          if (commentCtx != null) {
            Scrollable.ensureVisible(
              // ignore: use_build_context_synchronously
              commentCtx,
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeInOut,
              alignment: 0.25,
            );
          }
        });
      }
    });
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) {
      setState(() => _language = language);
    }
  }

  Future<void> _loadPosts() async {
    if (mounted) {
      setState(() => _isLoading = true);
    }
    final posts = await PostService.getAllPosts();
    if (mounted) {
      setState(() {
        _posts = posts;
        _applyFilter();
        _isLoading = false;
      });
      
      // فتح المنشور المحدد إذا كان موجوداً
      if (widget.highlightPostId != null) {
        _handleHighlight(widget.highlightPostId!, widget.highlightCommentId);
      }
    }
  }

  void _applyFilter() {
    List<PostModel> filtered = _posts;

    if (_selectedAuthorTypeFilter != null &&
        _selectedAuthorTypeFilter != 'all') {
      filtered = filtered
          .where((post) => post.authorType == _selectedAuthorTypeFilter)
          .toList();
    }

    setState(() {
      _filteredPosts = filtered;
    });
  }

  Future<void> _showCreatePostDialog() async {
    if (!mounted) return;
    
    final contentController = TextEditingController();
    final language = await SettingsService.getLanguage();
    if (!mounted) return;
    
    File? selectedImage;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            decoration: const BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.all(Radius.circular(20)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // العنوان
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Text(
                    AppLocalizations.translate('create_post', language),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
                // المحتوى
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: contentController,
                          decoration: AppTheme.inputDecorationWith(
                            labelText:
                                AppLocalizations.translate('post_content', language),
                            fillColor: Colors.white.withValues(alpha: 0.9),
                          ).copyWith(
                            border: const OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(16)),
                              borderSide: BorderSide(color: Colors.black54),
                            ),
                            enabledBorder: const OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(16)),
                              borderSide: BorderSide(color: Colors.black54),
                            ),
                            focusedBorder: const OutlineInputBorder(
                              borderRadius: BorderRadius.all(Radius.circular(16)),
                              borderSide: BorderSide(color: Colors.black, width: 2),
                            ),
                          ),
                          maxLines: 5,
                          textDirection:
                              language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                          textAlign:
                              language == 'ar' ? TextAlign.right : TextAlign.left,
                          keyboardType: TextInputType.multiline,
                          enableSuggestions: true,
                          autocorrect: true,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 16),
                        // زر اختيار الصورة
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  final picker = ImagePicker();
                                  final pickedFile = await picker.pickImage(
                                    source: ImageSource.gallery,
                                  );
                                  if (pickedFile != null) {
                                    setDialogState(() {
                                      selectedImage = File(pickedFile.path);
                                    });
                                  }
                                },
                                icon: const Icon(Icons.image, color: Colors.black),
                                label: Text(
                                  selectedImage == null
                                      ? AppLocalizations.translate(
                                          'add_image', language)
                                      : AppLocalizations.translate(
                                          'change_image', language),
                                  style: const TextStyle(color: Colors.black),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white.withValues(alpha: 0.9),
                                  foregroundColor: Colors.black,
                                ),
                              ),
                            ),
                            if (selectedImage != null) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.close, color: Colors.black),
                                onPressed: () {
                                  setDialogState(() {
                                    selectedImage = null;
                                  });
                                },
                              ),
                            ],
                          ],
                        ),
                        // معاينة الصورة
                        if (selectedImage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            height: 200,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.black54),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                selectedImage!,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
                // الأزرار
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          AppLocalizations.translate('back', language),
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () async {
                          if (contentController.text.isNotEmpty ||
                              selectedImage != null) {
                            final messenger = ScaffoldMessenger.of(dialogContext);
                            final navigator = Navigator.of(dialogContext);

                            // Prefer the already-loaded user model to avoid
                            // failing when user table SELECT is blocked (RLS).
                            final currentUser =
                                widget.user.username != null ? widget.user : await UserService.getCurrentUser();
                            if (currentUser != null && currentUser.username != null) {
                              try {
                                await PostService.createPost(
                                  authorUsername: currentUser.username!,
                                  authorType: currentUser.userType,
                                  content: contentController.text,
                                  imagePath: selectedImage?.path,
                                );
                                if (!mounted) return;
                                if (dialogContext.mounted) {
                                  navigator.pop();
                                  await _loadPosts();
                                }
                              } catch (e) {
                                if (!mounted) return;
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      language == 'ar'
                                          ? 'فشل نشر المنشور'
                                          : 'Failed to publish post',
                                    ),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            } else {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    language == 'ar'
                                        ? 'لا يمكن تحديد المستخدم الحالي'
                                        : 'Could not determine current user',
                                  ),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.9),
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                        ),
                        child: Text(
                          AppLocalizations.translate('publish', language),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
    final language = await SettingsService.getLanguage();
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final controller = TextEditingController(text: comment.content);
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(language == 'ar' ? 'تعديل التعليق' : 'Edit comment'),
        content: TextField(
          controller: controller,
          maxLines: 4,
          textDirection: language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          textAlign: language == 'ar' ? TextAlign.right : TextAlign.left,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel', language)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppLocalizations.translate('save', language)),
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
      await _loadPosts();
      messenger.showSnackBar(
        SnackBar(
          content: Text(language == 'ar' ? 'تم تعديل التعليق.' : 'Comment updated.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            language == 'ar'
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
    final language = await SettingsService.getLanguage();
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.translate('confirm_delete', language)),
        content: Text(
          language == 'ar'
              ? 'هل أنت متأكد من حذف هذا التعليق؟ سيتم حذف الردود التابعة له.'
              : 'Are you sure you want to delete this comment? Its replies will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel', language)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(AppLocalizations.translate('delete', language)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await PostService.deleteComment(comment.id);
      if (!mounted) return;
      await _loadPosts();
      messenger.showSnackBar(
        SnackBar(
          content: Text(language == 'ar' ? 'تم حذف التعليق.' : 'Comment deleted.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            language == 'ar'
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

  Future<void> _showOwnerPostMenu(
    BuildContext buttonContext,
    PostModel post,
  ) async {
    final overlay = Overlay.of(buttonContext).context.findRenderObject() as RenderBox;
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
            iconColor: const Color(0xFFFFE4E6), // soft red tint
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(14)),
          ),
        ),
      ],
    );

    if (action == 'edit') await _showEditPostDialog(post);
    if (action == 'delete') await _confirmDeletePost(post);
  }

  Future<void> _showEditPostDialog(PostModel post) async {
    if (!mounted) return;

    final language = await SettingsService.getLanguage();
    if (!mounted) return;

    final controller = TextEditingController(text: post.content);

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          language == 'ar' ? 'تعديل المنشور' : 'Edit post',
        ),
        content: TextField(
          controller: controller,
          maxLines: 6,
          textDirection: language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          textAlign: language == 'ar' ? TextAlign.right : TextAlign.left,
          decoration: InputDecoration(
            hintText: language == 'ar' ? 'اكتب محتوى المنشور...' : 'Write post content...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel', language)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppLocalizations.translate('save', language)),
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
          content: Text(language == 'ar' ? 'تم تعديل المنشور.' : 'Post updated.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadPosts();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            language == 'ar'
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
    final language = await SettingsService.getLanguage();
    if (!mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.translate('confirm_delete', language)),
        content: Text(
          language == 'ar'
              ? 'هل أنت متأكد من حذف هذا المنشور؟ سيتم حذف كل التعليقات التابعة له.'
              : 'Are you sure you want to delete this post? All related comments will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel', language)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(AppLocalizations.translate('delete', language)),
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
          content: Text(language == 'ar' ? 'تم حذف المنشور.' : 'Post deleted.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadPosts();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            language == 'ar'
                ? 'فشل حذف المنشور: ${e.toString()}'
                : 'Failed to delete post: ${e.toString()}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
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
                            // Prefer the already-loaded user model (RLS-safe)
                            final currentUser =
                                widget.user.username != null ? widget.user : await UserService.getCurrentUser();
                            if (currentUser != null && currentUser.username != null) {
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
                                  await _loadPosts();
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

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.primaryGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            // Filter dropdown
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: DropdownButtonFormField<String>(
                initialValue: _selectedAuthorTypeFilter,
                decoration: InputDecoration(
                  labelText: AppLocalizations.translate('filter_by_type', _language),
                  labelStyle: const TextStyle(color: Colors.white, fontSize: 14),
                  prefixIcon: const Icon(Icons.filter_list, color: Colors.white, size: 20),
                  filled: true,
                  fillColor: Colors.transparent,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                style: const TextStyle(color: Colors.white, fontSize: 14),
                iconEnabledColor: Colors.white,
                dropdownColor: AppTheme.primaryColor,
                items: [
                  DropdownMenuItem<String>(
                    value: 'all',
                    child: Text(
                        AppLocalizations.translate('all_posts', _language)),
                  ),
                  DropdownMenuItem<String>(
                    value: 'employee',
                    child: Text(AppLocalizations.translate(
                        'employee_posts', _language)),
                  ),
                  DropdownMenuItem<String>(
                    value: 'company',
                    child: Text(
                        AppLocalizations.translate('company_posts', _language)),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedAuthorTypeFilter = value;
                  });
                  _applyFilter();
                },
                borderRadius: BorderRadius.circular(12),
              ),
            ),

            // Posts list
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredPosts.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.post_add,
                                size: 80,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 20),
                              Text(
                                AppLocalizations.translate(
                                    'no_posts', _language),
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadPosts,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _filteredPosts.length,
                            itemBuilder: (context, index) {
                              return _buildPostCard(_filteredPosts[index]);
                            },
                          ),
                        ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showCreatePostDialog,
          backgroundColor: AppTheme.primaryPurple,
          icon: const Icon(Icons.add, color: Colors.white),
          label: Text(
            AppLocalizations.translate('new_post', _language),
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _buildPostCard(PostModel post) {
    final isHighlighted = post.id == _highlightPostId;
    final decoration = isHighlighted
        ? AppTheme.cardDecoration.copyWith(
            border: Border.all(color: AppTheme.primaryColor, width: 3),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryColor.withValues(alpha: 0.28),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
              ...(AppTheme.cardDecoration.boxShadow ?? const <BoxShadow>[]),
            ],
          )
        : AppTheme.cardDecoration;

    return Container(
      key: _postKey(post.id),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: decoration,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with author info
            GestureDetector(
              onTap: () async {
                final currentUser = await UserService.getCurrentUser();
                if (!mounted || currentUser == null) return;
                if (!context.mounted) return;

                // If this is MY post, go to my own profile/CV screen.
                if (currentUser.username != null &&
                    currentUser.username == post.authorUsername) {
                  if (currentUser.userType == 'employee') {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => CVScreen(user: currentUser),
                      ),
                    );
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            CompanyProfileScreen(company: currentUser),
                      ),
                    );
                  }
                  return;
                }

                final author =
                    await UserService.getUserByUsername(post.authorUsername);
                if (!mounted || author == null) return;
                if (!context.mounted) return;
                
                if (post.authorType == 'employee') {
                  if (!mounted || author.cvData == null) {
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
                      : (author?.cvData?['companyName'] ?? post.authorUsername);

                  return Row(
                    children: [
                      // Author avatar with profile image
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 25,
                            backgroundColor: post.authorType == 'company'
                                ? AppTheme.primaryColor
                                : AppTheme.secondaryColor,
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
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryLight,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 2),
                              ),
                              child: Icon(
                                post.authorType == 'company'
                                    ? Icons.business
                                    : Icons.person,
                                size: 8,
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
                      if (widget.user.username != null &&
                          widget.user.username == post.authorUsername)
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
                        overflow: shouldShowFull ? null : TextOverflow.ellipsis,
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
                            AppLocalizations.translate('read_more', _language),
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
                            AppLocalizations.translate('show_less', _language),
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
                    onTap: widget.user.username == null
                        ? null
                        : () async {
                            final uname = widget.user.username!;
                            final wasLikedBefore = post.likedBy.contains(uname);
                            final wasDislikedBefore =
                                post.dislikedBy.contains(uname);
                            // تحديث الحالة محلياً فوراً
                            setState(() {
                              final postIndex = _filteredPosts
                                  .indexWhere((p) => p.id == post.id);
                              if (postIndex != -1) {
                                final updatedPost = _filteredPosts[postIndex];
                                final isLiked = updatedPost.likedBy
                                    .contains(widget.user.username);
                                final updatedLikedBy =
                                    List<String>.from(updatedPost.likedBy);
                                final updatedDislikedBy =
                                    List<String>.from(updatedPost.dislikedBy);

                                // إزالة من dislikedBy
                                updatedDislikedBy.remove(widget.user.username);

                                // toggle likedBy
                                if (isLiked) {
                                  updatedLikedBy.remove(widget.user.username!);
                                } else {
                                  updatedLikedBy.add(widget.user.username!);
                                }

                                // إنشاء PostModel محدث
                                _filteredPosts[postIndex] = PostModel(
                                  id: updatedPost.id,
                                  authorUsername: updatedPost.authorUsername,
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
                                username: uname,
                                wasLikedBefore: wasLikedBefore,
                                wasDislikedBefore: wasDislikedBefore,
                              );
                            } catch (error) {
                              debugPrint('Error toggling post like: $error');
                              // في حالة الخطأ، إعادة التحميل
                              if (mounted) {
                                _loadPosts();
                              }
                            }
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          post.likedBy.contains(widget.user.username)
                              ? Icons.thumb_up
                              : Icons.thumb_up_outlined,
                          size: 20,
                          color: post.likedBy.contains(widget.user.username)
                              ? Colors.blue
                              : const Color(0xFF1F2937),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${post.likedBy.length}',
                          style: TextStyle(
                            fontSize: 14,
                            color: post.likedBy.contains(widget.user.username)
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
                    onTap: widget.user.username == null
                        ? null
                        : () async {
                            final uname = widget.user.username!;
                            final wasLikedBefore = post.likedBy.contains(uname);
                            final wasDislikedBefore =
                                post.dislikedBy.contains(uname);
                            // تحديث الحالة محلياً فوراً
                            setState(() {
                              final postIndex = _filteredPosts
                                  .indexWhere((p) => p.id == post.id);
                              if (postIndex != -1) {
                                final updatedPost = _filteredPosts[postIndex];
                                final isDisliked = updatedPost.dislikedBy
                                    .contains(widget.user.username);
                                final updatedLikedBy =
                                    List<String>.from(updatedPost.likedBy);
                                final updatedDislikedBy =
                                    List<String>.from(updatedPost.dislikedBy);

                                // إزالة من likedBy
                                updatedLikedBy.remove(widget.user.username);

                                // toggle dislikedBy
                                if (isDisliked) {
                                  updatedDislikedBy
                                      .remove(widget.user.username!);
                                } else {
                                  updatedDislikedBy.add(widget.user.username!);
                                }

                                // إنشاء PostModel محدث
                                _filteredPosts[postIndex] = PostModel(
                                  id: updatedPost.id,
                                  authorUsername: updatedPost.authorUsername,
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
                                username: uname,
                                wasLikedBefore: wasLikedBefore,
                                wasDislikedBefore: wasDislikedBefore,
                              );
                            } catch (error) {
                              debugPrint('Error toggling post dislike: $error');
                              // في حالة الخطأ، إعادة التحميل
                              if (mounted) {
                                _loadPosts();
                              }
                            }
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          post.dislikedBy.contains(widget.user.username)
                              ? Icons.thumb_down
                              : Icons.thumb_down_outlined,
                          size: 20,
                          color: post.dislikedBy.contains(widget.user.username)
                              ? Colors.red
                              : const Color(0xFF1F2937),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${post.dislikedBy.length}',
                          style: TextStyle(
                            fontSize: 14,
                            color:
                                post.dislikedBy.contains(widget.user.username)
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
            if (post.comments.isNotEmpty && _showComments[post.id] == true) ...[
              const Divider(),
              const SizedBox(height: 8),
              // إظهار تعليق واحد فقط أو جميع التعليقات
              ...(_showAllComments[post.id] == true
                  ? post.comments
                      .map((comment) => _buildComment(post.id, comment))
                  : [post.comments.first]
                      .map((comment) => _buildComment(post.id, comment))),
              // زر إظهار المزيد إذا كان هناك أكثر من تعليق واحد
              if (post.comments.length > 1 && _showAllComments[post.id] != true)
                TextButton(
                  onPressed: () {
                    setState(() {
                      _showAllComments[post.id] = true;
                    });
                  },
                  child: Text(
                    AppLocalizations.translate('show_more', _language)
                        .replaceAll('{count}', '${post.comments.length - 1}'),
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
  }

  Widget _buildComment(String postId, CommentModel comment) {
    final currentUser = widget.user;
    final isLiked = currentUser.username != null &&
        comment.likedBy.contains(currentUser.username!);
    final isDisliked = currentUser.username != null &&
        comment.dislikedBy.contains(currentUser.username!);
    final isHighlighted = comment.id == _highlightCommentId;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        key: _commentKey(comment.id),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isHighlighted
              ? AppTheme.primaryLighter.withValues(alpha: 0.35)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: isHighlighted
              ? Border.all(color: AppTheme.primaryColor, width: 2)
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          GestureDetector(
            onTap: () async {
              // إذا كان المعلق موظفاً، انتقل إلى سيرته الذاتية
                    final currentUser = await UserService.getCurrentUser();
                    if (!mounted || currentUser == null) return;
                    if (!context.mounted) return;

                    // If this is MY comment, go to my own profile/CV screen.
                    if (currentUser.username != null &&
                        currentUser.username == comment.authorUsername) {
                      if (currentUser.userType == 'employee') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CVScreen(user: currentUser),
                          ),
                        );
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                CompanyProfileScreen(company: currentUser),
                          ),
                        );
                      }
                      return;
                    }

              if (comment.authorType == 'employee') {
                final employee =
                    await UserService.getUserByUsername(comment.authorUsername);
                if (employee != null && employee.cvData != null && mounted) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CVDetailScreen(
                        employee: employee,
                        company: currentUser,
                      ),
                    ),
                  );
                } else if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppLocalizations.translate(
                            'no_cv_for_employee', _language),
                      ),
                    ),
                  );
                }
              } else if (comment.authorType == 'company') {
                final company =
                    await UserService.getUserByUsername(comment.authorUsername);
                if (company != null && mounted) {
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

                return Stack(
                  children: [
                    CircleAvatar(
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
                    ),
                    // أيقونة التمييز (موظف/شركة)
                    Positioned(
                      bottom: -2,
                      right: -2,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryLight,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Icon(
                          comment.authorType == 'company'
                              ? Icons.business
                              : Icons.person,
                          size: 8,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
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
                          // إذا كان المعلق موظفاً، انتقل إلى سيرته الذاتية
                          final currentUser =
                              await UserService.getCurrentUser();
                          if (!mounted || currentUser == null) return;
                          if (!context.mounted) return;

                          // If this is MY comment, go to my own profile/CV screen.
                          if (currentUser.username != null &&
                              currentUser.username ==
                                  comment.authorUsername) {
                            if (currentUser.userType == 'employee') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      CVScreen(user: currentUser),
                                ),
                              );
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      CompanyProfileScreen(
                                          company: currentUser),
                                ),
                              );
                            }
                            return;
                          }

                          if (comment.authorType == 'employee') {
                            final employee =
                                await UserService.getUserByUsername(
                                    comment.authorUsername);
                            if (employee != null &&
                                employee.cvData != null &&
                                mounted) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => CVDetailScreen(
                                    employee: employee,
                                    company: currentUser,
                                  ),
                                ),
                              );
                            } else if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    AppLocalizations.translate(
                                        'no_cv_for_employee', _language),
                                  ),
                                ),
                              );
                            }
                          } else if (comment.authorType == 'company') {
                            final company =
                                await UserService.getUserByUsername(
                                    comment.authorUsername);
                            if (company != null && mounted) {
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
                    if (currentUser.username != null &&
                        currentUser.username == comment.authorUsername &&
                        currentUser.userType == comment.authorType)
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
                // أزرار لايك وديسلايك ورد
                Row(
                  children: [
                    InkWell(
                      onTap: currentUser.username == null
                          ? null
                          : () async {
                              // تحديث الحالة محلياً فوراً
                              setState(() {
                                final postIndex = _filteredPosts
                                    .indexWhere((p) => p.id == postId);
                                if (postIndex != -1) {
                                  final post = _filteredPosts[postIndex];
                                  final updatedComments = post.comments.map((c) {
                                    if (c.id == comment.id) {
                                      final isLiked = c.likedBy
                                          .contains(currentUser.username);
                                      final updatedLikedBy =
                                          List<String>.from(c.likedBy);
                                      final updatedDislikedBy =
                                          List<String>.from(c.dislikedBy);
                                      updatedDislikedBy.remove(currentUser.username);
                                      if (isLiked) {
                                        updatedLikedBy.remove(currentUser.username!);
                                      } else {
                                        updatedLikedBy.add(currentUser.username!);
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
                                    } else if (c.replies.isNotEmpty) {
                                      final updatedReplies = c.replies.map((r) {
                                        if (r.id == comment.id) {
                                          final isLiked = r.likedBy
                                              .contains(currentUser.username);
                                          final updatedLikedBy =
                                              List<String>.from(r.likedBy);
                                          final updatedDislikedBy =
                                              List<String>.from(r.dislikedBy);
                                          updatedDislikedBy.remove(currentUser.username);
                                          if (isLiked) {
                                            updatedLikedBy.remove(currentUser.username!);
                                          } else {
                                            updatedLikedBy.add(currentUser.username!);
                                          }
                                          return CommentModel(
                                            id: r.id,
                                            authorUsername: r.authorUsername,
                                            authorType: r.authorType,
                                            content: r.content,
                                            createdAt: r.createdAt,
                                            likedBy: updatedLikedBy,
                                            dislikedBy: updatedDislikedBy,
                                            parentCommentId: r.parentCommentId,
                                            replies: r.replies,
                                          );
                                        }
                                        return r;
                                      }).toList();
                                      return CommentModel(
                                        id: c.id,
                                        authorUsername: c.authorUsername,
                                        authorType: c.authorType,
                                        content: c.content,
                                        createdAt: c.createdAt,
                                        likedBy: c.likedBy,
                                        dislikedBy: c.dislikedBy,
                                        parentCommentId: c.parentCommentId,
                                        replies: updatedReplies,
                                      );
                                    }
                                    return c;
                                  }).toList();
                                  _filteredPosts[postIndex] = PostModel(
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
                                debugPrint('Error toggling comment like: $error');
                              });
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isLiked ? Icons.thumb_up : Icons.thumb_up_outlined,
                            size: 16,
                            color:
                                isLiked ? Colors.blue : const Color(0xFF6B7280),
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
                                final postIndex = _filteredPosts
                                    .indexWhere((p) => p.id == postId);
                                if (postIndex != -1) {
                                  final post = _filteredPosts[postIndex];
                                  final updatedComments = post.comments.map((c) {
                                    if (c.id == comment.id) {
                                      final isDisliked = c.dislikedBy
                                          .contains(currentUser.username);
                                      final updatedLikedBy =
                                          List<String>.from(c.likedBy);
                                      final updatedDislikedBy =
                                          List<String>.from(c.dislikedBy);
                                      updatedLikedBy.remove(currentUser.username);
                                      if (isDisliked) {
                                        updatedDislikedBy.remove(currentUser.username!);
                                      } else {
                                        updatedDislikedBy.add(currentUser.username!);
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
                                    } else if (c.replies.isNotEmpty) {
                                      final updatedReplies = c.replies.map((r) {
                                        if (r.id == comment.id) {
                                          final isDisliked = r.dislikedBy
                                              .contains(currentUser.username);
                                          final updatedLikedBy =
                                              List<String>.from(r.likedBy);
                                          final updatedDislikedBy =
                                              List<String>.from(r.dislikedBy);
                                          updatedLikedBy.remove(currentUser.username);
                                          if (isDisliked) {
                                            updatedDislikedBy.remove(currentUser.username!);
                                          } else {
                                            updatedDislikedBy.add(currentUser.username!);
                                          }
                                          return CommentModel(
                                            id: r.id,
                                            authorUsername: r.authorUsername,
                                            authorType: r.authorType,
                                            content: r.content,
                                            createdAt: r.createdAt,
                                            likedBy: updatedLikedBy,
                                            dislikedBy: updatedDislikedBy,
                                            parentCommentId: r.parentCommentId,
                                            replies: r.replies,
                                          );
                                        }
                                        return r;
                                      }).toList();
                                      return CommentModel(
                                        id: c.id,
                                        authorUsername: c.authorUsername,
                                        authorType: c.authorType,
                                        content: c.content,
                                        createdAt: c.createdAt,
                                        likedBy: c.likedBy,
                                        dislikedBy: c.dislikedBy,
                                        parentCommentId: c.parentCommentId,
                                        replies: updatedReplies,
                                      );
                                    }
                                    return c;
                                  }).toList();
                                  _filteredPosts[postIndex] = PostModel(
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
                                debugPrint('Error toggling comment dislike: $error');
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
                    // زر الرد
                    InkWell(
                      onTap: () => _showCommentDialog(
                        postId,
                        parentCommentId: comment.id,
                        replyToUsername: comment.authorUsername,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.reply,
                            size: 16,
                            color: Color(0xFF6B7280),
                          ),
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
                // عرض الردود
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
      ),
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
