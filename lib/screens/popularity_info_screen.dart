import 'package:flutter/material.dart';
import '../utils/app_localizations.dart';
import '../utils/app_theme.dart';

class PopularityInfoScreen extends StatelessWidget {
  final String language;
  const PopularityInfoScreen({super.key, required this.language});

  Widget _ruleTile({
    required BuildContext context,
    required String text,
    required _RuleKind kind,
  }) {
    final iconData = switch (kind) {
      _RuleKind.positive => Icons.check_circle,
      _RuleKind.negative => Icons.priority_high_rounded,
      _RuleKind.info => Icons.info_rounded,
    };
    final iconColor = switch (kind) {
      _RuleKind.positive => const Color(0xFF16A34A),
      _RuleKind.negative => const Color(0xFFEF4444),
      _RuleKind.info => const Color(0xFF2563EB),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(iconData, color: iconColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w800,
                fontSize: 14,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = AppLocalizations.translate('popularity_guide_title', language);
    final subtitle =
        AppLocalizations.translate('popularity_guide_subtitle', language);

    final isAr = language.trim().startsWith('ar');
    final rules = <_Rule>[
      _Rule(
        kind: _RuleKind.positive,
        text: isAr
            ? '+10 عندما يشاهد شخص بروفايلك (تُحسب مرة واحدة لكل حساب يشاهدك).'
            : '+10 when someone views your profile (counted once per viewer).',
      ),
      _Rule(
        kind: _RuleKind.positive,
        text: isAr
            ? '+5 عندما يكتب شخص تعليقًا على منشورك (تُحسب مرة واحدة فقط لكل حساب لكل منشور).'
            : '+5 when someone comments on your post (counted once per user per post).',
      ),
      _Rule(
        kind: _RuleKind.positive,
        text: isAr ? '+3 لايك على منشورك.' : '+3 when someone likes your post.',
      ),
      _Rule(
        kind: _RuleKind.negative,
        text: isAr
            ? '-3 دسلايك على منشورك.'
            : '-3 when someone dislikes your post.',
      ),
      _Rule(
        kind: _RuleKind.positive,
        text:
            isAr ? '+1 لايك على تعليقك.' : '+1 when someone likes your comment.',
      ),
      _Rule(
        kind: _RuleKind.negative,
        text: isAr
            ? '-1 دسلايك على تعليقك.'
            : '-1 when someone dislikes your comment.',
      ),
      _Rule(
        kind: _RuleKind.info,
        text: isAr
            ? 'حذف اللايك/الدسلايك/التعليق يعكس التأثير مباشرة.'
            : 'Removing a like/dislike/comment reverses the effect.',
      ),
      _Rule(
        kind: _RuleKind.info,
        text: isAr ? 'لا يمكن أن تصبح الشعبية أقل من 0.' : 'Popularity can’t go below 0.',
      ),
      _Rule(
        kind: _RuleKind.info,
        text: isAr
            ? 'يتم ترتيب السير الذاتية/الشركات حسب أعلى شعبية.'
            : 'Profiles are ranked by highest popularity.',
      ),
    ];

    return Container(
      decoration: const BoxDecoration(gradient: AppTheme.primaryGradient),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          title: Text(
            title,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontWeight: FontWeight.w900,
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.95),
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ...rules.map((r) => _ruleTile(context: context, text: r.text, kind: r.kind)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _RuleKind { positive, negative, info }

class _Rule {
  final String text;
  final _RuleKind kind;
  const _Rule({required this.text, required this.kind});
}

