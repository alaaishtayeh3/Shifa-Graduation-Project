import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/forum.dart';
import '../../services/auth_session.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/async_states.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/forum_widgets.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Opens the "new post" form. Returns true if a post was sent.
Future<bool> showNewPostDialog(BuildContext context) async {
  String category = 'tips';
  String? status;
  final sent = await showFormDialog(
    context,
    title: context.tr('منشور جديد', 'New post'),
    submitLabel: context.tr('نشر', 'Post'),
    fields: [
      FieldSpec(
        'title',
        context.tr('العنوان', 'Title'),
        maxLength: 150,
        validator: (value) => value.length < 5
            ? context.tr(
                'العنوان قصير جدًا (5 أحرف على الأقل).',
                'The title is too short (at least 5 characters).',
              )
            : null,
      ),
      FieldSpec(
        'body',
        context.tr('النص', 'Text'),
        lines: 6,
        maxLength: 5000,
        validator: (value) => value.length < 20
            ? context.tr(
                'النص قصير جدًا (20 حرفًا على الأقل).',
                'The text is too short (at least 20 characters).',
              )
            : null,
      ),
      FieldSpec(
        'videoUrl',
        context.tr(
          'رابط فيديو يوتيوب (اختياري)',
          'YouTube video link (optional)',
        ),
        required: false,
        keyboard: TextInputType.url,
        leftToRight: true,
        validator: (value) {
          final uri = Uri.tryParse(value);
          final host = uri?.host.toLowerCase() ?? '';
          final ok =
              uri != null &&
              uri.scheme == 'https' &&
              (host == 'youtu.be' ||
                  host == 'youtube.com' ||
                  host.endsWith('.youtube.com'));
          return ok
              ? null
              : context.tr(
                  'أدخل رابط يوتيوب يبدأ بـ https://',
                  'Enter a YouTube link starting with https://',
                );
        },
      ),
    ],
    extra: (context, refresh) => [
      Text(
        context.tr('القسم', 'Topic'),
        style: TextStyle(color: ShifaColors.textSecondary, fontSize: 13),
      ),
      const SizedBox(height: ShifaSpacing.xs),
      Wrap(
        spacing: ShifaSpacing.xs,
        runSpacing: ShifaSpacing.xs,
        children: [
          for (final value in forumCategories)
            ChoiceChip(
              label: Text(forumCategoryLabel(context, value)),
              selected: category == value,
              onSelected: (_) {
                category = value;
                refresh();
              },
            ),
        ],
      ),
    ],
    onSubmit: (values) async {
      status = await ForumApi.create(
        title: values['title']!,
        body: values['body']!,
        category: category,
        videoUrl: values['videoUrl'],
      );
    },
  );
  if (sent && context.mounted) {
    showMessage(
      context,
      status == 'published'
          ? context.tr('تم نشر منشورك.', 'Your post is published.')
          : context.tr(
              'أُرسل منشورك للمراجعة وسيظهر بعد الموافقة عليه.',
              'Your post was sent for review and will appear once it is approved.',
            ),
    );
  }
  return sent;
}

/// The health forum: posts from the community, by topic, and the reader's own posts.
class ForumScreen extends StatefulWidget {
  const ForumScreen({super.key});

  @override
  State<ForumScreen> createState() => _ForumScreenState();
}

class _ForumScreenState extends State<ForumScreen> {
  String? _category;
  bool _mine = false;

  final _posts = <ForumPost>[];
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<ForumPost> posts;
      var more = false;
      if (_mine) {
        posts = await ForumApi.mine();
      } else {
        final page = await ForumApi.feed(category: _category);
        posts = page.posts;
        more = page.hasMore;
      }
      if (!mounted || request != _request) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(posts);
        _hasMore = more;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _posts.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ForumApi.feed(
        category: _category,
        before: _posts.last.id,
      );
      if (!mounted) return;
      setState(() {
        _posts.addAll(page.posts);
        _hasMore = page.hasMore;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      showError(context, error);
    }
  }

  Future<void> _newPost() async {
    if (AuthSession.instance.user == null) {
      await Navigator.of(context).pushNamed(AppRoutes.login);
      return;
    }
    final sent = await showNewPostDialog(context);
    if (sent && mounted) {
      // A patient's post waits for approval, so it shows under "my posts".
      setState(() => _mine = true);
      _load();
    }
  }

