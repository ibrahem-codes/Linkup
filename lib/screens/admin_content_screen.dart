import 'package:flutter/material.dart';
import '../services/admin_service.dart';
import '../models/post_model.dart';
import '../models/user_model.dart';
import '../utils/app_theme.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';

class AdminContentScreen extends StatefulWidget {
  const AdminContentScreen({super.key});

  @override
  State<AdminContentScreen> createState() => _AdminContentScreenState();
}

class _AdminContentScreenState extends State<AdminContentScreen> {
  String _language = 'ar';

  bool _isLoadingPosts = true;
  bool _isLoadingComments = true;

  List<PostModel> _posts = [];
  List<Map<String, dynamic>> _comments = [];
  final Map<String, Future<UserModel?>> _userFutureCache = {};

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final language = await SettingsService.getLanguage();
    if (mounted) setState(() => _language = language);
    await Future.wait([_loadPosts(), _loadComments()]);
  }

  Future<void> _loadPosts() async {
    if (mounted) setState(() => _isLoadingPosts = true);
    final posts = await AdminService.getAllPostsAdmin();
    if (!mounted) return;
    setState(() {
      _posts = posts;
      _isLoadingPosts = false;
    });
  }

  Future<void> _loadComments() async {
    if (mounted) setState(() => _isLoadingComments = true);
    final comments = await AdminService.getAllCommentsAdmin();
    if (!mounted) return;
    setState(() {
      _comments = comments;
      _isLoadingComments = false;
    });
  }

  String _fmtDate(dynamic v) {
    try {
      if (v == null) return '';
      if (v is DateTime) return v.toLocal().toString();
      return DateTime.parse(v.toString()).toLocal().toString();
    } catch (_) {
      return v?.toString() ?? '';
    }
  }

  Future<UserModel?> _getUserByUsernameCached(String username) {
    final u = username.trim();
    if (u.isEmpty) return Future.value(null);
    return _userFutureCache.putIfAbsent(u, () => AdminService.getUserByUsername(u));
  }

  String _displayName(UserModel? user, {required String fallbackUsername}) {
    if (user == null) return fallbackUsername;
    if (user.userType == 'company') {
      final name = user.cvData?['companyName']?.toString().trim();
      if (name != null && name.isNotEmpty) return name;
    } else {
      final name = user.cvData?['fullName']?.toString().trim();
      if (name != null && name.isNotEmpty) return name;
    }
    final uname = user.username?.toString().trim();
    if (uname != null && uname.isNotEmpty) return uname;
    return fallbackUsername;
  }

  Future<bool> _confirmDelete({
    required String title,
    required String content,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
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
    return res == true;
  }

  void _toast(String message, {required bool ok}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? Colors.green : Colors.red,
      ),
    );
  }

  Future<void> _deletePostAdmin(String postId) async {
    final confirm = await _confirmDelete(
      title: AppLocalizations.translate('confirm_delete', _language),
      content: _language == 'ar'
          ? 'هل أنت متأكد من حذف المنشور؟ سيتم حذف كل التعليقات التابعة له.'
          : 'Are you sure you want to delete this post? All related comments will be deleted.',
    );
    if (!confirm) return;

    final ok = await AdminService.deletePostAdmin(postId);
    _toast(
      ok
          ? (_language == 'ar' ? 'تم حذف المنشور.' : 'Post deleted.')
          : (_language == 'ar' ? 'فشل حذف المنشور.' : 'Failed to delete post.'),
      ok: ok,
    );
    if (ok) {
      await Future.wait([_loadPosts(), _loadComments()]);
    }
  }

  Future<void> _deleteCommentAdmin(String commentId) async {
    final confirm = await _confirmDelete(
      title: AppLocalizations.translate('confirm_delete', _language),
      content: _language == 'ar'
          ? 'هل أنت متأكد من حذف التعليق؟'
          : 'Are you sure you want to delete this comment?',
    );
    if (!confirm) return;

    final ok = await AdminService.deleteCommentAdmin(commentId);
    _toast(
      ok
          ? (_language == 'ar' ? 'تم حذف التعليق.' : 'Comment deleted.')
          : (_language == 'ar' ? 'فشل حذف التعليق.' : 'Failed to delete comment.'),
      ok: ok,
    );
    if (ok) {
      await _loadComments();
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Container(
        decoration: const BoxDecoration(gradient: AppTheme.primaryGradient),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: Text(
              '${AppLocalizations.translate('posts', _language)} / ${AppLocalizations.translate('comments', _language)}',
            ),
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white),
                onPressed: () async {
                  await Future.wait([_loadPosts(), _loadComments()]);
                },
                tooltip: AppLocalizations.translate('refresh', _language),
              ),
            ],
            bottom: TabBar(
              indicatorColor: Colors.white,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              tabs: [
                Tab(text: AppLocalizations.translate('posts', _language)),
                Tab(text: AppLocalizations.translate('comments', _language)),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              // Posts
              _isLoadingPosts
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    )
                  : _posts.isEmpty
                      ? Center(
                          child: Text(
                            _language == 'ar'
                                ? 'لا توجد منشورات.'
                                : 'No posts.',
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadPosts,
                          color: AppTheme.primaryPurple,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _posts.length,
                            itemBuilder: (context, index) {
                              final p = _posts[index];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: ListTile(
                                  title: FutureBuilder<UserModel?>(
                                    future: _getUserByUsernameCached(p.authorUsername),
                                    builder: (context, snapshot) {
                                      final name = _displayName(
                                        snapshot.data,
                                        fallbackUsername: p.authorUsername,
                                      );
                                      return Text(
                                        name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      );
                                    },
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 6),
                                      Text(
                                        p.content,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'id: ${p.id} • ${_fmtDate(p.createdAt)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: AppTheme.primaryColor,
                                    ),
                                    tooltip: AppLocalizations.translate('delete', _language),
                                    onPressed: () async => _deletePostAdmin(p.id),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),

              // Comments
              _isLoadingComments
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    )
                  : _comments.isEmpty
                      ? Center(
                          child: Text(
                            _language == 'ar'
                                ? 'لا توجد تعليقات.'
                                : 'No comments.',
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadComments,
                          color: AppTheme.primaryPurple,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _comments.length,
                            itemBuilder: (context, index) {
                              final c = _comments[index];
                              final id = (c['id'] ?? '').toString();
                              final postId = (c['post_id'] ?? '').toString();
                              final author =
                                  (c['author_username'] ?? '').toString();
                              final content = (c['content'] ?? '').toString();
                              final createdAt = _fmtDate(c['created_at']);

                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: ListTile(
                                  title: FutureBuilder<UserModel?>(
                                    future: _getUserByUsernameCached(author),
                                    builder: (context, snapshot) {
                                      final name = _displayName(
                                        snapshot.data,
                                        fallbackUsername: author,
                                      );
                                      return Text(
                                        name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      );
                                    },
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 6),
                                      Text(
                                        content,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'comment: $id • post: $postId • $createdAt',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: AppTheme.primaryColor,
                                    ),
                                    tooltip: AppLocalizations.translate('delete', _language),
                                    onPressed: () async => _deleteCommentAdmin(id),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
            ],
          ),
        ),
      ),
    );
  }
}

