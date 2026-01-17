import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/post_model.dart';
import '../models/user_model.dart';

/// Admin operations must run server-side (NEVER ship Supabase service role key in the app).
///
/// This service talks to the Node server in `server/` which holds privileged secrets.
class AdminService {
  /// Admin server base URL:
  /// - Android emulator: http://10.0.2.2:3000
  /// - Physical phone:  http://<YOUR_PC_LAN_IP>:3000
  static const String adminServerBaseUrl = 'http://10.0.2.2:3000';

  static const String _prefsAdminTokenKey = 'admin_token_v1';

  static Future<String?> _getAdminToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsAdminTokenKey);
  }

  static Future<void> _setAdminToken(String? token) async {
    final prefs = await SharedPreferences.getInstance();
    if (token == null || token.trim().isEmpty) {
      await prefs.remove(_prefsAdminTokenKey);
    } else {
      await prefs.setString(_prefsAdminTokenKey, token);
    }
  }

  static Future<Map<String, String>> _headers({bool authed = true}) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authed) {
      final token = await _getAdminToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  static Future<bool> login(String password) async {
    try {
      final uri = Uri.parse('$adminServerBaseUrl/admin/login');
      final r = await http.post(
        uri,
        headers: await _headers(authed: false),
        body: jsonEncode({'password': password}),
      );
      if (r.statusCode != 200) return false;
      final data = jsonDecode(r.body);
      final token = data is Map ? data['token']?.toString() : null;
      if (token == null || token.isEmpty) return false;
      await _setAdminToken(token);
      return true;
    } catch (e) {
      debugPrint('Admin login error: $e');
      return false;
    }
  }

  static Future<void> logout() async => _setAdminToken(null);

  // -------- Users --------

  /// Creates a user record via the admin server.
  /// (The server decides how to create Auth user / public.users row.)
  static Future<bool> createUserWithoutAuth(UserModel user) async {
    try {
      final uri = Uri.parse('$adminServerBaseUrl/admin/users');
      final r = await http.post(
        uri,
        headers: await _headers(),
        body: jsonEncode({'user': user.toJson()}),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Admin create user error: $e');
      return false;
    }
  }

  static Future<bool> addCVToEmployee({
    required String username,
    required Map<String, dynamic> cvData,
  }) async {
    return updateUser(
      username: username,
      data: {'cv_data': jsonEncode(cvData)},
    );
  }

  static Future<bool> updateUser({
    required String username,
    required Map<String, dynamic> data,
  }) async {
    try {
      final uri = Uri.parse(
        '$adminServerBaseUrl/admin/users/${Uri.encodeComponent(username)}',
      );
      final r = await http.patch(
        uri,
        headers: await _headers(),
        body: jsonEncode({'data': data}),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Admin update user error: $e');
      return false;
    }
  }

  static Future<bool> deleteUser(String username) async {
    try {
      final uri = Uri.parse(
        '$adminServerBaseUrl/admin/users/${Uri.encodeComponent(username)}',
      );
      final r = await http.delete(uri, headers: await _headers());
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Admin delete user error: $e');
      return false;
    }
  }

  static Future<List<UserModel>> getAllUsersAdmin() async {
    try {
      final uri = Uri.parse('$adminServerBaseUrl/admin/users');
      final r = await http.get(uri, headers: await _headers());
      if (r.statusCode != 200) return [];
      final data = jsonDecode(r.body);
      final users =
          data is Map ? (data['users'] as List? ?? const []) : const [];
      return users
          .whereType<Map>()
          .map((u) => UserModel.fromJson(Map<String, dynamic>.from(u)))
          .toList();
    } catch (e) {
      debugPrint('Admin get all users error: $e');
      return [];
    }
  }

  static Future<UserModel?> getUserByUsername(String username) async {
    try {
      final uri = Uri.parse(
        '$adminServerBaseUrl/admin/users/${Uri.encodeComponent(username)}',
      );
      final r = await http.get(uri, headers: await _headers());
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body);
      final user = data is Map ? data['user'] : null;
      if (user == null || user is! Map) return null;
      return UserModel.fromJson(Map<String, dynamic>.from(user));
    } catch (e) {
      debugPrint('Admin get user error: $e');
      return null;
    }
  }

  /// Not implemented in the server admin API yet.
  static Future<bool> resetAllViewsAndFavorites() async => false;

  // -------- Posts / Comments --------

  static Future<List<PostModel>> getAllPostsAdmin() async {
    try {
      final uri = Uri.parse('$adminServerBaseUrl/admin/posts');
      final r = await http.get(uri, headers: await _headers());
      if (r.statusCode != 200) return [];
      final data = jsonDecode(r.body);
      final posts =
          data is Map ? (data['posts'] as List? ?? const []) : const [];
      return posts
          .whereType<Map>()
          .map((p) => PostModel.fromJson(Map<String, dynamic>.from(p)))
          .toList();
    } catch (e) {
      debugPrint('Admin get posts error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getAllCommentsAdmin() async {
    try {
      final uri = Uri.parse('$adminServerBaseUrl/admin/comments');
      final r = await http.get(uri, headers: await _headers());
      if (r.statusCode != 200) return [];
      final data = jsonDecode(r.body);
      final comments =
          data is Map ? (data['comments'] as List? ?? const []) : const [];
      return comments
          .whereType<Map>()
          .map((c) => Map<String, dynamic>.from(c))
          .toList();
    } catch (e) {
      debugPrint('Admin get comments error: $e');
      return [];
    }
  }

  static Future<bool> deletePostAdmin(String postId) async {
    try {
      final uri = Uri.parse(
        '$adminServerBaseUrl/admin/posts/${Uri.encodeComponent(postId)}',
      );
      final r = await http.delete(uri, headers: await _headers());
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Admin delete post error: $e');
      return false;
    }
  }

  static Future<bool> deleteCommentAdmin(String commentId) async {
    try {
      final uri = Uri.parse(
        '$adminServerBaseUrl/admin/comments/${Uri.encodeComponent(commentId)}',
      );
      final r = await http.delete(uri, headers: await _headers());
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Admin delete comment error: $e');
      return false;
    }
  }
}

/* LEGACY (disabled):
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/post_model.dart';
import '../models/user_model.dart';

/// Admin operations must run server-side (NEVER ship Supabase service role key in the app).
///
/// This service talks to the Node server in `server/` which holds privileged secrets.
class AdminService {
  /// Admin server base URL:
  /// - Android emulator: http://10.0.2.2:3000
  /// - Physical phone:  http://<YOUR_PC_LAN_IP>:3000
  static const String adminServerBaseUrl = 'http://10.0.2.2:3000';

  static const String _prefsAdminTokenKey = 'admin_token_v1';

  static Future<String?> _getAdminToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsAdminTokenKey);
  }

  static Future<void> _setAdminToken(String? token) async {
    final prefs = await SharedPreferences.getInstance();
    if (token == null || token.trim().isEmpty) {
      await prefs.remove(_prefsAdminTokenKey);
    } else {
      await prefs.setString(_prefsAdminTokenKey, token);
    }
  }

  static Future<Map<String, String>> _headers({bool authed = true}) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authed) {
      final token = await _getAdminToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  static Future<bool> login(String password) async {
    try {
      final uri = Uri.parse('$adminServerBaseUrl/admin/login');
      final r = await http.post(
        uri,
        headers: await _headers(authed: false),
        body: jsonEncode({'password': password}),
      );
      if (r.statusCode != 200) return false;
      final data = jsonDecode(r.body);
      final token = data is Map ? data['token']?.toString() : null;
      if (token == null || token.isEmpty) return false;
      await _setAdminToken(token);
      return true;
    } catch (e) {
      debugPrint('Admin login error: $e');
      return false;
    }
  }

  static Future<void> logout() async => _setAdminToken(null);

  // -------- Users --------

  /// Creates a user record via the admin server.
  /// (The server decides how to create Auth user / public.users row.)
  static Future<bool> createUserWithoutAuth(UserModel user) async {
    try {
      final uri = Uri.parse('$adminServerBaseUrl/admin/users');
      final r = await http.post(
        uri,
        headers: await _headers(),
        body: jsonEncode({'user': user.toJson()}),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Admin create user error: $e');
      return false;
    }
  }

  static Future<bool> addCVToEmployee({
    required String username,
    required Map<String, dynamic> cvData,
  }) async {
    return updateUser(
      username: username,
      data: {'cv_data': jsonEncode(cvData)},
    );
  }

  static Future<bool> updateUser({
    required String username,
    required Map<String, dynamic> data,
  }) async {
    try {
      final uri = Uri.parse(
        '$adminServerBaseUrl/admin/users/${Uri.encodeComponent(username)}',
      );
      final r = await http.patch(
        uri,
        headers: await _headers(),
        body: jsonEncode({'data': data}),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Admin update user error: $e');
      return false;
    }
  }

  static Future<bool> deleteUser(String username) async {
    try {
      final uri = Uri.parse(
        '$adminServerBaseUrl/admin/users/${Uri.encodeComponent(username)}',
      );
      final r = await http.delete(uri, headers: await _headers());
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Admin delete user error: $e');
      return false;
    }
  }

  static Future<List<UserModel>> getAllUsersAdmin() async {
    try {
      final uri = Uri.parse('$adminServerBaseUrl/admin/users');
      final r = await http.get(uri, headers: await _headers());
      if (r.statusCode != 200) return [];
      final data = jsonDecode(r.body);
      final users = data is Map ? (data['users'] as List? ?? const []) : const [];
      return users
          .whereType<Map>()
          .map((u) => UserModel.fromJson(Map<String, dynamic>.from(u)))
          .toList();
    } catch (e) {
      debugPrint('Admin get all users error: $e');
      return [];
    }
  }

  static Future<UserModel?> getUserByUsername(String username) async {
    try {
      final uri = Uri.parse(
        '$adminServerBaseUrl/admin/users/${Uri.encodeComponent(username)}',
      );
      final r = await http.get(uri, headers: await _headers());
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body);
      final user = data is Map ? data['user'] : null;
      if (user == null || user is! Map) return null;
      return UserModel.fromJson(Map<String, dynamic>.from(user));
    } catch (e) {
      debugPrint('Admin get user error: $e');
      return null;
    }
  }

  /// Not implemented in the server admin API yet.
  static Future<bool> resetAllViewsAndFavorites() async => false;

  // -------- Posts / Comments --------

  static Future<List<PostModel>> getAllPostsAdmin() async {
    try {
      final uri = Uri.parse('$adminServerBaseUrl/admin/posts');
      final r = await http.get(uri, headers: await _headers());
      if (r.statusCode != 200) return [];
      final data = jsonDecode(r.body);
      final posts = data is Map ? (data['posts'] as List? ?? const []) : const [];
      return posts
          .whereType<Map>()
          .map((p) => PostModel.fromJson(Map<String, dynamic>.from(p)))
          .toList();
    } catch (e) {
      debugPrint('Admin get posts error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getAllCommentsAdmin() async {
    try {
      final uri = Uri.parse('$adminServerBaseUrl/admin/comments');
      final r = await http.get(uri, headers: await _headers());
      if (r.statusCode != 200) return [];
      final data = jsonDecode(r.body);
      final comments =
          data is Map ? (data['comments'] as List? ?? const []) : const [];
      return comments
          .whereType<Map>()
          .map((c) => Map<String, dynamic>.from(c))
          .toList();
    } catch (e) {
      debugPrint('Admin get comments error: $e');
      return [];
    }
  }

  static Future<bool> deletePostAdmin(String postId) async {
    try {
      final uri = Uri.parse(
        '$adminServerBaseUrl/admin/posts/${Uri.encodeComponent(postId)}',
      );
      final r = await http.delete(uri, headers: await _headers());
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Admin delete post error: $e');
      return false;
    }
  }

  static Future<bool> deleteCommentAdmin(String commentId) async {
    try {
      final uri = Uri.parse(
        '$adminServerBaseUrl/admin/comments/${Uri.encodeComponent(commentId)}',
      );
      final r = await http.delete(uri, headers: await _headers());
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Admin delete comment error: $e');
      return false;
    }
  }
}

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:math';
import 'dart:convert';
import '../models/user_model.dart';
import '../models/post_model.dart';
import '../config/supabase_config.dart';

class AdminService {
  // ⚠️ مهم: Service Role Key - احفظه في مكان آمن ولا ترفعه إلى Git
  // يمكنك الحصول عليه من: Supabase Dashboard → Settings → API → Service Role Key
  // استبدل YOUR_SERVICE_ROLE_KEY_HERE بمفتاحك الحقيقي
  static const String serviceRoleKey =
      'YOUR_SERVICE_ROLE_KEY_HERE';

  // إنشاء Supabase Client مع Service Role (يتجاوز RLS)
  static SupabaseClient get _adminClient {
    return SupabaseClient(
      SupabaseConfig.supabaseUrl,
      serviceRoleKey,
    );
  }

  // التحقق من كلمة مرور المدير
  static const String adminPassword = 'CHANGE_ME'; // لا تضع كلمات مرور داخل التطبيق

  // إضافة مستخدم جديد بدون إنشاء حساب Auth
  static Future<bool> createUserWithoutAuth(UserModel user) async {
    try {
      // التحقق من Service Role Key
      if (serviceRoleKey == 'YOUR_SERVICE_ROLE_KEY_HERE') {
        debugPrint('❌ خطأ: يجب إضافة Service Role Key في admin_service.dart');
        debugPrint(
            '❌ اذهب إلى Supabase Dashboard → Settings → API → Service Role Key');
        return false;
      }

      // التحقق من البيانات المطلوبة في cvData (يجب أن تكون موجودة دائماً)
      if (user.cvData == null || user.cvData!.isEmpty) {
        debugPrint(
            '❌ يجب إدخال البيانات المطلوبة: الاسم الكامل، الجامعة، التخصص، مكان السكن');
        debugPrint('❌ cvData فارغ أو null');
        return false;
      }

      // التحقق من كل حقل مطلوب بشكل منفصل
      final fullName = user.cvData!['fullName']?.toString().trim() ?? '';
      final university = user.cvData!['university']?.toString().trim() ?? '';
      final major = user.cvData!['major']?.toString().trim() ?? '';
      final location = user.cvData!['location']?.toString().trim() ?? '';

      if (fullName.isEmpty ||
          university.isEmpty ||
          major.isEmpty ||
          location.isEmpty) {
        debugPrint(
            '❌ يجب إدخال البيانات المطلوبة: الاسم الكامل، الجامعة، التخصص، مكان السكن');
        debugPrint('❌ البيانات الحالية:');
        debugPrint(
            '   - fullName: ${fullName.isEmpty ? "❌ فارغ" : "✅ $fullName"}');
        debugPrint(
            '   - university: ${university.isEmpty ? "❌ فارغ" : "✅ $university"}');
        debugPrint('   - major: ${major.isEmpty ? "❌ فارغ" : "✅ $major"}');
        debugPrint(
            '   - location: ${location.isEmpty ? "❌ فارغ" : "✅ $location"}');
        debugPrint('❌ cvData كامل: ${user.cvData}');
        debugPrint('❌ cvData keys: ${user.cvData?.keys.toList()}');
        return false;
      }

      // التحقق من أن cvData يمكن تحويله إلى JSON
      try {
        final testJson = jsonEncode(user.cvData);
        debugPrint('✅ cvData يمكن تحويله إلى JSON بنجاح');
        debugPrint('📝 cvData JSON length: ${testJson.length}');
      } catch (e) {
        debugPrint('❌ خطأ في تحويل cvData إلى JSON: $e');
        return false;
      }

      // التحقق من اسم المستخدم غير مكرر (إذا كان موجوداً)
      if (user.username != null && user.username!.isNotEmpty) {
        debugPrint('🔍 التحقق من اسم المستخدم: ${user.username}');
        final existingUser = await _adminClient
            .from('users')
            .select('username')
            .eq('username', user.username!)
            .maybeSingle();

        if (existingUser != null) {
          debugPrint('❌ اسم المستخدم مستخدم بالفعل: ${user.username}');
          return false;
        }
        debugPrint('✅ اسم المستخدم متاح: ${user.username}');
      }

      // التحقق من البريد الإلكتروني غير مكرر في جدول users (إذا كان موجوداً)
      if (user.email != null && user.email!.isNotEmpty) {
        debugPrint(
            '🔍 التحقق من البريد الإلكتروني في قاعدة البيانات: ${user.email}');
        final existingEmail = await _adminClient
            .from('users')
            .select('email')
            .eq('email', user.email!)
            .maybeSingle();

        if (existingEmail != null) {
          debugPrint(
              '❌ البريد الإلكتروني مستخدم بالفعل في قاعدة البيانات: ${user.email}');
          return false;
        }
        debugPrint(
            '✅ البريد الإلكتروني غير موجود في قاعدة البيانات: ${user.email}');
      }

      debugPrint('📋 تقرير التحقق:');
      debugPrint('   - email: ${user.email ?? "غير محدد"}');
      debugPrint('   - username: ${user.username ?? "غير محدد"}');
      debugPrint('   - سيتم المتابعة...');

      // إذا لم يكن هناك email أو username، أنشئ profile مباشرة بدون Auth
      if ((user.email == null || user.email!.isEmpty) &&
          (user.username == null || user.username!.isEmpty)) {
        debugPrint('⚠️ إنشاء ملف بدون email/username (ملف إداري)');

        // إنشاء UUID v4 صالح
        try {
          String generateUUID() {
            final random = Random();
            String generateHex(int length) {
              final buffer = StringBuffer();
              for (int i = 0; i < length; i++) {
                buffer.write(random.nextInt(16).toRadixString(16));
              }
              return buffer.toString();
            }

            // UUID v4 format: xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx
            // y must be one of 8, 9, a, or b
            final y = ['8', '9', 'a', 'b'][random.nextInt(4)];
            return '${generateHex(8)}-${generateHex(4)}-4${generateHex(3)}-$y${generateHex(3)}-${generateHex(12)}';
          }

          final uuid = generateUUID();
          debugPrint('🔑 إنشاء UUID: $uuid');

          final insertData = {
            'id': uuid,
            'email': user
                .email, // ✅ احتفظ بـ email إذا كان موجوداً (حتى لو موجود في Auth)
            'username': user.username, // ✅ احتفظ بـ username إذا كان موجوداً
            'password': '',
            'user_type': user.userType,
            'cv_data': user.cvData != null ? jsonEncode(user.cvData) : null,
            'views_count': user.viewsCount,
            'viewed_by': user.viewedBy,
            'favorited_by': user.favoritedBy,
            'favorite_cvs': user.favoriteCVs,
            'has_paid': user.hasPaid,
            'profile_image_url': user.profileImageUrl,
            'company_image_url': user.companyImageUrl,
            'company_description': user.companyDescription,
            'is_admin_created': user.isAdminCreated, // ✅ إضافة is_admin_created
            'created_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          };

          debugPrint('📝 محاولة إدراج البيانات مع UUID: $uuid');
          debugPrint('📝 cv_data قبل التحويل: ${user.cvData}');
          debugPrint('📝 cv_data نوع البيانات: ${user.cvData.runtimeType}');
          final cvDataJson =
              user.cvData != null ? jsonEncode(user.cvData) : null;
          debugPrint('📝 cv_data بعد التحويل إلى JSON: $cvDataJson');

          // محاولة إدراج البيانات (بدون select لتجنب مشاكل الـ response)
          await _adminClient.from('users').insert(insertData);
          debugPrint('✅ تم إرسال البيانات إلى قاعدة البيانات');

          // التحقق من أن البيانات تم حفظها بالفعل مع cv_data
          await Future.delayed(const Duration(
              milliseconds: 1000)); // انتظار أطول للتأكد من الحفظ
          final verifyRecord = await _adminClient
              .from('users')
              .select('id, cv_data')
              .eq('id', uuid)
              .maybeSingle();

          if (verifyRecord != null) {
            // التحقق من أن cv_data تم حفظه بشكل صحيح
            final savedCvData = verifyRecord['cv_data'];
            if (savedCvData != null) {
              debugPrint('✅ تم إنشاء الملف الإداري بنجاح مع ID: $uuid');
              debugPrint('✅ cv_data تم حفظه بنجاح');
              return true;
            } else {
              debugPrint('⚠️ تحذير: السجل موجود لكن cv_data فارغ');
              debugPrint('⚠️ محاولة تحديث cv_data...');
              // محاولة تحديث cv_data
              await _adminClient.from('users').update({
                'cv_data': user.cvData != null ? jsonEncode(user.cvData) : null,
                'updated_at': DateTime.now().toIso8601String(),
              }).eq('id', uuid);
              debugPrint('✅ تم تحديث cv_data');
              return true;
            }
          } else {
            // إذا لم يُوجد السجل، قد تكون هناك مشكلة
            // لكن بما أن insert لم يرمِ خطأ، نعتبر العملية ناجحة
            debugPrint(
                '⚠️ تحذير: السجل غير موجود بعد insert، لكن insert لم يرمِ خطأ');
            debugPrint('⚠️ البيانات قد تكون تم حفظها - نعتبرها ناجحة');
            return true;
          }
        } catch (insertError) {
          debugPrint('❌ فشل إنشاء الملف الإداري: $insertError');
          debugPrint('❌ نوع الخطأ: ${insertError.runtimeType}');
          if (insertError is PostgrestException) {
            debugPrint('❌ تفاصيل Postgrest: ${insertError.message}');
            debugPrint('❌ الكود: ${insertError.code}');
            debugPrint('❌ التفاصيل: ${insertError.details}');
            debugPrint('❌ Hint: ${insertError.hint}');
          }
          return false; // إرجاع false بدلاً من رمي الخطأ
        }
      }

      // إنشاء حساب Auth أولاً للحصول على UUID صحيح (إذا كان هناك email)
      // استخدام Service Role Key لإنشاء حساب بدون تأكيد البريد
      if (user.email != null && user.email!.isNotEmpty) {
        debugPrint(
            '🔐 محاولة إنشاء حساب Auth للبريد الإلكتروني: ${user.email}');
        try {
          final authResponse = await _adminClient.auth.admin.createUser(
            AdminUserAttributes(
              email: user.email!,
              password:
                  'temp_password_${DateTime.now().millisecondsSinceEpoch}', // كلمة مرور مؤقتة
              emailConfirm: true, // تأكيد البريد تلقائياً
              userMetadata: {
                if (user.username != null && user.username!.isNotEmpty)
                  'username': user.username,
                'user_type': user.userType,
              },
            ),
          );

          if (authResponse.user == null) {
            debugPrint(
                '❌ فشل إنشاء الحساب في Auth - authResponse.user هو null');
            return false;
          }

          final userId = authResponse.user!.id;
          debugPrint('✅ ✅ تم إنشاء حساب Auth بنجاح: $userId');
          debugPrint('📧 البريد الإلكتروني: ${authResponse.user!.email}');

          // انتظار قليلاً للتأكد من أن الـ Trigger قام بإنشاء السجل
          await Future.delayed(const Duration(milliseconds: 1000));

          // التحقق من أن السجل تم إنشاؤه تلقائياً
          final userRecord = await _adminClient
              .from('users')
              .select('id')
              .eq('id', userId)
              .maybeSingle();

          if (userRecord != null) {
            // تحديث بيانات المستخدم في جدول users
            await _adminClient.from('users').update({
              'email': user.email,
              'username': user.username,
              'password': '', // لا حاجة لكلمة مرور
              'user_type': user.userType,
              'cv_data': user.cvData != null ? jsonEncode(user.cvData) : null,
              'views_count': user.viewsCount,
              'viewed_by': user.viewedBy,
              'favorited_by': user.favoritedBy,
              'favorite_cvs': user.favoriteCVs,
              'has_paid': user.hasPaid,
              'profile_image_url': user.profileImageUrl,
              'company_image_url': user.companyImageUrl,
              'company_description': user.companyDescription,
              'is_admin_created':
                  user.isAdminCreated, // ✅ إضافة is_admin_created
              'updated_at': DateTime.now().toIso8601String(),
            }).eq('id', userId);

            // التحقق من أن cv_data تم حفظه بشكل صحيح
            await Future.delayed(const Duration(milliseconds: 500));
            final verifyCvData = await _adminClient
                .from('users')
                .select('cv_data')
                .eq('id', userId)
                .maybeSingle();

            if (verifyCvData != null && verifyCvData['cv_data'] != null) {
              debugPrint('✅ ✅ ✅ تم إنشاء الموظف بنجاح مع Auth! ✅ ✅ ✅');
              debugPrint('✅ المستخدم: ${user.username ?? user.email}');
              debugPrint('✅ cv_data تم حفظه بنجاح');
              return true;
            } else {
              debugPrint(
                  '⚠️ تحذير: cv_data لم يُحفظ بشكل صحيح، محاولة إعادة الحفظ...');
              // محاولة إعادة حفظ cv_data
              await _adminClient.from('users').update({
                'cv_data': user.cvData != null ? jsonEncode(user.cvData) : null,
                'updated_at': DateTime.now().toIso8601String(),
              }).eq('id', userId);
              debugPrint('✅ تم إعادة حفظ cv_data');
              debugPrint('✅ ✅ ✅ تم إنشاء الموظف بنجاح مع Auth! ✅ ✅ ✅');
              return true;
            }
          } else {
            // إذا لم يُنشأ تلقائياً، أنشئه يدوياً
            debugPrint(
                '⚠️ السجل لم يُنشأ تلقائياً بواسطة Trigger. محاولة إنشائه يدوياً...');
            await _adminClient.from('users').insert({
              'id': userId,
              'email': user.email,
              'username': user.username,
              'password': '',
              'user_type': user.userType,
              'cv_data': user.cvData != null ? jsonEncode(user.cvData) : null,
              'views_count': user.viewsCount,
              'viewed_by': user.viewedBy,
              'favorited_by': user.favoritedBy,
              'favorite_cvs': user.favoriteCVs,
              'has_paid': user.hasPaid,
              'profile_image_url': user.profileImageUrl,
              'company_image_url': user.companyImageUrl,
              'company_description': user.companyDescription,
              'is_admin_created':
                  user.isAdminCreated, // ✅ إضافة is_admin_created
              'created_at': DateTime.now().toIso8601String(),
              'updated_at': DateTime.now().toIso8601String(),
            });

            // التحقق من أن cv_data تم حفظه بشكل صحيح
            await Future.delayed(const Duration(milliseconds: 500));
            final verifyCvData2 = await _adminClient
                .from('users')
                .select('cv_data')
                .eq('id', userId)
                .maybeSingle();

            if (verifyCvData2 != null && verifyCvData2['cv_data'] != null) {
              debugPrint(
                  '✅ ✅ ✅ تم إنشاء الموظف بنجاح مع Auth (تم إنشاؤه يدوياً)! ✅ ✅ ✅');
              debugPrint('✅ المستخدم: ${user.username ?? user.email}');
              debugPrint('✅ cv_data تم حفظه بنجاح');
              return true;
            } else {
              debugPrint(
                  '⚠️ تحذير: cv_data لم يُحفظ بشكل صحيح، محاولة إعادة الحفظ...');
              // محاولة إعادة حفظ cv_data
              await _adminClient.from('users').update({
                'cv_data': user.cvData != null ? jsonEncode(user.cvData) : null,
                'updated_at': DateTime.now().toIso8601String(),
              }).eq('id', userId);
              debugPrint('✅ تم إعادة حفظ cv_data');
              debugPrint(
                  '✅ ✅ ✅ تم إنشاء الموظف بنجاح مع Auth (تم إنشاؤه يدوياً)! ✅ ✅ ✅');
              return true;
            }
          }
        } on AuthException catch (authError) {
          debugPrint('❌ خطأ في Auth: ${authError.message}');

          // إذا كان الخطأ بسبب email موجود، أنشئ السجل مباشرة بدون Auth
          if (authError.message.toLowerCase().contains('already registered') ||
              authError.message.toLowerCase().contains('email already') ||
              authError.message.toLowerCase().contains('user already')) {
            debugPrint('⚠️ Email موجود في Auth، سننشئ ملف بدون Auth مباشرة');

            // إنشاء UUID وإنشاء السجل مباشرة
            try {
              String generateUUID() {
                final random = Random();
                String generateHex(int length) {
                  final buffer = StringBuffer();
                  for (int i = 0; i < length; i++) {
                    buffer.write(random.nextInt(16).toRadixString(16));
                  }
                  return buffer.toString();
                }

                final y = ['8', '9', 'a', 'b'][random.nextInt(4)];
                return '${generateHex(8)}-${generateHex(4)}-4${generateHex(3)}-$y${generateHex(3)}-${generateHex(12)}';
              }

              final uuid = generateUUID();
              debugPrint('🔑 إنشاء UUID: $uuid');

              final cvDataJson =
                  user.cvData != null ? jsonEncode(user.cvData) : null;
              debugPrint(
                  '📝 cv_data JSON: ${cvDataJson?.substring(0, cvDataJson.length > 100 ? 100 : cvDataJson.length)}${cvDataJson != null && cvDataJson.length > 100 ? "..." : ""}');

              final insertData = {
                'id': uuid,
                'email': user.email,
                'username': user.username,
                'password': '',
                'user_type': user.userType,
                'cv_data': cvDataJson,
                'views_count': user.viewsCount,
                'viewed_by': user.viewedBy,
                'favorited_by': user.favoritedBy,
                'favorite_cvs': user.favoriteCVs,
                'has_paid': user.hasPaid,
                'profile_image_url': user.profileImageUrl,
                'company_image_url': user.companyImageUrl,
                'company_description': user.companyDescription,
                'is_admin_created': user.isAdminCreated,
                'created_at': DateTime.now().toIso8601String(),
                'updated_at': DateTime.now().toIso8601String(),
              };

              debugPrint('📤 محاولة إدراج السجل في قاعدة البيانات...');
              await _adminClient.from('users').insert(insertData);
              debugPrint('✅ تم إرسال البيانات إلى قاعدة البيانات بنجاح');
              debugPrint(
                  '✅ تم إنشاء المستخدم بدون Auth بنجاح: ${user.username ?? user.email ?? uuid}');

              // التحقق من الحفظ
              debugPrint('🔍 التحقق من حفظ البيانات...');
              await Future.delayed(const Duration(milliseconds: 500));
              final verifyRecord = await _adminClient
                  .from('users')
                  .select('id, cv_data')
                  .eq('id', uuid)
                  .maybeSingle();

              if (verifyRecord != null) {
                if (verifyRecord['cv_data'] != null) {
                  debugPrint('✅ تم التحقق: cv_data موجود في قاعدة البيانات');
                  debugPrint('✅ ✅ ✅ تم إنشاء الموظف بنجاح! ✅ ✅ ✅');
                  return true;
                } else {
                  debugPrint(
                      '⚠️ تحذير: السجل موجود لكن cv_data فارغ، محاولة التحديث...');
                  // محاولة تحديث cv_data
                  await _adminClient.from('users').update({
                    'cv_data': cvDataJson,
                    'updated_at': DateTime.now().toIso8601String(),
                  }).eq('id', uuid);
                  debugPrint('✅ تم تحديث cv_data');
                  debugPrint('✅ ✅ ✅ تم إنشاء الموظف بنجاح! ✅ ✅ ✅');
                  return true;
                }
              } else {
                debugPrint('❌ خطأ: السجل غير موجود بعد insert');
                return false;
              }
            } catch (insertError) {
              debugPrint('❌ فشل إنشاء الملف بدون Auth: $insertError');
              if (insertError is PostgrestException) {
                debugPrint('❌ تفاصيل Postgrest: ${insertError.message}');
              }
              return false;
            }
          }

          debugPrint('❌ لا يمكن إنشاء حساب: ${authError.message}');
          return false;
        }
      } else {
        // إذا لم يكن هناك email، أنشئ profile مباشرة بدون Auth
        String generateUUID() {
          final random = Random();
          String generateHex(int length) {
            final buffer = StringBuffer();
            for (int i = 0; i < length; i++) {
              buffer.write(random.nextInt(16).toRadixString(16));
            }
            return buffer.toString();
          }

          final y = ['8', '9', 'a', 'b'][random.nextInt(4)];
          return '${generateHex(8)}-${generateHex(4)}-4${generateHex(3)}-$y${generateHex(3)}-${generateHex(12)}';
        }

        final uuid = generateUUID();
        debugPrint('🔑 إنشاء UUID: $uuid');

        try {
          final insertData = {
            'id': uuid,
            'email': null,
            'username': user.username,
            'password': '',
            'user_type': user.userType,
            'cv_data': user.cvData != null ? jsonEncode(user.cvData) : null,
            'views_count': user.viewsCount,
            'viewed_by': user.viewedBy,
            'favorited_by': user.favoritedBy,
            'favorite_cvs': user.favoriteCVs,
            'has_paid': user.hasPaid,
            'profile_image_url': user.profileImageUrl,
            'company_image_url': user.companyImageUrl,
            'company_description': user.companyDescription,
            'is_admin_created': user.isAdminCreated, // ✅ إضافة is_admin_created
            'created_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          };

          debugPrint('📝 محاولة إدراج البيانات مع UUID: $uuid');
          debugPrint('📝 cv_data keys: ${user.cvData?.keys.toList()}');
          debugPrint(
              '📝 cv_data JSON: ${user.cvData != null ? jsonEncode(user.cvData) : "null"}');

          // محاولة إدراج البيانات (بدون select لتجنب مشاكل الـ response)
          await _adminClient.from('users').insert(insertData);
          debugPrint('✅ تم إرسال البيانات إلى قاعدة البيانات');

          // التحقق من أن البيانات تم حفظها بالفعل مع cv_data
          await Future.delayed(const Duration(
              milliseconds: 1000)); // انتظار أطول للتأكد من الحفظ
          final verifyRecord = await _adminClient
              .from('users')
              .select('id, cv_data')
              .eq('id', uuid)
              .maybeSingle();

          if (verifyRecord != null) {
            // التحقق من أن cv_data تم حفظه بشكل صحيح
            final savedCvData = verifyRecord['cv_data'];
            if (savedCvData != null) {
              debugPrint(
                  '✅ تم إنشاء الملف الإداري بنجاح: ${user.username ?? "بدون اسم"}');
              debugPrint('✅ cv_data تم حفظه بنجاح');
              return true;
            } else {
              debugPrint('⚠️ تحذير: السجل موجود لكن cv_data فارغ');
              debugPrint('⚠️ محاولة تحديث cv_data...');
              // محاولة تحديث cv_data
              await _adminClient.from('users').update({
                'cv_data': user.cvData != null ? jsonEncode(user.cvData) : null,
                'updated_at': DateTime.now().toIso8601String(),
              }).eq('id', uuid);
              debugPrint('✅ تم تحديث cv_data');
              return true;
            }
          } else {
            // إذا لم يُوجد السجل، قد تكون هناك مشكلة
            // لكن بما أن insert لم يرمِ خطأ، نعتبر العملية ناجحة
            debugPrint(
                '⚠️ تحذير: السجل غير موجود بعد insert، لكن insert لم يرمِ خطأ');
            debugPrint('⚠️ البيانات قد تكون تم حفظها - نعتبرها ناجحة');
            return true;
          }
        } catch (insertError) {
          debugPrint('❌ فشل إنشاء الملف الإداري: $insertError');
          if (insertError is PostgrestException) {
            debugPrint('❌ تفاصيل Postgrest: ${insertError.message}');
            debugPrint('❌ الكود: ${insertError.code}');
            debugPrint('❌ التفاصيل: ${insertError.details}');
            debugPrint('❌ Hint: ${insertError.hint}');
          }
          return false; // إرجاع false بدلاً من رمي الخطأ
        }
      }
    } catch (e) {
      debugPrint('❌ خطأ في إنشاء المستخدم: $e');
      debugPrint('❌ نوع الخطأ: ${e.runtimeType}');
      if (e is PostgrestException) {
        debugPrint('❌ تفاصيل Postgrest: ${e.message}');
        debugPrint('❌ الكود: ${e.code}');
      }
      return false;
    }
  }

  // إضافة سيرة ذاتية لموظف موجود
  static Future<bool> addCVToEmployee({
    required String username,
    required Map<String, dynamic> cvData,
  }) async {
    try {
      await _adminClient.from('users').update({
        'cv_data': jsonEncode(cvData), // ✅ إضافة jsonEncode هنا
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('username', username);

      debugPrint('✅ تم تحديث السيرة الذاتية: $username');
      return true;
    } catch (e) {
      debugPrint('❌ خطأ في تحديث السيرة الذاتية: $e');
      return false;
    }
  }

  // تحديث بيانات مستخدم موجود
  static Future<bool> updateUser({
    required String username,
    required Map<String, dynamic> data,
  }) async {
    try {
      await _adminClient.from('users').update({
        ...data,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('username', username);

      debugPrint('✅ تم تحديث المستخدم: $username');
      return true;
    } catch (e) {
      debugPrint('❌ خطأ في تحديث المستخدم: $e');
      return false;
    }
  }

  // حذف مستخدم
  static Future<bool> deleteUser(String username) async {
    try {
      await _adminClient.from('users').delete().eq('username', username);

      debugPrint('✅ تم حذف المستخدم: $username');
      return true;
    } catch (e) {
      debugPrint('❌ خطأ في حذف المستخدم: $e');
      return false;
    }
  }

  // الحصول على جميع المستخدمين
  static Future<List<UserModel>> getAllUsersAdmin() async {
    try {
      final response = await _adminClient
          .from('users')
          .select()
          .order('created_at', ascending: false);

      return (response as List)
          .map((user) => UserModel.fromJson(user))
          .toList();
    } catch (e) {
      debugPrint('Error getting all users: $e');
      return [];
    }
  }

  // الحصول على مستخدم بواسطة username
  static Future<UserModel?> getUserByUsername(String username) async {
    try {
      final response = await _adminClient
          .from('users')
          .select()
          .eq('username', username)
          .maybeSingle();

      if (response == null) return null;

      return UserModel.fromJson(response);
    } catch (e) {
      debugPrint('Error getting user by username: $e');
      return null;
    }
  }

  // إعادة تعيين جميع المشاهدات والمفضلة لكل الحسابات
  static Future<bool> resetAllViewsAndFavorites() async {
    try {
      debugPrint('🔄 بدء إعادة تعيين المشاهدات والمفضلة...');

      // الحصول على جميع المستخدمين
      final allUsers = await _adminClient
          .from('users')
          .select('id, username')
          .order('created_at', ascending: false);

      int updatedCount = 0;

      for (var user in allUsers) {
        try {
          await _adminClient.from('users').update({
            'views_count': 0,
            'viewed_by': [],
            'favorited_by': [],
            'favorite_cvs': [],
            'updated_at': DateTime.now().toIso8601String(),
          }).eq('id', user['id']);

          updatedCount++;
        } catch (e) {
          debugPrint('⚠️ خطأ في تحديث المستخدم ${user['username']}: $e');
        }
      }

      debugPrint('✅ تم إعادة تعيين المشاهدات والمفضلة لـ $updatedCount مستخدم');
      return true;
    } catch (e) {
      debugPrint('❌ خطأ في إعادة تعيين المشاهدات والمفضلة: $e');
      return false;
    }
  }

  // ===== Admin: Posts / Comments =====

  static Future<List<PostModel>> getAllPostsAdmin() async {
    try {
      final response = await _adminClient
          .from('posts')
          .select()
          .order('created_at', ascending: false);

      return (response as List)
          .map((row) => PostModel.fromJson(row as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error getting all posts (admin): $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getAllCommentsAdmin() async {
    try {
      final response = await _adminClient
          .from('post_comments')
          .select(
              'id, post_id, author_username, author_type, content, created_at')
          .order('created_at', ascending: false);

      return (response as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    } catch (e) {
      debugPrint('Error getting all comments (admin): $e');
      return [];
    }
  }

  static Future<bool> deletePostAdmin(String postId) async {
    try {
      await _adminClient.from('post_comments').delete().eq('post_id', postId);
      await _adminClient.from('posts').delete().eq('id', postId);
      return true;
    } catch (e) {
      debugPrint('Error deleting post (admin): $e');
      return false;
    }
  }

  static Future<bool> deleteCommentAdmin(String commentId) async {
    try {
      await _adminClient.from('post_comments').delete().eq('id', commentId);
      return true;
    } catch (e) {
      debugPrint('Error deleting comment (admin): $e');
      return false;
    }
  }
}
*/