  Future<void> _open(ForumPost post) async {
    await Navigator.of(context)
        .pushNamed(AppRoutes.patientForumPost, arguments: post);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('منتدى الصحة', 'Health forum'),
    selectedIndex: 15,
    child: AnimatedBuilder(
      animation: AuthSession.instance,
      builder: (context, _) {
        final signedIn = AuthSession.instance.user != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeading(
              title: context.tr('منتدى الصحة', 'Health forum'),
              subtitle: context.tr(
                'شارك معلومة صحية مفيدة أو فيديو توعوي، واستفد من تجارب غيرك.',
                'Share useful health information or an awareness video, and learn from others.',
              ),
              trailing: FilledButton.icon(
                onPressed: _newPost,
                icon: const Icon(Icons.edit_outlined),
                label: Text(context.tr('منشور جديد', 'New post')),
              ),
            ),
            const ForumNotice(),
            // One scrolling row, so the eight categories never wrap into three lines.
            _ChipRow(
              children: [
                if (signedIn)
                  ChoiceChip(
                    avatar: const Icon(Icons.person_outline_rounded, size: 16),
                    label: Text(context.tr('منشوراتي', 'My posts')),
                    selected: _mine,
                    onSelected: (picked) {
                      setState(() => _mine = picked);
                      _load();
                    },
                  ),
                if (!_mine) ...[
                  ChoiceChip(
                    label: Text(context.tr('الكل', 'All')),
                    selected: _category == null,
                    onSelected: (_) {
                      setState(() => _category = null);
                      _load();
                    },
                  ),
                  for (final value in forumCategories)
                    ChoiceChip(
                      label: Text(forumCategoryLabel(context, value)),
                      selected: _category == value,
                      onSelected: (_) {
                        setState(() => _category = value);
                        _load();
                      },
                    ),
                ],
              ],
            ),
            const SizedBox(height: ShifaSpacing.sm),
            if (_loading)
              const LoadingBlock()
            else if (_error != null)
              ErrorBlock(message: errorText(context, _error!), onRetry: _load)
            else if (_posts.isEmpty)
              EmptyState(
                icon: _mine ? Icons.edit_note_rounded : Icons.forum_outlined,
                title: _mine
                    ? context.tr(
                        'لم تكتب أي منشور بعد',
                        'You have not written a post yet',
                      )
                    : context.tr('لا توجد منشورات بعد', 'No posts yet'),
                message: _mine
                    ? context.tr(
                        'اكتب أول منشور لك، وسيظهر هنا مع حالته.',
                        'Write your first post and it will appear here with its status.',
                      )
                    : context.tr(
                        'كن أول من يشارك معلومة صحية مفيدة.',
                        'Be the first to share useful health information.',
                      ),
                actionLabel: context.tr('منشور جديد', 'New post'),
                onAction: _newPost,
              )
            else ...[
              CardGrid(
                minWidth: 380,
                children: [
                  for (final post in _posts)
                    _PostCard(post: post, onTap: () => _open(post)),
                ],
              ),
              if (_hasMore && !_mine)
                Center(
                  child: OutlinedButton(
                    onPressed: _loadingMore ? null : _loadMore,
                    child: Text(
                      _loadingMore
                          ? context.tr('جارٍ التحميل...', 'Loading...')
                          : context.tr('عرض المزيد', 'Show more'),
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    ),
  );
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post, required this.onTap});

  final ForumPost post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (statusText, statusColor) = forumStatusLabel(context, post.status);
    return SectionCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                forumCategoryIcon(post.category),
                size: 16,
                color: ShifaColors.primary,
              ),
              const SizedBox(width: ShifaSpacing.xs),
              Flexible(
                child: Text(
                  forumCategoryLabel(context, post.category),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ShifaColors.primary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              if (!post.isPublished)
                StatusChip(label: statusText, color: statusColor),
            ],
          ),
          const SizedBox(height: ShifaSpacing.xs),
          Text(
            post.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ShifaColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: ShifaSpacing.xxs),
          Text(
            post.body,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ShifaColors.textSecondary,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
          if (post.status == 'rejected' &&
              (post.reviewNote ?? '').isNotEmpty) ...[
            const SizedBox(height: ShifaSpacing.xs),
            Text(
              '${context.tr('سبب الرفض', 'Reason')}: ${post.reviewNote}',
              style: TextStyle(color: ShifaColors.error, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: ShifaSpacing.sm),
          ForumAuthorLine(author: post.author, date: post.createdAt),
          const SizedBox(height: ShifaSpacing.xs),
          Row(
            children: [
              if (post.videoUrl != null) ...[
                Icon(
                  Icons.play_circle_outline_rounded,
                  size: 18,
                  color: ShifaColors.textSecondary,
                ),
                const SizedBox(width: ShifaSpacing.sm),
              ],
              Icon(
                post.likedByMe
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 18,
                color: post.likedByMe
                    ? ShifaColors.error
                    : ShifaColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Text(
                '${post.likeCount}',
                style: TextStyle(
                  color: ShifaColors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: ShifaSpacing.sm),
              Icon(
                Icons.mode_comment_outlined,
                size: 18,
                color: ShifaColors.textSecondary,
              ),
              const SizedBox(width: 4),
              Text(
                '${post.commentCount}',
                style: TextStyle(
                  color: ShifaColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Chips in one horizontally scrolling row, with an even gap between them.
class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final child in children)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: ShifaSpacing.xs),
            child: child,
          ),
      ],
    ),
  );
}
