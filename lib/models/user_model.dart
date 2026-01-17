import 'dart:convert';
import 'package:flutter/foundation.dart';

class UserModel {
  final String? email;
  final String? username;
  final String password;
  final String userType;
  final Map<String, dynamic>? cvData;
  final int viewsCount;
  final List<String> viewedBy;
  final List<String> favoritedBy;
  final List<String> favoriteCVs;
  final bool hasPaid;
  final String? profileImageUrl;
  final String? companyImageUrl;
  final String? companyDescription;
  final bool
      isAdminCreated; // ملف أنشأته الإدارة (معلومات حقيقية لكن ليس حساب حقيقي)

  UserModel({
    this.email,
    this.username,
    required this.password,
    required this.userType,
    this.cvData,
    this.viewsCount = 0,
    List<String>? viewedBy,
    List<String>? favoritedBy,
    List<String>? favoriteCVs,
    this.hasPaid = false,
    this.profileImageUrl,
    this.companyImageUrl,
    this.companyDescription,
    this.isAdminCreated = false,
  })  : viewedBy = viewedBy ?? [],
        favoritedBy = favoritedBy ?? [],
        favoriteCVs = favoriteCVs ?? [];

  Map<String, dynamic> toJson() {
    return {
      'email': email,
      'username': username,
      'password': password,
      'userType': userType,
      'cvData': cvData,
      'viewsCount': viewsCount,
      'viewedBy': viewedBy,
      'favoritedBy': favoritedBy,
      'favoriteCVs': favoriteCVs,
      'hasPaid': hasPaid,
      'profileImageUrl': profileImageUrl,
      'companyImageUrl': companyImageUrl,
      'companyDescription': companyDescription,
      'isAdminCreated': isAdminCreated,
    };
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    // دعم كل من camelCase و snake_case (للتوافق مع Supabase)
    final emailValue = json['email'];
    final usernameValue = json['username'];

    // معالجة cv_data - قد يكون String (JSON) أو Map
    dynamic cvDataValue = json['cvData'] ?? json['cv_data'];
    Map<String, dynamic>? cvData;

    if (cvDataValue == null) {
      cvData = null;
    } else if (cvDataValue is Map) {
      // إذا كان Map مباشرة، استخدمه كما هو
      cvData = Map<String, dynamic>.from(cvDataValue);
    } else if (cvDataValue is String) {
      try {
        // إذا كان String، قم بتحويله من JSON
        cvData = jsonDecode(cvDataValue) as Map<String, dynamic>?;
      } catch (e) {
        debugPrint('⚠️ خطأ في تحويل cv_data من String: $e');
        debugPrint('   القيمة: $cvDataValue');
        cvData = null;
      }
    } else {
      debugPrint('⚠️ نوع غير متوقع لـ cv_data: ${cvDataValue.runtimeType}');
      cvData = null;
    }

    return UserModel(
      email:
          emailValue == null || emailValue == '' ? null : emailValue.toString(),
      username: usernameValue == null || usernameValue == ''
          ? null
          : usernameValue.toString(),
      password: json['password'] ?? '',
      userType: json['userType'] ?? json['user_type'] ?? '',
      cvData: cvData,
      viewsCount: json['viewsCount'] ?? json['views_count'] ?? 0,
      viewedBy: json['viewedBy'] != null
          ? List<String>.from(json['viewedBy'])
          : (json['viewed_by'] != null
              ? List<String>.from(json['viewed_by'])
              : []),
      favoritedBy: json['favoritedBy'] != null
          ? List<String>.from(json['favoritedBy'])
          : (json['favorited_by'] != null
              ? List<String>.from(json['favorited_by'])
              : []),
      favoriteCVs: json['favoriteCVs'] != null
          ? List<String>.from(json['favoriteCVs'])
          : (json['favorite_cvs'] != null
              ? List<String>.from(json['favorite_cvs'])
              : []),
      hasPaid: json['hasPaid'] ?? json['has_paid'] ?? false,
      profileImageUrl: json['profileImageUrl'] ?? json['profile_image_url'],
      companyImageUrl: json['companyImageUrl'] ?? json['company_image_url'],
      companyDescription:
          json['companyDescription'] ?? json['company_description'],
      isAdminCreated:
          json['isAdminCreated'] ?? json['is_admin_created'] ?? false,
    );
  }

  UserModel copyWith({
    String? email,
    String? username,
    String? password,
    String? userType,
    Map<String, dynamic>? cvData,
    int? viewsCount,
    List<String>? viewedBy,
    List<String>? favoritedBy,
    List<String>? favoriteCVs,
    bool? hasPaid,
    String? profileImageUrl,
    String? companyImageUrl,
    String? companyDescription,
    bool? isAdminCreated,
  }) {
    return UserModel(
      email: email ?? this.email,
      username: username ?? this.username,
      password: password ?? this.password,
      userType: userType ?? this.userType,
      cvData: cvData ?? this.cvData,
      viewsCount: viewsCount ?? this.viewsCount,
      viewedBy: viewedBy ?? this.viewedBy,
      favoritedBy: favoritedBy ?? this.favoritedBy,
      favoriteCVs: favoriteCVs ?? this.favoriteCVs,
      hasPaid: hasPaid ?? this.hasPaid,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      companyImageUrl: companyImageUrl ?? this.companyImageUrl,
      companyDescription: companyDescription ?? this.companyDescription,
      isAdminCreated: isAdminCreated ?? this.isAdminCreated,
    );
  }
}
