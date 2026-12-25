import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/forum.dart';
import '../../services/auth_session.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/forum_widgets.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Asks for a reason and reports a post or a comment. Needs a signed-in user.
Future<void> reportForumItem(
  BuildContext context, {
  required bool comment,
  required int id,
}) async {
  if (AuthSession.instance.user == null) {
    await Navigator.of(context).pushNamed(AppRoutes.login);
    return;
  }
  final sent = await showFormDialog(
    context,
    title: comment
        ? context.tr('الإبلاغ عن تعليق', 'Report a comment')
        : context.tr('الإبلاغ عن منشور', 'Report a post'),
    submitLabel: context.tr('إرسال البلاغ', 'Send report'),
    fields: [
      FieldSpec(
        'reason',
        context.tr('ما المشكلة؟', "What's wrong?"),
        lines: 3,
        maxLength: 255,
        validator: (value) => value.length < 3
            ? context.tr('اكتب السبب بكلمات قليلة.', 'Write the reason in a few words.')
            : null,
      ),
    ],
    onSubmit: (values) => ForumApi.report(comment: comment, id: id, reason: values['reason']!),
  );
  if (sent && context.mounted) {
    showMessage(context, context.tr('وصلنا بلاغك، شكرًا لك.', 'We received your report. Thank you.'));
  }
}

/// One post with its video, likes and comments.
class ForumPostScreen extends StatefulWidget {
  const ForumPostScreen({super.key, required this.postId, this.initial});

  final int postId;

  /// The post as the list showed it, displayed while the full one loads.
  final ForumPost? initial;

  @override
  State<ForumPostScreen> createState() => _ForumPostScreenState();
}

class _ForumPostScreenState extends State<ForumPostScreen> {
  int _version = 0;
  int _commentsVersion = 0;
  final _comment = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  bool get _isAdmin => AuthSession.instance.user?.role == 'platform_admin';

  bool _needsSignIn() {
    if (AuthSession.instance.user != null) return false;
    Navigator.of(context).pushNamed(AppRoutes.login);
    return true;
  }

