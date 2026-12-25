import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';

/// How Shifa handles personal data, written from what the app and server actually do.
/// It is a project draft, not a document reviewed by a lawyer, and says so.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _sections = <(IconData, String, String, List<(String, String)>)>[
    (
      Icons.folder_shared_outlined,
      'ما الذي نحفظه',
      'What we keep',
      [
        (
          'بيانات الحساب: الاسم والبريد، والهاتف وتاريخ الميلاد إن أضفتهما.',
          'Account details: name and email, plus phone and date of birth if you add them.',
        ),
        (
          'العناوين والطلبات وصور الوصفات المرفقة بالطلبات.',
          'Addresses, orders and the prescription photos attached to orders.',
        ),
        (
          'ما تضيفه بنفسك: تذكيرات الأدوية، صندوق الأدوية، ملفات الأطفال وتطعيماتهم، ومنشورات المنتدى.',
          'What you add yourself: medicine reminders, the home medicine box, children and their vaccinations, and forum posts.',
        ),
      ],
    ),
    (
      Icons.visibility_outlined,
      'من يرى بياناتك',
      'Who sees your data',
      [
        (
          'الصيدلية التي تطلب منها ترى طلبك وعنوان التوصيل وصورة الوصفة، لتجهيز الطلب فقط.',
          'The pharmacy you order from sees your order, delivery address and prescription photo, only to prepare the order.',
        ),
        (
          'مشرفو شفاء يرون بيانات الحساب عند الحاجة للدعم أو مراجعة البلاغات.',
          'Shifa administrators see account details when needed for support or to review reports.',
        ),
        (
          'منشورات المنتدى يراها الجميع باسمك بعد موافقة الإدارة.',
          'Forum posts are public, under your name, once approved.',
        ),
      ],
    ),
    (
      Icons.auto_awesome_outlined,
      'المساعدات الذكية',
      'Smart assistants',
      [
        (
          'أسئلتك للمساعد، وصور الوجبات والوصفات التي تطلب قراءتها، تُرسل إلى خدمة ذكاء اصطناعي خارجية (Google Gemini) للحصول على الجواب.',
          'Your questions to the assistant, and the meal and prescription photos you ask us to read, are sent to an outside AI service (Google Gemini) to get the answer.',
        ),
        (
          'لا يحفظ خادم شفاء نص المحادثات ولا هذه الصور. ولا نرسل اسمك أو بريدك أو أسماء أطفالك إلى خدمة الذكاء الاصطناعي.',
          'The Shifa server keeps neither the conversations nor these photos. Your name, email and your children\'s names are not sent to the AI service.',
        ),
        (
          'عند طلب الملخص الشهري الذكي أو شرح نشرة الدواء عن الأعشاب، تُرسل الأرقام وأسماء الأدوية وجمل النشرة فقط. وعندما يطلب مدير المنصة اقتراحًا لمنشور في المنتدى، يُرسل عنوان المنشور ونصه دون اسم كاتبه.',
          'For the smart monthly summary or a plain-words explanation of a label about herbs, only the numbers, medicine names and label sentences are sent. When the platform administrator asks for a suggestion on a forum post, its title and text are sent, without the author\'s name.',
        ),
        (
          'لا تكتب في المحادثة بيانات تعرّف بك أو بغيرك.',
          'Do not type details that identify you or anyone else.',
        ),
      ],
    ),
    (
      Icons.login_rounded,
      'الدخول بجوجل أو فيسبوك',
      'Google or Facebook sign-in',
      [
        (
          'نأخذ منهما اسمك وبريدك فقط، لإنشاء حسابك أو ربطه.',
          'We take only your name and email from them, to create or link your account.',
        ),
      ],
    ),
    (
      Icons.phone_android_rounded,
      'على جهازك',
      'On your device',
      [
        (
          'تُحفظ جلسة الدخول والسلة والمفضلة على جهازك. تسجيل الخروج يمسح الجلسة.',
          'Your sign-in session, cart and favourites are kept on your device. Signing out clears the session.',
        ),
      ],
    ),
    (
      Icons.person_off_outlined,
      'حذف حسابك',
      'Deleting your account',
      [
        (
          'تستطيع حذف حسابك من صفحة حسابي. نمسح بياناتك الشخصية والصحية، ونُبقي سجلات الطلبات بلا اسم لأن الصيدليات تحتاجها.',
          'You can delete your account from the account page. We erase your personal and health details and keep order records without your name, because pharmacies need them.',
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShifaColors.background,
    appBar: AppBar(
      title: Text(context.tr('الخصوصية وبياناتك', 'Privacy and your data')),
    ),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ShifaSpacing.md),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr(
                  'كيف يتعامل شفاء مع بياناتك، بلغة بسيطة.',
                  'How Shifa handles your data, in plain words.',
                ),
                style: TextStyle(color: shifaMuted, height: 1.6),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              for (final (icon, ar, en, lines) in _sections) ...[
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: ShifaColors.primaryContainer,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(icon, color: shifaGreen, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.tr(ar, en),
                              style: TextStyle(
                                color: shifaInk,
                                fontWeight: FontWeight.w800,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      for (final (lineAr, lineEn) in lines)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: shifaGreen,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  context.tr(lineAr, lineEn),
                                  style: TextStyle(
                                    color: shifaInk,
                                    height: 1.6,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: ShifaSpacing.sm),
              ],
              Text(
                context.tr(
                  'هذه الصفحة مسودة ضمن مشروع تخرج، وليست وثيقة قانونية راجعها محامٍ.',
                  'This page is a draft for a graduation project, not a legal document reviewed by a lawyer.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(color: shifaMuted, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
