import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/user_service.dart';
import '../services/settings_service.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';

class PaymentScreen extends StatefulWidget {
  final UserModel company;

  const PaymentScreen({super.key, required this.company});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cardNumberController = TextEditingController();
  final _expiryDateController = TextEditingController();
  final _cvvController = TextEditingController();
  final _cardHolderController = TextEditingController();
  bool _isProcessing = false;
  String _language = 'ar';
  static const int _priceIls = 30;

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
  void dispose() {
    _cardNumberController.dispose();
    _expiryDateController.dispose();
    _cvvController.dispose();
    _cardHolderController.dispose();
    super.dispose();
  }

  Future<void> _processPayment() async {
    if (!_formKey.currentState!.validate()) return;

    if (mounted) {
      setState(() => _isProcessing = true);
    }

    // محاكاة عملية الدفع
    await Future.delayed(const Duration(seconds: 2));

    // تحديث حالة الدفع
    final updatedCompany = widget.company.copyWith(hasPaid: true);
    await UserService.updateUser(updatedCompany);

    if (mounted) {
      setState(() => _isProcessing = false);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.translate('payment_success', _language)),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, true);
    }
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
          title: Text(AppLocalizations.translate('payment_page', _language)),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              120 + MediaQuery.of(context).viewPadding.bottom,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Price (top)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color:
                                AppTheme.primaryPurple.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.price_check,
                            color: AppTheme.primaryPurple,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _language == 'ar'
                                ? 'قيمة الاشتراك'
                                : 'Subscription price',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const Text(
                          '$_priceIls ₪',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.primaryPurple,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // معلومات الدفع
              Container(
                decoration: AppTheme.cardDecoration,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: AppTheme.primaryGradient,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color:
                                  AppTheme.primaryColor.withValues(alpha: 0.25),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.payment,
                          size: 44,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        AppLocalizations.translate('after_payment', _language),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF0F172A),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildFeature(AppLocalizations.translate(
                          'view_phone_numbers', _language)),
                      _buildFeature(AppLocalizations.translate(
                          'use_smart_bot', _language)),
                      _buildFeature(AppLocalizations.translate(
                          'direct_contact', _language)),
                      _buildFeature(AppLocalizations.translate(
                          'full_contact_access', _language)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 30),

              // معلومات البطاقة
              Text(
                AppLocalizations.translate('card_info', _language),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),

              // رقم البطاقة
              TextFormField(
                controller: _cardNumberController,
                decoration: AppTheme.inputDecorationWith(
                  labelText: AppLocalizations.translate('card_number', _language),
                  hintText: '1234 1234 1234 1234',
                  fillColor: Colors.white.withValues(alpha: 0.92),
                  suffixIcon: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/images/visa.png',
                          width: 40,
                          height: 40,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox(),
                        ),
                        const SizedBox(width: 8),
                        Image.asset(
                          'assets/images/mastercard.png',
                          width: 40,
                          height: 40,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox(),
                        ),
                      ],
                    ),
                  ),
                ),
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 16, color: Color(0xFF111827)),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return _language == 'ar'
                        ? 'الرجاء إدخال رقم البطاقة'
                        : 'Please enter card number';
                  }
                  if (value.replaceAll(' ', '').length < 16) {
                    return _language == 'ar'
                        ? 'رقم البطاقة غير صحيح'
                        : 'Invalid card number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // تاريخ الانتهاء و CVV جنب بعض
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _expiryDateController,
                      decoration: AppTheme.inputDecorationWith(
                        labelText:
                            AppLocalizations.translate('expiry_date', _language),
                        hintText: 'MM / YY',
                        fillColor: Colors.white.withValues(alpha: 0.92),
                        prefixIcon: Icons.calendar_today,
                      ),
                      keyboardType: TextInputType.text,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 16, color: Color(0xFF111827)),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return _language == 'ar'
                              ? 'الرجاء إدخال تاريخ الانتهاء'
                              : 'Please enter expiry date';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _cvvController,
                      decoration: AppTheme.inputDecorationWith(
                        labelText: _language == 'ar' ? 'الرقم السري' : 'CVC',
                        hintText: _language == 'ar' ? 'الرقم السري' : 'CVC',
                        fillColor: Colors.white.withValues(alpha: 0.92),
                        prefixIcon: Icons.lock,
                      ),
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      obscureText: true,
                      style: const TextStyle(fontSize: 16, color: Color(0xFF111827)),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return _language == 'ar'
                              ? 'الرجاء إدخال رمز الأمان'
                              : 'Please enter security code';
                        }
                        if (value.length < 3) {
                          return _language == 'ar'
                              ? 'رمز الأمان غير صحيح'
                              : 'Invalid security code';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // اسم حامل البطاقة
              TextFormField(
                controller: _cardHolderController,
                decoration: AppTheme.inputDecorationWith(
                  labelText: AppLocalizations.translate('card_holder', _language),
                  hintText: _language == 'ar'
                      ? 'اسم حامل البطاقة'
                      : 'Card holder name',
                  fillColor: Colors.white.withValues(alpha: 0.92),
                  prefixIcon: Icons.person,
                ),
                textDirection:
                    _language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                textAlign: _language == 'ar' ? TextAlign.right : TextAlign.left,
                style: const TextStyle(fontSize: 16, color: Color(0xFF111827)),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return _language == 'ar'
                        ? 'الرجاء إدخال اسم حامل البطاقة'
                        : 'Please enter card holder name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 30),

              // زر الدفع
              SizedBox(
                width: double.infinity,
                height: 50,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: AppTheme.primaryGradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryColor.withValues(alpha: 0.28),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: _isProcessing ? null : _processPayment,
                    style: AppTheme.primaryButtonStyle,
                    child: _isProcessing
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Text(
                            _language == 'ar' ? 'ادفع الان' : 'Pay now',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // ملاحظة
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppTheme.warning.withValues(alpha: 0.5),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppTheme.warning.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.info_outline,
                        color: AppTheme.warning,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        AppLocalizations.translate('payment_note', _language),
                        style: const TextStyle(
                          color: Color(0xFF1F2937),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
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
      ),
    );
  }

  Widget _buildFeature(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppTheme.success.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check,
              color: AppTheme.success,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

