import 'package:flutter/foundation.dart' show debugPrint;
import 'dart:convert';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';
import '../config/supabase_config.dart';
import 'ai_service.dart';

class UserService {
  static final SupabaseClient _supabase = SupabaseConfig.client;
  static final StreamController<UserModel> userUpdates =
      StreamController<UserModel>.broadcast();

  // Best-effort cache for the last known signed-in user.
  // Helps when SELECT on `users` is blocked (RLS) but username/userType are needed.
  static UserModel? _cachedCurrentUser;

  static int popularityScoreFromUser(UserModel user) {
    final raw = user.cvData?['popularity_score'];
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  static int _popularityFromAnyCv(dynamic cv) {
    if (cv == null) return 0;
    if (cv is Map) {
      final raw = cv['popularity_score'];
      if (raw is num) return raw.toInt();
      return int.tryParse(raw?.toString() ?? '') ?? 0;
    }
    return 0;
  }

  static Future<void> adjustPopularityForUsername({
    required String targetUsername,
    required int delta,
  }) async {
    final u = targetUsername.trim();
    if (u.isEmpty || delta == 0) return;
    try {
      final row = await _supabase
          .from('users')
          .select('cv_data')
          .eq('username', u)
          .maybeSingle();
      if (row == null) return;

      final currentCvRaw = row['cv_data'];
      Map<String, dynamic> currentCv;
      if (currentCvRaw is Map) {
        currentCv = Map<String, dynamic>.from(currentCvRaw);
      } else if (currentCvRaw is String) {
        try {
          final decoded = jsonDecode(currentCvRaw);
          currentCv = decoded is Map
              ? Map<String, dynamic>.from(decoded)
              : <String, dynamic>{};
        } catch (_) {
          currentCv = <String, dynamic>{};
        }
      } else {
        currentCv = <String, dynamic>{};
      }

      final current = _popularityFromAnyCv(currentCv);
      final next = (current + delta) < 0 ? 0 : (current + delta);
      currentCv['popularity_score'] = next;

      await _supabase.from('users').update({
        'cv_data': currentCv,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('username', u);

      // If this is the current signed-in user, refresh and notify so UI updates.
      final meId = _supabase.auth.currentUser?.id;
      if (meId != null) {
        final me = await getCurrentUser();
        if (me?.username == u) {
          // getCurrentUser() already notifies via _notify(model).
        }
      }
    } catch (e) {
      debugPrint('Error adjusting popularity for $u: $e');
    }
  }

  static void _notify(UserModel user) {
    try {
      _cachedCurrentUser = user;
      userUpdates.add(user);
    } catch (_) {
      // ignore
    }
  }

  // التحقق من اسم المستخدم غير مكرر
  static Future<bool> isUsernameAvailable(String username) async {
    try {
      final response = await _supabase
          .from('users')
          .select('username')
          .eq('username', username)
          .maybeSingle();
      
      return response == null;
    } catch (e) {
      debugPrint('Error checking username availability: $e');
      return false;
    }
  }

  // تسجيل مستخدم جديد
  static Future<bool> registerUser(UserModel user) async {
    try {
      // التحقق من وجود email و username (مطلوبان للتسجيل العادي)
      if (user.email == null || user.email!.isEmpty) {
        debugPrint('❌ البريد الإلكتروني مطلوب للتسجيل');
        return false;
      }
      if (user.username == null || user.username!.isEmpty) {
        debugPrint('❌ اسم المستخدم مطلوب للتسجيل');
        return false;
      }

      // التحقق من اسم المستخدم
      if (!await isUsernameAvailable(user.username!)) {
        debugPrint('❌ اسم المستخدم مستخدم بالفعل: ${user.username}');
        return false;
      }

      // إنشاء حساب في Supabase Auth
      // ملاحظة: Database Trigger سينشئ السجل في جدول users تلقائياً
      final authResponse = await _supabase.auth.signUp(
        email: user.email!,
        password: user.password,
        data: {
          'username': user.username!,
          'user_type': user.userType,
        },
      );

      // التحقق من نجاح العملية
      if (authResponse.user == null) {
        debugPrint('❌ فشل إنشاء الحساب في Auth');
        return false;
      }

      debugPrint('✅ تم إنشاء الحساب في Auth: ${authResponse.user!.id}');
      
      // ✅ الـ Trigger سينشئ السجل تلقائياً
      // انتظر قليلاً للتأكد من أن الـ Trigger قام بإنشاء السجل
      await Future.delayed(const Duration(milliseconds: 1000));
      
      // التحقق من أن السجل تم إنشاؤه
      final userRecord = await _supabase
          .from('users')
          .select('id, username')
          .eq('id', authResponse.user!.id)
          .maybeSingle();
      
      if (userRecord == null) {
        debugPrint('⚠️ تحذير: السجل لم يُنشأ تلقائياً. محاولة إنشاؤه يدوياً...');
        try {
          await _supabase.from('users').insert({
            'id': authResponse.user!.id,
            'email': user.email!,
            'username': user.username!,
            'password': '',
            'user_type': user.userType,
            'cv_data': user.cvData,
            'views_count': user.viewsCount,
            'viewed_by': user.viewedBy,
            'favorited_by': user.favoritedBy,
            'favorite_cvs': user.favoriteCVs,
            'has_paid': user.hasPaid,
            'profile_image_url': user.profileImageUrl,
            'company_image_url': user.companyImageUrl,
            'company_description': user.companyDescription,
            'is_admin_created': false, // المستخدمون العاديون ليسوا ملفات إدارية
            'created_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          });
          debugPrint('✅ تم إنشاء السجل يدوياً');
        } catch (insertError) {
          debugPrint('❌ فشل إنشاء السجل يدوياً: $insertError');
          // محاولة حذف الحساب من Auth إذا أمكن (لكن هذا يتطلب Service Role Key)
          return false;
        }
      } else {
        debugPrint('✅ تم إنشاء السجل تلقائياً بواسطة Trigger');
      }

      return true;
    } on AuthException catch (e) {
      // معالجة أخطاء المصادقة
      debugPrint('❌ Auth error: ${e.message}');
      
      // إذا كان البريد الإلكتروني مستخدم بالفعل
      if (e.message.toLowerCase().contains('user already registered') ||
          e.message.toLowerCase().contains('email already') ||
          e.message.toLowerCase().contains('already registered')) {
        debugPrint('❌ البريد الإلكتروني مستخدم بالفعل: ${user.email ?? ""}');
        return false;
      }
      
      return false;
    } catch (e) {
      debugPrint('❌ Error registering user: $e');
      return false;
    }
  }

  // تسجيل الدخول
  static Future<UserModel?> login(String username, String password, {String? userType}) async {
    try {
      // الحصول على المستخدم من جدول users للحصول على email
      final userResponse = await _supabase
          .from('users')
          .select()
          .eq('username', username)
          .maybeSingle();

      if (userResponse == null) return null;

      // التحقق من نوع المستخدم إذا كان محدداً
      if (userType != null && userResponse['user_type'] != userType) {
        return null;
      }

      // التحقق من وجود email
      if (userResponse['email'] == null || userResponse['email'].toString().isEmpty) {
        debugPrint('❌ هذا الحساب لا يحتوي على بريد إلكتروني (ملف إداري)');
        return null;
      }

      // تسجيل الدخول باستخدام Supabase Auth
      try {
        final authResponse = await _supabase.auth.signInWithPassword(
          email: userResponse['email'].toString(),
          password: password,
        );

        if (authResponse.user == null) return null;

        // إرجاع بيانات المستخدم (بدون password)
        final userData = Map<String, dynamic>.from(userResponse);
        userData['password'] = ''; // لا نعيد كلمة المرور
        return UserModel.fromJson(userData);
      } on AuthException catch (e) {
        // معالجة أخطاء المصادقة بشكل أفضل
        debugPrint('Auth error: ${e.message} - ${e.statusCode}');
        
        // إذا كان الخطأ متعلق بتأكيد البريد الإلكتروني
        if (e.message.toLowerCase().contains('email not confirmed') || 
            e.message.toLowerCase().contains('email_not_confirmed') ||
            e.message.toLowerCase().contains('not confirmed')) {
          // إعادة إرسال رابط التأكيد
          try {
            await _supabase.auth.resend(
              type: OtpType.signup,
              email: userResponse['email'],
            );
            debugPrint('Confirmation email resent to: ${userResponse['email']}');
          } catch (resendError) {
            debugPrint('Error resending confirmation email: $resendError');
          }
        }
        rethrow; // إعادة رمي الخطأ ليتم معالجته في login_screen
      }
    } catch (e) {
      debugPrint('Error logging in: $e');
      rethrow; // إعادة رمي الخطأ ليتم معالجته في login_screen
    }
  }

  // الحصول على المستخدم الحالي
  static Future<UserModel?> getCurrentUser() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return null;

      final response = await _supabase
          .from('users')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      if (response == null) return _cachedCurrentUser;

      final model = UserModel.fromJson(response);
      _notify(model);
      return model;
    } catch (e) {
      debugPrint('Error getting current user: $e');
      return _cachedCurrentUser;
    }
  }

  /// Force refresh current user from database and notify listeners.
  static Future<UserModel?> refreshCurrentUser() async {
    // Currently same as getCurrentUser (always hits DB anyway), but kept explicit.
    return getCurrentUser();
  }

  // تحديث بيانات المستخدم
  static Future<void> updateUser(UserModel user) async {
    try {
      final currentUser = _supabase.auth.currentUser;
      if (currentUser == null) return;

      await _supabase.from('users').update({
        'email': user.email,
        'username': user.username,
        'user_type': user.userType,
        'cv_data': user.cvData,
        'views_count': user.viewsCount,
        'viewed_by': user.viewedBy,
        'favorited_by': user.favoritedBy,
        'favorite_cvs': user.favoriteCVs,
        'has_paid': user.hasPaid,
        'profile_image_url': user.profileImageUrl,
        'company_image_url': user.companyImageUrl,
        'company_description': user.companyDescription,
        'is_admin_created': user.isAdminCreated,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', currentUser.id);
      _notify(user);
    } catch (e) {
      debugPrint('Error updating user: $e');
    }
  }

  // (Secret game removed)

  // تسجيل الخروج
  static Future<void> logout() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      // Clear AI chat history immediately when leaving the account.
      await AIService.clearHistoryForUser(userId);
      await _supabase.auth.signOut();
      _cachedCurrentUser = null;
    } catch (e) {
      debugPrint('Error logging out: $e');
    }
  }

  // الحصول على جميع الموظفين الذين لديهم سيرة ذاتية
  static Future<List<UserModel>> getAllEmployeesWithCV() async {
    try {
      final response = await _supabase
          .from('users')
          .select()
          .eq('user_type', 'employee')
          .not('cv_data', 'is', null)
          .order('created_at', ascending: false);

      debugPrint('📊 عدد الموظفين المسترجعين من قاعدة البيانات: ${(response as List).length}');

      // تصفية الموظفين الذين لديهم cv_data غير فارغ
      final employees = (response as List)
          .map((user) {
            // ✅ إضافة debug logs هنا
            final rawCvData = user['cv_data'];
            debugPrint('📝 نوع cv_data: ${rawCvData.runtimeType}');
            debugPrint('📝 قيمة cv_data: $rawCvData');
            
            final userModel = UserModel.fromJson(user);
            
            // ✅ إضافة debug logs بعد التحويل
            if (userModel.cvData != null) {
              debugPrint('✅ تم تحويل cv_data بنجاح');
              debugPrint('📝 fullName: ${userModel.cvData!['fullName']}');
            } else {
              debugPrint('❌ فشل تحويل cv_data - أصبح null');
            }
            
            return userModel;
          })
          .where((user) {
            // التأكد من وجود cv_data وليس فارغاً
            final cvData = user.cvData;
            if (cvData == null || cvData.isEmpty) {
              debugPrint('❌ تم استبعاد موظف - cv_data فارغ أو null');
              return false;
            }
            // يجب أن يحتوي على fullName على الأقل
            final hasFullName = cvData.containsKey('fullName') && 
                   cvData['fullName'] != null && 
                   cvData['fullName'].toString().isNotEmpty;
            
            if (!hasFullName) {
              debugPrint('❌ تم استبعاد موظف - fullName غير موجود أو فارغ');
              debugPrint('📝 cvData keys: ${cvData.keys.toList()}');
            }
            
            return hasFullName;
          })
          .toList();
      
      // Sort by popularity (descending)
      employees.sort((a, b) =>
          popularityScoreFromUser(b).compareTo(popularityScoreFromUser(a)));

      debugPrint('✅ عدد الموظفين بعد التصفية: ${employees.length}');
      return employees;
    } catch (e) {
      debugPrint('Error getting employees with CV: $e');
      return [];
    }
  }

  // الحصول على جميع المستخدمين (للشركات والموظفين)
  static Future<List<UserModel>> getAllUsers() async {
    try {
      final response = await _supabase
          .from('users')
          .select();

      final list =
          (response as List).map((user) => UserModel.fromJson(user)).toList();

      list.sort((a, b) =>
          popularityScoreFromUser(b).compareTo(popularityScoreFromUser(a)));
      return list;
    } catch (e) {
      debugPrint('Error getting all users: $e');
      return [];
    }
  }

  // الحصول على مستخدم بواسطة اسم المستخدم
  static Future<UserModel?> getUserByUsername(String username) async {
    try {
      final response = await _supabase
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

  /// Mark a user profile as viewed by another user (once).
  /// Returns the updated views_count if the RPC returns it.
  ///
  /// This uses the database function `public.update_views_count` which is meant
  /// to be SECURITY DEFINER to work even when RLS blocks direct updates.
  static Future<int?> markProfileAsViewed({
    required String targetUsername,
    required String viewerUsername,
  }) async {
    final t = targetUsername.trim();
    final v = viewerUsername.trim();
    if (t.isEmpty || v.isEmpty || t == v) return null;

    try {
      final res = await _supabase.rpc(
        'update_views_count',
        params: {
          'target_username': t,
          'viewer_username': v,
        },
      );

      final updated = res is int ? res : (res is num ? res.toInt() : null);
      if (updated != null) {
        // Count a successful "new view" as +10 popularity.
        // The RPC is expected to only update once per viewer/target.
        adjustPopularityForUsername(targetUsername: t, delta: 10);
      }
      return updated;
    } catch (e) {
      debugPrint('Error marking profile as viewed (RPC): $e');
      return null;
    }
  }

  // تسجيل قراءة السيرة الذاتية من قبل شركة
  static Future<void> markCVAsViewed(String employeeUsername, String companyUsername) async {
    try {
      // Keep backward-compatible name; internally use the shared RPC.
      await markProfileAsViewed(
        targetUsername: employeeUsername,
        viewerUsername: companyUsername,
      );
    } catch (e) {
      debugPrint('Error marking CV as viewed: $e');
    }
  }

  // إضافة/إزالة السيرة الذاتية من المفضلة
  static Future<bool> toggleFavoriteCV(String employeeUsername, String companyUsername) async {
    try {
      final company = await getUserByUsername(companyUsername);
      final employee = await getUserByUsername(employeeUsername);
      
      if (company == null || employee == null) return false;

      final isFavorite = company.favoriteCVs.contains(employeeUsername);
      final updatedFavoriteCVs = isFavorite
          ? company.favoriteCVs.where((u) => u != employeeUsername).toList()
          : [...company.favoriteCVs, employeeUsername];

      // تحديث قائمة المفضلة للشركة
      await _supabase.from('users').update({
        'favorite_cvs': updatedFavoriteCVs,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('username', companyUsername);

      // تحديث قائمة favoritedBy للموظف
      final updatedFavoritedBy = isFavorite
          ? employee.favoritedBy.where((u) => u != companyUsername).toList()
          : [...employee.favoritedBy, companyUsername];

      await _supabase.from('users').update({
        'favorited_by': updatedFavoritedBy,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('username', employeeUsername);

      return !isFavorite;
    } catch (e) {
      debugPrint('Error toggling favorite CV: $e');
      return false;
    }
  }

  // التحقق من أن السيرة الذاتية في المفضلة
  static Future<bool> isCVFavorite(String employeeUsername, String companyUsername) async {
    try {
      final company = await getUserByUsername(companyUsername);
      if (company == null) return false;
      return company.favoriteCVs.contains(employeeUsername);
    } catch (e) {
      debugPrint('Error checking if CV is favorite: $e');
      return false;
    }
  }

  // التحقق من أن السيرة الذاتية تمت معاينتها
  static Future<bool> isCVViewed(String employeeUsername, String companyUsername) async {
    try {
      final employee = await getUserByUsername(employeeUsername);
      if (employee == null) return false;
      return employee.viewedBy.contains(companyUsername);
    } catch (e) {
      debugPrint('Error checking if CV is viewed: $e');
      return false;
    }
  }
}
