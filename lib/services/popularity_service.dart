import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';

class PopularityService {
  static final SupabaseClient _supabase = SupabaseConfig.client;

  static final Map<String, _CacheEntry> _cache = {};
  // Keep this fairly high to avoid hammering Supabase from list screens.
  // We still invalidate on actions (likes/comments/views) where possible.
  static const Duration _ttl = Duration(minutes: 2);

  // De-duplicate concurrent requests for the same username.
  static final Map<String, Future<int>> _inFlight = {};

  static Future<int> getPopularityForUsername(String username) async {
    final u = username.trim();
    if (u.isEmpty) return 0;

    final now = DateTime.now();
    final cached = _cache[u];
    if (cached != null && now.difference(cached.at) <= _ttl) {
      return cached.value;
    }

    final inFlight = _inFlight[u];
    if (inFlight != null) return inFlight;

    final future = _computeAndCache(u, cached);
    _inFlight[u] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(u);
    }
  }

  static Future<int> _computeAndCache(String u, _CacheEntry? cached) async {
    try {
      // 1) views_count
      final userRow = await _supabase
          .from('users')
          .select('views_count')
          .eq('username', u)
          .maybeSingle();
      final viewsCount = userRow?['views_count'] is num
          ? (userRow!['views_count'] as num).toInt()
          : int.tryParse(userRow?['views_count']?.toString() ?? '') ?? 0;

      int score = viewsCount * 10;

      // 2) post likes/dislikes for posts authored by user
      final posts = await _supabase
          .from('posts')
          .select('id,liked_by,disliked_by')
          .eq('author_username', u);
      final postList = (posts as List).cast<dynamic>();
      final postIds = <String>[];
      for (final p in postList) {
        if (p is! Map) continue;
        final pid = p['id']?.toString() ?? '';
        if (pid.trim().isNotEmpty) postIds.add(pid);
        final likedBy = (p['liked_by'] as List?) ?? const [];
        score += likedBy.length * 3;
      }

      // 3) +5 per distinct commenter per post (on user's posts)
      if (postIds.isNotEmpty) {
        final allComments = await _supabase
            .from('post_comments')
            .select('post_id,author_username')
            .inFilter('post_id', postIds);
        final commentsList = (allComments as List).cast<dynamic>();
        final Map<String, Set<String>> commentersByPost = {};
        for (final c in commentsList) {
          if (c is! Map) continue;
          final pid = c['post_id']?.toString() ?? '';
          final author = c['author_username']?.toString() ?? '';
          if (pid.trim().isEmpty || author.trim().isEmpty) continue;
          if (author == u) continue; // don't count owner
          (commentersByPost[pid] ??= <String>{}).add(author);
        }
        int distinctCommenters = 0;
        for (final set in commentersByPost.values) {
          distinctCommenters += set.length;
        }
        score += distinctCommenters * 5;
      }

      // 4) comment likes/dislikes on comments authored by user (anywhere)
      final myComments = await _supabase
          .from('post_comments')
          .select('liked_by,disliked_by')
          .eq('author_username', u);
      final myCommentsList = (myComments as List).cast<dynamic>();
      for (final c in myCommentsList) {
        if (c is! Map) continue;
        final likedBy = (c['liked_by'] as List?) ?? const [];
        score += likedBy.length;
      }

      if (score < 0) score = 0;
      _cache[u] = _CacheEntry(value: score, at: DateTime.now());
      return score;
    } catch (e) {
      debugPrint('PopularityService error ($u): $e');
      return cached?.value ?? 0;
    }
  }

  static void invalidate(String username) {
    final u = username.trim();
    _cache.remove(u);
    _inFlight.remove(u);
  }
}

class _CacheEntry {
  final int value;
  final DateTime at;
  const _CacheEntry({required this.value, required this.at});
}

