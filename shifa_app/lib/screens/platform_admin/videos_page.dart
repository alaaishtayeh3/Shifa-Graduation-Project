import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_locale.dart';
import '../../models/platform_models.dart';
import '../../services/admin_api.dart';
import '../../services/platform_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/form_dialog.dart';

/// Guidance videos shown on the patients' guidelines page.
class AdminVideosPage extends StatefulWidget {
  const AdminVideosPage({super.key});

  @override
  State<AdminVideosPage> createState() => _AdminVideosPageState();
}

class _AdminVideosPageState extends State<AdminVideosPage> {
  int _version = 0;

  Future<void> _add() async {
    final added = await showFormDialog(
      context,
      title: context.tr('فيديو جديد', 'New video'),
      submitLabel: context.tr('إضافة', 'Add'),
      fields: [
        FieldSpec(
          'titleArabic',
          context.tr('العنوان بالعربية', 'Title in Arabic'),
        ),
        FieldSpec(
          'titleEnglish',
          context.tr('العنوان بالإنجليزية', 'Title in English'),
        ),
        FieldSpec(
          'url',
          context.tr('رابط الفيديو', 'Video link'),
          keyboard: TextInputType.url,
          leftToRight: true,
          validator: (value) {
            final uri = Uri.tryParse(value);
            final web =
                uri != null &&
                (uri.scheme == 'https' || uri.scheme == 'http') &&
                uri.host.isNotEmpty;
            return web
                ? null
                : context.tr(
                    'أدخل رابطًا يبدأ بـ https://',
                    'Enter a link starting with https://',
                  );
          },
        ),
      ],
      onSubmit: (values) => PlatformAdminApi.addVideo(
        titleArabic: values['titleArabic']!,
        titleEnglish: values['titleEnglish']!,
        url: values['url']!,
      ),
    );
    if (added && mounted) setState(() => _version++);
  }

  Future<void> _open(GuideVideo video) async {
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(video.url));
    } catch (_) {}
    if (!opened && mounted) {
      showMessage(
        context,
        context.tr('تعذّر فتح الرابط.', 'Could not open the link.'),
      );
    }
  }

  Future<void> _remove(GuideVideo video) async {
    final sure = await confirmAction(
      context,
      title: context.tr('حذف الفيديو', 'Delete video'),
      message: context.tr(
        'حذف «${video.titleArabic}» من القائمة؟',
        'Delete "${video.titleEnglish}" from the list?',
      ),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!sure || !mounted) return;
    try {
      await PlatformAdminApi.deleteVideo(video.id);
      if (mounted) setState(() => _version++);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: context.tr('فيديوهات الإرشادات', 'Guidance videos'),
        subtitle: context.tr(
          'فيديوهات توعوية تظهر للمرضى في صفحة الإرشادات.',
          'Health videos for the patients’ guidelines page.',
        ),
        actions: [
          FilledButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(context.tr('فيديو جديد', 'New video')),
          ),
        ],
      ),
      AdminPanel(
        child: AsyncSection<List<GuideVideo>>(
          key: ValueKey('videos-$_version'),
          load: PlatformApi.videos,
          builder: (context, videos, _) => videos.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: Column(
                    children: [
                      Icon(
                        Icons.video_library_outlined,
                        size: 40,
                        color: ShifaColors.textSecondary,
                      ),
                      const SizedBox(height: ShifaSpacing.sm),
                      Text(
                        context.tr('لا توجد فيديوهات بعد.', 'No videos yet.'),
                        style: TextStyle(color: ShifaColors.textSecondary),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (final video in videos)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.play_circle_outline_rounded,
                          color: ShifaColors.primary,
                        ),
                        title: Text(
                          context.tr(video.titleArabic, video.titleEnglish),
                        ),
                        subtitle: Text(
                          video.url,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.ltr,
                        ),
                        onTap: () => _open(video),
                        trailing: IconButton(
                          tooltip: context.tr('حذف', 'Delete'),
                          onPressed: () => _remove(video),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    ],
  );
}
