import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/forum.dart';
import '../../models/json_helpers.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/forum_widgets.dart';

/// Moderation of the health forum: posts waiting for approval and reports.
class AdminForumPage extends StatefulWidget {
  const AdminForumPage({super.key});

  @override
  State<AdminForumPage> createState() => _AdminForumPageState();
}

class _AdminForumPageState extends State<AdminForumPage> {
  int _version = 0;

  void _reload() => setState(() => _version++);

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      if (!mounted) return;
      showMessage(context, done);
      _reload();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _reject(ForumPost post) async {
    final rejected = await showFormDialog(
      context,
      title: context.tr('رفض المنشور', 'Reject the post'),
      submitLabel: context.tr('رفض', 'Reject'),
      fields: [
        FieldSpec(
          'note',
          context.tr('سبب الرفض (يراه صاحب المنشور)', 'Reason (the author sees it)'),
          lines: 3,
          maxLength: 255,
        ),
      ],
      onSubmit: (values) => ForumApi.reject(post.id, values['note']!),
    );
    if (rejected && mounted) _reload();
  }

  Future<void> _removeReported(ForumReport report) async {
    final sure = await confirmAction(
      context,
      title: report.isComment
          ? context.tr('حذف التعليق', 'Delete the comment')
          : context.tr('حذف المنشور', 'Delete the post'),
      message: context.tr(
        'سيُحذف المحتوى المُبلَّغ عنه ويُغلق البلاغ.',
        'The reported content is deleted and the report is closed.',
      ),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!sure || !mounted) return;
    await _run(() async {
      if (report.isComment) {
        await ForumApi.deleteComment(report.targetId);
      } else {
        await ForumApi.delete(report.targetId);
      }
      await ForumApi.resolveReport(report.id);
    }, context.tr('تم الحذف.', 'Deleted.'));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: context.tr('منتدى الصحة', 'Health forum'),
        subtitle: context.tr(
          'راجع المنشورات الجديدة قبل ظهورها للجميع، وتابع البلاغات.',
          'Review new posts before everyone sees them, and handle reports.',
        ),
      ),
      AdminPanel(
        title: context.tr('بانتظار الموافقة', 'Awaiting approval'),
        child: AsyncSection<List<ForumPost>>(
          key: ValueKey('pending$_version'),
          load: ForumApi.pending,
          builder: (context, posts, _) => posts.isEmpty
              ? _Empty(
                  icon: Icons.task_alt_rounded,
                  text: context.tr('لا توجد منشورات بانتظار الموافقة.', 'No posts are waiting.'),
                )
              : Column(
                  children: [
                    for (final post in posts)
                      _PendingTile(
                        post: post,
                        onApprove: () => _run(
                          () => ForumApi.approve(post.id),
                          context.tr('تم نشر المنشور.', 'The post is published.'),
                        ),
                        onReject: () => _reject(post),
                      ),
                  ],
                ),
        ),
      ),
      AdminPanel(
        title: context.tr('البلاغات', 'Reports'),
        child: AsyncSection<List<ForumReport>>(
          key: ValueKey('reports$_version'),
          load: ForumApi.reports,
          builder: (context, reports, _) => reports.isEmpty
              ? _Empty(
                  icon: Icons.flag_outlined,
                  text: context.tr('لا توجد بلاغات مفتوحة.', 'No open reports.'),
                )
              : Column(
                  children: [
                    for (final report in reports)
                      _ReportTile(
                        report: report,
                        onOpen: () => Navigator.of(context).pushNamed(
                          AppRoutes.patientForumPost,
                          arguments: report.postId,
                        ),
                        onDismiss: () => _run(
                          () => ForumApi.resolveReport(report.id),
                          context.tr('أُغلق البلاغ.', 'The report is closed.'),
                        ),
                        onRemove: () => _removeReported(report),
                      ),
                  ],
                ),
        ),
      ),
    ],
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Center(
      child: Column(
        children: [
          Icon(icon, size: 36, color: ShifaColors.textSecondary),
          const SizedBox(height: ShifaSpacing.xs),
          Text(text, style: TextStyle(color: ShifaColors.textSecondary)),
        ],
      ),
    ),
  );
}

class _PendingTile extends StatefulWidget {
  const _PendingTile({required this.post, required this.onApprove, required this.onReject});

  final ForumPost post;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  State<_PendingTile> createState() => _PendingTileState();
}

class _PendingTileState extends State<_PendingTile> {
  ModerationSuggestion? _suggestion;
  bool _asking = false;

  Future<void> _suggest() async {
    setState(() => _asking = true);
    try {
      final suggestion = await ForumApi.suggest(
        widget.post.id,
        context.isArabic ? 'ar' : 'en',
      );
      if (mounted) setState(() => _suggestion = suggestion);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    return Padding(
      padding: const EdgeInsets.only(bottom: ShifaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: ShifaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Pill(label: forumCategoryLabel(context, post.category), color: ShifaColors.primary),
              ForumAuthorLine(author: post.author, date: post.createdAt),
            ],
          ),
          const SizedBox(height: ShifaSpacing.xs),
          Text(
            post.title,
            style: TextStyle(color: ShifaColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: ShifaSpacing.xxs),
          Text(post.body, style: TextStyle(color: ShifaColors.textSecondary, height: 1.5)),
          if (post.videoUrl != null) ForumVideoCard(url: post.videoUrl!),
          if (_suggestion case final suggestion?) ...[
            const SizedBox(height: ShifaSpacing.sm),
            SuggestionCard(suggestion: suggestion),
          ],
          const SizedBox(height: ShifaSpacing.xs),
          Wrap(
            spacing: ShifaSpacing.xs,
            runSpacing: ShifaSpacing.xs,
            children: [
              FilledButton.icon(
                onPressed: widget.onApprove,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text(context.tr('موافقة ونشر', 'Approve and publish')),
              ),
              OutlinedButton.icon(
                onPressed: widget.onReject,
                icon: const Icon(Icons.close_rounded, size: 18),
                label: Text(context.tr('رفض', 'Reject')),
              ),
              if (_suggestion == null)
                TextButton.icon(
                  onPressed: _asking ? null : _suggest,
                  icon: _asking
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(context.tr('اقتراح ذكي', 'Smart suggestion')),
                ),
            ],
          ),
          const Divider(height: ShifaSpacing.lg),
        ],
      ),
    );
  }
}

