import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_locale.dart';
import '../models/forum.dart';
import '../models/json_helpers.dart';
import '../theme_tokens.dart';
import 'admin/admin_ui.dart' show Pill;
import 'common_widgets.dart';

/// The name of a forum topic.
String forumCategoryLabel(BuildContext context, String category) =>
    switch (category) {
      'tips' => context.tr('نصائح صحية', 'Health tips'),
      'medicines' => context.tr('الأدوية', 'Medicines'),
      'nutrition' => context.tr('التغذية', 'Nutrition'),
      'children' => context.tr('صحة الطفل', 'Child health'),
      'chronic' => context.tr('الأمراض المزمنة', 'Chronic conditions'),
      _ => context.tr('عام', 'General'),
    };

IconData forumCategoryIcon(String category) => switch (category) {
  'tips' => Icons.lightbulb_outline_rounded,
  'medicines' => Icons.medication_outlined,
  'nutrition' => Icons.restaurant_outlined,
  'children' => Icons.child_care_rounded,
  'chronic' => Icons.monitor_heart_outlined,
  _ => Icons.forum_outlined,
};

/// What a post's state means to its author.
(String, Color) forumStatusLabel(BuildContext context, String status) =>
    switch (status) {
      'pending' => (context.tr('بانتظار المراجعة', 'Awaiting review'), ShifaColors.warning),
      'rejected' => (context.tr('مرفوض', 'Rejected'), ShifaColors.error),
      'removed' => (context.tr('محذوف', 'Removed'), ShifaColors.textSecondary),
      _ => (context.tr('منشور', 'Published'), ShifaColors.success),
    };

/// The reminder shown above the forum: it is a community space, not medical advice.
class ForumNotice extends StatelessWidget {
  const ForumNotice({super.key});

  @override
  Widget build(BuildContext context) => SectionCard(
    color: ShifaColors.warningContainer,
    borderColor: ShifaColors.warning.withValues(alpha: 0.3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: ShifaColors.warning, size: 20),
        const SizedBox(width: ShifaSpacing.sm),
        Expanded(
          child: Text(
            context.tr(
              'المنشورات من أفراد المجتمع وتُراجَع قبل نشرها، وهي للتوعية وليست بديلًا عن استشارة الطبيب أو الصيدلي. لا تغيّر دواءك أو جرعتك بناءً على منشور.',
              'Posts come from community members and are reviewed before they appear. They are for awareness, not a replacement for a doctor or pharmacist. Do not change your medicine or dose because of a post.',
            ),
            style: TextStyle(color: ShifaColors.warning, fontSize: 12.5, height: 1.5),
          ),
        ),
      ],
    ),
  );
}

/// The author's name, with a badge for pharmacy staff.
class ForumAuthorLine extends StatelessWidget {
  const ForumAuthorLine({super.key, required this.author, this.date});

  final ForumAuthor author;
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final name = author.name ?? context.tr('حساب محذوف', 'Deleted account');
    return Wrap(
      spacing: ShifaSpacing.xs,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          name,
          style: TextStyle(color: ShifaColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w700),
        ),
        if (author.verified)
          Pill(
            label: context.tr('صيدلية / إدارة', 'Pharmacy / admin'),
            color: ShifaColors.primary,
            icon: Icons.verified_rounded,
          ),
        if (date != null)
          Text(formatDate(date), style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12)),
      ],
    );
  }
}

/// A post's video as a card that opens the link.
class ForumVideoCard extends StatelessWidget {
  const ForumVideoCard({super.key, required this.url});

  final String url;

  Future<void> _open(BuildContext context) async {
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(url));
    } catch (_) {}
    if (!opened && context.mounted) {
      showMessage(context, context.tr('تعذّر فتح الرابط.', 'Could not open the link.'));
    }
  }

  @override
  Widget build(BuildContext context) => SectionCard(
    onTap: () => _open(context),
    color: ShifaColors.primaryContainer,
    margin: const EdgeInsets.symmetric(vertical: ShifaSpacing.xs),
    child: Row(
      children: [
        Icon(Icons.play_circle_fill_rounded, color: ShifaColors.primary, size: 36),
        const SizedBox(width: ShifaSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('شاهد الفيديو على يوتيوب', 'Watch the video on YouTube'),
                style: TextStyle(color: ShifaColors.textPrimary, fontWeight: FontWeight.w800),
              ),
              Text(
                url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
        Icon(Icons.open_in_new_rounded, color: ShifaColors.primary, size: 18),
      ],
    ),
  );
}