  Future<void> _like(ForumPost post) async {
    if (_needsSignIn()) return;
    try {
      await ForumApi.toggleLike(post.id);
      if (mounted) setState(() => _version++);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _delete(ForumPost post) async {
    final sure = await confirmAction(
      context,
      title: context.tr('حذف المنشور', 'Delete post'),
      message: context.tr('هل تريد حذف هذا المنشور؟', 'Delete this post?'),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!sure || !mounted) return;
    try {
      await ForumApi.delete(post.id);
      if (!mounted) return;
      showMessage(context, context.tr('تم حذف المنشور.', 'The post was deleted.'));
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _send() async {
    if (_needsSignIn()) return;
    final text = _comment.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ForumApi.addComment(widget.postId, text);
      if (!mounted) return;
      _comment.clear();
      setState(() {
        _sending = false;
        _commentsVersion++;
        _version++;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      showError(context, error);
    }
  }

  Future<void> _deleteComment(ForumComment comment) async {
    final sure = await confirmAction(
      context,
      title: context.tr('حذف التعليق', 'Delete comment'),
      message: context.tr('هل تريد حذف هذا التعليق؟', 'Delete this comment?'),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!sure || !mounted) return;
    try {
      await ForumApi.deleteComment(comment.id);
      if (mounted) {
        setState(() {
          _commentsVersion++;
          _version++;
        });
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('منتدى الصحة', 'Health forum'),
    selectedIndex: 15,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
            label: Text(context.tr('رجوع إلى المنتدى', 'Back to the forum')),
          ),
        ),
        AsyncSection<ForumPost>(
          key: ValueKey('post$_version'),
          load: () => ForumApi.post(widget.postId),
          builder: (context, post, _) => _PostBody(
            post: post,
            canDelete: post.mine || _isAdmin,
            onLike: () => _like(post),
            onReport: () => reportForumItem(context, comment: false, id: post.id),
            onDelete: () => _delete(post),
          ),
        ),
        Text(
          context.tr('التعليقات', 'Comments'),
          style: TextStyle(color: ShifaColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        AsyncSection<List<ForumComment>>(
          key: ValueKey('comments$_commentsVersion'),
          load: () => ForumApi.comments(widget.postId),
          builder: (context, comments, _) {
            if (comments.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
                child: Text(
                  context.tr('لا توجد تعليقات بعد. كن أول من يعلّق.', 'No comments yet. Be the first.'),
                  style: TextStyle(color: ShifaColors.textSecondary),
                ),
              );
            }
            final me = AuthSession.instance.user?.id;
            return Column(
              children: [
                for (final comment in comments)
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: ForumAuthorLine(author: comment.author, date: comment.createdAt)),
                            if (me == comment.userId.toString() || _isAdmin)
                              IconButton(
                                tooltip: context.tr('حذف التعليق', 'Delete comment'),
                                onPressed: () => _deleteComment(comment),
                                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                              ),
                            IconButton(
                              tooltip: context.tr('الإبلاغ عن التعليق', 'Report comment'),
                              onPressed: () => reportForumItem(context, comment: true, id: comment.id),
                              icon: const Icon(Icons.flag_outlined, size: 20),
                            ),
                          ],
                        ),
                        const SizedBox(height: ShifaSpacing.xxs),
                        Text(comment.body, style: TextStyle(color: ShifaColors.textPrimary, height: 1.5)),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        SectionCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _comment,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  decoration: InputDecoration(
                    hintText: context.tr('اكتب تعليقًا...', 'Write a comment...'),
                    counterText: '',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: ShifaSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: IconButton.filled(
                  tooltip: context.tr('إرسال', 'Send'),
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send_rounded),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PostBody extends StatelessWidget {
  const _PostBody({
    required this.post,
    required this.canDelete,
    required this.onLike,
    required this.onReport,
    required this.onDelete,
  });

  final ForumPost post;
  final bool canDelete;
  final VoidCallback onLike;
  final VoidCallback onReport;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final (statusText, statusColor) = forumStatusLabel(context, post.status);
    return SectionCard(
      margin: const EdgeInsets.only(bottom: ShifaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(forumCategoryIcon(post.category), size: 18, color: ShifaColors.primary),
              const SizedBox(width: ShifaSpacing.xs),
              Text(
                forumCategoryLabel(context, post.category),
                style: TextStyle(color: ShifaColors.primary, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              if (!post.isPublished) StatusChip(label: statusText, color: statusColor),
            ],
          ),
          const SizedBox(height: ShifaSpacing.sm),
          Text(
            post.title,
            style: TextStyle(color: ShifaColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w800, height: 1.3),
          ),
          const SizedBox(height: ShifaSpacing.xs),
          ForumAuthorLine(author: post.author, date: post.createdAt),
          const SizedBox(height: ShifaSpacing.md),
          SelectableText(post.body, style: TextStyle(color: ShifaColors.textPrimary, fontSize: 15, height: 1.7)),
          if (post.videoUrl != null) ForumVideoCard(url: post.videoUrl!),
          if (post.status == 'rejected' && (post.reviewNote ?? '').isNotEmpty) ...[
            const SizedBox(height: ShifaSpacing.sm),
            Text(
              '${context.tr('سبب الرفض', 'Reason')}: ${post.reviewNote}',
              style: TextStyle(color: ShifaColors.error),
            ),
          ],
          const Divider(height: ShifaSpacing.lg),
          Wrap(
            spacing: ShifaSpacing.xs,
            runSpacing: ShifaSpacing.xs,
            children: [
              if (post.isPublished)
                OutlinedButton.icon(
                  onPressed: onLike,
                  icon: Icon(
                    post.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: post.likedByMe ? ShifaColors.error : null,
                  ),
                  label: Text('${post.likeCount}'),
                ),
              if (post.isPublished)
                TextButton.icon(
                  onPressed: onReport,
                  icon: const Icon(Icons.flag_outlined),
                  label: Text(context.tr('إبلاغ', 'Report')),
                ),
              if (canDelete)
                TextButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(context.tr('حذف', 'Delete')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
