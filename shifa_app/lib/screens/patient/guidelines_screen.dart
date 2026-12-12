import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_locale.dart';
import '../../models/platform_models.dart';
import '../../services/platform_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

typedef _Text = (String, String);

class _Topic {
  const _Topic(this.title, this.icon, this.points);

  final _Text title;
  final IconData icon;
  final List<_Text> points;
}

// General safety advice only: nothing here names a dose or treats a condition.
const _topics = [
  _Topic(('كيف تستخدم شفاء', 'How to use Shifa'), Icons.help_outline_rounded, [
    ('ابحث عن الدواء وقارن سعره وتوفره بين الصيدليات.', 'Search for a medicine and compare price and availability across pharmacies.'),
    ('أضفه إلى السلة واختر الاستلام أو التوصيل.', 'Add it to the cart and choose pickup or delivery.'),
    ('إن كان يحتاج وصفة، ارفعها وانتظر موافقة الصيدلي.', 'If it needs a prescription, upload it and wait for the pharmacist to approve.'),
    ('قبل الخروج، افتح خريطة الصيدليات وتأكد من الطريق.', 'Before leaving, open the pharmacy map and check the road.'),
  ]),
  _Topic(('استخدام الدواء بأمان', 'Using medicines safely'), Icons.verified_user_outlined, [
    ('اتبع تعليمات طبيبك أو الصيدلي، واقرأ النشرة.', 'Follow your doctor or pharmacist, and read the leaflet.'),
    ('لا تشارك دواءك الموصوف مع غيرك.', 'Do not share your prescription medicine with others.'),
    ('أخبر الصيدلي بكل أدويتك وحساسيتك قبل دواء جديد.', 'Tell the pharmacist all your medicines and allergies before a new one.'),
    ('لا توقف دواء مزمنًا من نفسك.', 'Do not stop a long-term medicine on your own.'),
  ]),
  _Topic(('المضادات الحيوية', 'Antibiotics'), Icons.medication_liquid_outlined, [
    ('لا تأخذ مضادًا حيويًا إلا بوصفة. لا يعالج الرشح والإنفلونزا.', 'Take antibiotics only with a prescription. They do not treat colds or flu.'),
    ('خذه كما وصفه الطبيب، واسأله قبل أن تتوقف.', 'Take it as prescribed, and ask before stopping.'),
    ('لا تحتفظ بالباقي لمرة أخرى.', 'Do not keep leftovers for another time.'),
  ]),
  _Topic(('التخزين والصلاحية', 'Storage and expiry'), Icons.inventory_2_outlined, [
    ('احفظ الدواء في علبته، بعيدًا عن الحرارة والرطوبة وعن الأطفال.', 'Keep medicines in their box, away from heat, damp and children.'),
    ('ما يحتاج تبريدًا يبقى في الثلاجة ولا يُجمَّد.', 'Refrigerated medicines stay in the fridge, never the freezer.'),
    ('لا تستخدم دواء منتهيًا، واسأل الصيدلية كيف تتخلص منه.', 'Do not use expired medicine; ask a pharmacy how to dispose of it.'),
  ]),
  _Topic(('متى تطلب المساعدة فورًا', 'When to get help at once'), Icons.emergency_outlined, [
    ('صعوبة في التنفس، أو تورم الوجه أو الحلق بعد دواء.', 'Trouble breathing, or swelling of the face or throat after a medicine.'),
    ('أخذ كمية أكبر من الموصوفة، أو ابتلاع طفل لدواء.', 'Taking more than prescribed, or a child swallowing a medicine.'),
    ('الإسعاف (الهلال الأحمر الفلسطيني): 101', 'Ambulance (Palestine Red Crescent): 101'),
  ]),
];

// MedlinePlus is run by the U.S. National Library of Medicine.
const _resources = [
  (('معلومات صحية بالعربية', 'Health information in Arabic'), 'https://medlineplus.gov/languages/arabic.html'),
  (('فيديوهات صحية (بالإنجليزية)', 'Health videos'), 'https://medlineplus.gov/videosandcooltools.html'),
  (('استخدام البخاخ (بالإنجليزية)', 'Using an inhaler'), 'https://medlineplus.gov/ency/patientinstructions/000041.htm'),
  (('البخاخ مع القمع (بالإنجليزية)', 'Using an inhaler with a spacer'), 'https://medlineplus.gov/ency/patientinstructions/000042.htm'),
  (('إعطاء حقنة الإنسولين (بالإنجليزية)', 'Giving an insulin injection'), 'https://medlineplus.gov/ency/patientinstructions/000660.htm'),
];

class GuidelinesScreen extends StatelessWidget {
  const GuidelinesScreen({super.key});

  Future<void> _open(BuildContext context, String url) async {
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(url));
    } catch (_) {}
    if (!opened && context.mounted) {
      showMessage(context, context.tr('تعذّر فتح الرابط.', 'Could not open the link.'));
    }
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('الإرشادات', 'Guidelines'),
    selectedIndex: 12,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('الإرشادات', 'Guidelines'),
          subtitle: context.tr(
            'نصائح عامة، ولا تغني عن الطبيب أو الصيدلي.',
            'General advice. It does not replace a doctor or pharmacist.',
          ),
        ),
        for (final topic in _topics)
          SectionCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              shape: const Border(),
              leading: Icon(topic.icon, color: ShifaColors.primary),
              title: Text(context.tr(topic.title.$1, topic.title.$2)),
              children: [
                for (final point in topic.points)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.check_rounded, size: 18),
                    title: Text(context.tr(point.$1, point.$2)),
                  ),
              ],
            ),
          ),
        Text(
          context.tr('فيديوهات ومصادر موثوقة', 'Videos and trusted sources'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: ShifaSpacing.sm),
        _PlatformVideos(onOpen: (url) => _open(context, url)),
        for (final (title, url) in _resources)
          SectionCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.play_circle_outline_rounded),
              title: Text(context.tr(title.$1, title.$2)),
              subtitle: const Text('MedlinePlus'),
              trailing: const Icon(Icons.open_in_new_rounded),
              onTap: () => _open(context, url),
            ),
          ),
      ],
    ),
  );
}

/// The videos the platform administrator added. The trusted sources below stay
/// available if these cannot be loaded.
class _PlatformVideos extends StatefulWidget {
  const _PlatformVideos({required this.onOpen});

  final void Function(String url) onOpen;

  @override
  State<_PlatformVideos> createState() => _PlatformVideosState();
}

class _PlatformVideosState extends State<_PlatformVideos> {
  late final Future<List<GuideVideo>> _videos = PlatformApi.videos().then(
    (list) => list,
    onError: (_) => <GuideVideo>[],
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<GuideVideo>>(
    future: _videos,
    builder: (context, snapshot) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final video in snapshot.data ?? const <GuideVideo>[])
          SectionCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(
                Icons.play_circle_fill_rounded,
                color: ShifaColors.primary,
              ),
              title: Text(context.tr(video.titleArabic, video.titleEnglish)),
              subtitle: Text(context.tr('من إدارة شفاء', 'From Shifa')),
              trailing: const Icon(Icons.open_in_new_rounded),
              onTap: () => widget.onOpen(video.url),
            ),
          ),
      ],
    ),
  );
}