String _flagLabel(BuildContext context, String code) => switch (code) {
  'contact_or_link' => context.tr('رقم هاتف أو رابط للتواصل', 'A phone number or contact link'),
  'selling' => context.tr('بيع أو إعلان', 'Selling or advertising'),
  'stop_medicine' => context.tr('يدعو لإيقاف دواء', 'Tells people to stop a medicine'),
  'cure_claim' => context.tr('ادعاء علاج أو شفاء', 'Claims a cure or a replacement for treatment'),
  'dose_numbers' => context.tr('جرعات أو كميات أدوية', 'Medicine doses or amounts'),
  _ => code,
};

/// What the rules and the AI suggest for a pending post.
class SuggestionCard extends StatelessWidget {
  const SuggestionCard({super.key, required this.suggestion});

  final ModerationSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final s = suggestion;
    final (label, color, icon) = switch (s.decision) {
      'approve' => (context.tr('الاقتراح: موافقة', 'Suggested: approve'), ShifaColors.success, Icons.check_circle_outline_rounded),
      'reject' => (context.tr('الاقتراح: رفض', 'Suggested: reject'), ShifaColors.error, Icons.block_rounded),
      _ => (context.tr('الاقتراح: اقرأه بعناية', 'Suggested: read it carefully'), ShifaColors.warning, Icons.visibility_outlined),
    };
    final note = switch (s.note) {
      'not_set_up' => context.tr('المساعد الذكي غير مفعّل، فهذا اقتراح من القواعد فقط.', 'The AI assistant is not set up, so this comes from the rule checks only.'),
      'model_failed' => context.tr('لم يرد المساعد الذكي الآن، فهذا اقتراح من القواعد فقط.', 'The AI assistant did not answer, so this comes from the rule checks only.'),
      'model_refused' => context.tr('رفض المساعد الذكي قراءة المنشور، فاقرأه بنفسك بعناية.', 'The AI assistant refused to read the post, so read it carefully yourself.'),
      'daily_limit' => context.tr('انتهت أسئلة المساعد اليوم، فهذا اقتراح من القواعد فقط.', "Today's AI questions are used up, so this comes from the rule checks only."),
      _ => null,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(ShifaSpacing.sm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(ShifaRadii.control),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
              ),
              Pill(
                label: s.ai ? context.tr('بالذكاء الاصطناعي', 'By AI') : context.tr('من القواعد', 'From rules'),
                color: s.ai ? ShifaColors.primary : ShifaColors.textSecondary,
              ),
            ],
          ),
          if (s.reason case final reason?) ...[
            const SizedBox(height: 6),
            Text(reason, style: const TextStyle(height: 1.5)),
          ],
          for (final c in s.concerns)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('• $c', style: TextStyle(color: ShifaColors.textSecondary)),
            ),
          if (s.flags.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in s.flags) StatusChip(label: _flagLabel(context, f), color: ShifaColors.warning),
              ],
            ),
          ],
          if (note != null) ...[
            const SizedBox(height: 6),
            Text(note, style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12)),
          ],
          const SizedBox(height: 6),
          Text(
            context.tr('القرار لك: هذا اقتراح فقط ولا يغيّر شيئًا.', 'The decision is yours: this is only a suggestion and changes nothing.'),
            style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({
    required this.report,
    required this.onOpen,
    required this.onDismiss,
    required this.onRemove,
  });

  final ForumReport report;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ShifaSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: ShifaSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Pill(
              label: report.isComment ? context.tr('تعليق', 'Comment') : context.tr('منشور', 'Post'),
              color: report.isComment ? ShifaColors.info : ShifaColors.primary,
            ),
            Text(
              '${context.tr('بلّغ', 'Reported by')} ${report.reporterName} · ${ltr(formatDate(report.createdAt))}',
              style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5),
            ),
          ],
        ),
        const SizedBox(height: ShifaSpacing.xs),
        Text(
          report.excerpt,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: ShifaColors.textPrimary, fontWeight: FontWeight.w700),
        ),
        Text(
          '${context.tr('السبب', 'Reason')}: ${report.reason}',
          style: TextStyle(color: ShifaColors.error, fontSize: 13),
        ),
        const SizedBox(height: ShifaSpacing.xs),
        Wrap(
          spacing: ShifaSpacing.xs,
          children: [
            OutlinedButton(onPressed: onOpen, child: Text(context.tr('فتح المنشور', 'Open the post'))),
            OutlinedButton(onPressed: onDismiss, child: Text(context.tr('تجاهل البلاغ', 'Dismiss'))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: ShifaColors.error),
              onPressed: onRemove,
              child: Text(context.tr('حذف المحتوى', 'Delete the content')),
            ),
          ],
        ),
        const Divider(height: ShifaSpacing.lg),
      ],
    ),
  );
}
