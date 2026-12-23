import 'package:flutter/material.dart';

import '../../app/app_routes.dart';
import '../../l10n/app_locale.dart';
import '../../models/health_chat.dart';
import '../../models/json_helpers.dart';
import '../../models/medicine.dart';
import '../../models/prescription_reading.dart';
import '../../services/api_client.dart';
import '../../services/api_http.dart';
import '../../services/cart_store.dart';
import '../../services/file_choice.dart';
import '../../services/patient_api.dart';
import '../../services/pending_prescription.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// Reading a prescription: the patient picks a photo or PDF, the server lists the medicines
/// it can read and matches them to the catalogue, and the patient adds them to the cart.
/// The same file is then attached to the order at checkout, so the pharmacist reviews the
/// real prescription. Only names and strengths are read, never dosing instructions.
class PrescriptionReaderScreen extends StatefulWidget {
  const PrescriptionReaderScreen({super.key});

  @override
  State<PrescriptionReaderScreen> createState() =>
      _PrescriptionReaderScreenState();
}

class _PrescriptionReaderScreenState extends State<PrescriptionReaderScreen> {
  ChosenFile? _file;
  PrescriptionReply? _reply;
  bool _reading = false;
  String? _error;
  int _added = 0;
  late final Future<HealthAssistantStatus> _status =
      HealthAssistantApi.status();

  bool get _isPdf => _file?.name.toLowerCase().endsWith('.pdf') ?? false;

  Future<void> _pick() async {
    try {
      final file = await FileChoice.pick(allowPdf: true);
      if (file == null || !mounted) return;
      setState(() {
        _file = file;
        _reply = null;
        _error = null;
        _added = 0;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(context, error));
    }
  }

  Future<void> _read() async {
    final file = _file;
    if (file == null || _reading) return;
    setState(() {
      _reading = true;
      _error = null;
      _reply = null;
    });
    try {
      final reply = await PrescriptionReaderApi.read(
        bytes: file.bytes,
        filename: file.name,
        contentType: ApiHttp.contentTypeFor(file.name) ?? 'image/jpeg',
        language: context.isArabic ? 'ar' : 'en',
      );
      if (mounted) setState(() => _reply = reply);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(context, error));
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _choosePharmacy(Medicine medicine) async {
    final file = _file;
    if (file == null) return;
    final offer = await showModalBottomSheet<PharmacyOffer>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _OffersSheet(medicine: medicine),
    );
    if (offer == null || !mounted) return;
    CartStore.instance.addOrIncrement(medicine: medicine, offer: offer);
    PendingPrescription.instance.attach(file, medicine.id);
    setState(() => _added++);
    showMessage(
      context,
      context.tr(
        'أُضيف ${medicine.name} إلى السلة، وستُرفق الوصفة بالطلب.',
        '${medicine.name} was added to the cart; the prescription will be attached to the order.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('قراءة الوصفة', 'Read a prescription'),
    selectedIndex: 20,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('قراءة الوصفة', 'Read a prescription'),
          subtitle: context.tr(
            'صوّر وصفتك الطبية، فنقرأ أسماء الأدوية ونجدها في صيدليات شفاء لتضيفها إلى السلة.',
            'Snap your prescription: we read the medicine names and find them in Shifa pharmacies so you can add them to the cart.',
          ),
        ),
        AuthGate(builder: _body),
      ],
    ),
  );

  Widget _body(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FutureBuilder<HealthAssistantStatus>(
        future: _status,
        builder: (context, snapshot) {
          final status = snapshot.data;
          if (status == null || !status.isPrescriptionDemo) {
            return const SizedBox.shrink();
          }
          return _Notice(
            icon: Icons.science_outlined,
            color: ShifaColors.warning,
            text: context.tr(
              'نسخة تجريبية: القراءة لم تُربط بنموذج ذكاء اصطناعي بعد، فالنتيجة مثال ثابت (لكن البحث في الصيدليات حقيقي).',
              'Demo version: reading is not connected to an AI model yet, so the result is a fixed example (the pharmacy search is real).',
            ),
          );
        },
      ),
      _Notice(
        icon: Icons.verified_user_outlined,
        color: ShifaColors.info,
        text: context.tr(
          'نقرأ أسماء الأدوية وتراكيزها فقط، ولا نقرأ تعليمات الجرعات. القراءة قد تخطئ، والصيدلي يراجع الوصفة الأصلية قبل تجهيز الطلب. الملف لا يُحفظ عند القراءة، ويُرفق بالطلب فقط إذا أضفت منه أدوية إلى السلة.',
          'We read medicine names and strengths only, never dosing instructions. Reading can be wrong, and the pharmacist checks the original prescription before preparing the order. The file is not saved when it is read; it is attached to an order only if you add medicines from it to the cart.',
        ),
      ),
      LayoutBuilder(
        builder: (context, constraints) {
          final input = _input(context);
          final result = _result(context);
          if (constraints.maxWidth < 900) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [input, result],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 4, child: input),
              const SizedBox(width: ShifaSpacing.md),
              Expanded(flex: 6, child: result),
            ],
          );
        },
      ),
    ],
  );

  Widget _input(BuildContext context) {
    final file = _file;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading(
            icon: Icons.document_scanner_outlined,
            text: context.tr('الوصفة', 'The prescription'),
          ),
          const SizedBox(height: ShifaSpacing.sm),
          if (file == null)
            _Placeholder(onPick: _reading ? null : _pick)
          else ...[
            if (_isPdf)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ShifaColors.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.picture_as_pdf_outlined,
                      color: ShifaColors.error,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        file.name,
                        style: TextStyle(
                          color: shifaInk,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: Image.memory(
                    file.bytes,
                    fit: BoxFit.contain,
                    semanticLabel: context.tr(
                      'صورة الوصفة',
                      'Prescription photo',
                    ),
                    errorBuilder: (context, _, _) => Container(
                      height: 160,
                      color: ShifaColors.borderSubtle,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: shifaMuted,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _reading ? null : _pick,
                icon: const Icon(Icons.swap_horiz_rounded),
                label: Text(context.tr('تغيير الملف', 'Change file')),
              ),
            ),
          ],
          const SizedBox(height: ShifaSpacing.xs),
          FilledButton.icon(
            onPressed: file == null || _reading ? null : _read,
            icon: _reading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.auto_awesome_outlined),
            label: Text(
              _reading
                  ? context.tr('جارٍ القراءة...', 'Reading...')
                  : context.tr('اقرأ الوصفة', 'Read the prescription'),
            ),
          ),
          if (_added > 0) ...[
            const SizedBox(height: ShifaSpacing.sm),
            OutlinedButton.icon(
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.patientCart),
              icon: const Icon(Icons.shopping_basket_outlined),
              label: Text(context.tr('الذهاب إلى السلة', 'Go to the cart')),
            ),
          ],
        ],
      ),
    );
  }

  Widget _result(BuildContext context) {
    if (_error != null) {
      return SectionCard(
        color: ShifaColors.error.withValues(alpha: 0.06),
        borderColor: ShifaColors.error.withValues(alpha: 0.4),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: ShifaColors.error),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _error!,
                style: TextStyle(color: shifaInk, height: 1.5),
              ),
            ),
            if (_file != null)
              TextButton(
                onPressed: _reading ? null : _read,
                child: Text(context.tr('إعادة المحاولة', 'Try again')),
              ),
          ],
        ),
      );
    }
    if (_reading) {
      return _Message(
        icon: Icons.hourglass_top_rounded,
        title: context.tr(
          'جارٍ قراءة الوصفة...',
          'Reading the prescription...',
        ),
        text: context.tr(
          'قد يستغرق ذلك حتى دقيقة.',
          'This can take up to a minute.',
        ),
        busy: true,
      );
    }
    final reply = _reply;
    if (reply == null) {
      return _Message(
        icon: Icons.medication_outlined,
        title: context.tr('الأدوية تظهر هنا', 'The medicines appear here'),
        text: context.tr(
          'اختر صورة واضحة للوصفة أو ملف PDF، ثم اضغط "اقرأ الوصفة".',
          'Choose a clear photo or a PDF of the prescription, then press "Read the prescription".',
        ),
      );
    }
    final reading = reply.reading;
    if (reply.refused || reading == null) {
      return _Message(
        icon: Icons.no_photography_outlined,
        title: context.tr(
          'تعذّرت قراءة هذا الملف',
          'This file could not be read',
        ),
        text: context.tr(
          'جرّب صورة أوضح للوصفة.',
          'Try a clearer photo of the prescription.',
        ),
      );
    }
    if (!reading.isPrescription) {
      return _Message(
        icon: Icons.description_outlined,
        title: context.tr(
          'لم نجد أدوية في هذا الملف',
          'No medicines found in this file',
        ),
        text: context.tr(
          'تأكد أن الصورة لوصفة طبية وأن الكتابة واضحة، ثم حاول مرة أخرى.',
          'Make sure it is a prescription and the writing is clear, then try again.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'قرأنا ${reading.lines.length} ${reading.lines.length == 1 ? 'دواء' : 'أدوية'}',
                  'We read ${reading.lines.length} medicine${reading.lines.length == 1 ? '' : 's'}',
                ),
                style: TextStyle(
                  color: shifaInk,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              if (reading.notes.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  reading.notes,
                  style: TextStyle(
                    color: shifaMuted,
                    height: 1.5,
                    fontSize: 13,
                  ),
                ),
              ],
              if (reply.demo) ...[
                const SizedBox(height: 8),
                StatusChip(
                  label: context.tr('نتيجة تجريبية', 'Demo result'),
                  color: ShifaColors.warning,
                ),
              ],
            ],
          ),
        ),
        for (final line in reading.lines)
          _LineCard(line: line, onChoose: _choosePharmacy),
      ],
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({required this.line, required this.onChoose});

  final PrescriptionLine line;
  final ValueChanged<Medicine> onChoose;

  String _form(BuildContext context) => switch (line.form) {
    'tablet' => context.tr('أقراص', 'Tablets'),
    'capsule' => context.tr('كبسولات', 'Capsules'),
    'syrup' => context.tr('شراب', 'Syrup'),
    'drops' => context.tr('نقط', 'Drops'),
    'cream' => context.tr('كريم', 'Cream'),
    'injection' => context.tr('حقن', 'Injection'),
    'inhaler' => context.tr('بخاخ', 'Inhaler'),
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final details = [
      if (line.strength.isNotEmpty) ltr(line.strength),
      if (_form(context).isNotEmpty) _form(context),
      if (line.genericName.isNotEmpty && line.genericName != line.name)
        ltr(line.genericName),
    ].join(' · ');
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor:
                    (line.legible ? shifaGreen : ShifaColors.warning)
                        .withValues(alpha: 0.12),
                child: Icon(
                  line.legible
                      ? Icons.medication_rounded
                      : Icons.help_outline_rounded,
                  color: line.legible ? shifaGreen : ShifaColors.warning,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ltr(line.title),
                      style: TextStyle(
                        color: shifaInk,
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                      ),
                    ),
                    if (details.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          details,
                          style: TextStyle(color: shifaMuted, fontSize: 12.5),
                        ),
                      ),
                    if (line.written.isNotEmpty && line.written != line.title)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '${context.tr('مكتوب', 'Written')}: ${ltr(line.written)}',
                          style: TextStyle(color: shifaMuted, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
              if (!line.legible)
                StatusChip(
                  label: context.tr('غير واضح', 'Unclear'),
                  color: ShifaColors.warning,
                ),
            ],
          ),
          const SizedBox(height: ShifaSpacing.sm),
          if (line.matches.isEmpty)
            Text(
              line.legible
                  ? context.tr(
                      'لم نجد هذا الدواء في صيدليات شفاء حاليًا. اسأل الصيدلي عن بديل.',
                      'We did not find this medicine in Shifa pharmacies right now. Ask a pharmacist about an alternative.',
                    )
                  : context.tr(
                      'لم نستطع قراءة هذا السطر بوضوح. اعرض الوصفة على الصيدلي.',
                      'We could not read this line clearly. Show the prescription to a pharmacist.',
                    ),
              style: TextStyle(color: shifaMuted, fontSize: 13, height: 1.5),
            )
          else
            for (final match in line.matches)
              _MatchRow(match: match, onChoose: onChoose),
        ],
      ),
    );
  }
}

class _MatchRow extends StatelessWidget {
  const _MatchRow({required this.match, required this.onChoose});

  final PrescriptionMatch match;
  final ValueChanged<Medicine> onChoose;

  @override
  Widget build(BuildContext context) {
    final m = match.medicine;
    final available = match.availableCount > 0;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ShifaColors.border),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 180, maxWidth: 360),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${m.name} · ${m.strength}',
                  style: TextStyle(
                    color: shifaInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    StatusChip(
                      label: match.same
                          ? context.tr('نفس الدواء', 'Same medicine')
                          : context.tr(
                              'مشابه: تأكد مع الصيدلي',
                              'Related: check with the pharmacist',
                            ),
                      color: match.same
                          ? ShifaColors.success
                          : ShifaColors.warning,
                    ),
                    if (m.requiresPrescription)
                      StatusChip(
                        label: context.tr('يحتاج وصفة', 'Prescription'),
                        color: ShifaColors.info,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (available)
            FilledButton.tonalIcon(
              onPressed: () => onChoose(m),
              icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
              label: Text(
                match.lowestPrice == null
                    ? context.tr('اختر صيدلية', 'Choose a pharmacy')
                    : context.tr(
                        'من ${shekel(match.lowestPrice!)}',
                        'From ${shekel(match.lowestPrice!)}',
                      ),
              ),
            )
          else
            Text(
              context.tr('غير متوفر حاليًا', 'Not available now'),
              style: TextStyle(color: shifaMuted, fontSize: 12.5),
            ),
        ],
      ),
    );
  }
}

/// The pharmacies that have this medicine, cheapest first. Pops the chosen offer.
class _OffersSheet extends StatelessWidget {
  const _OffersSheet({required this.medicine});

  final Medicine medicine;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: FutureBuilder<List<PharmacyOffer>>(
        future: ApiClient.fetchOffers(medicine.id),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                errorText(context, snapshot.error!),
                textAlign: TextAlign.center,
              ),
            );
          }
          final offers = snapshot.data;
          if (offers == null) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final buyable = [
            for (final o in offers)
              if (o.available && o.pharmacyId != null) o,
          ]..sort((a, b) => a.price.compareTo(b.price));
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr(
                  'اختر صيدلية لـ${medicine.name}',
                  'Choose a pharmacy for ${medicine.name}',
                ),
                style: TextStyle(
                  color: shifaInk,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: ShifaSpacing.sm),
              if (buyable.isEmpty)
                Text(
                  context.tr(
                    'لا توجد صيدلية لديها هذا الدواء الآن.',
                    'No pharmacy has this medicine right now.',
                  ),
                  style: TextStyle(color: shifaMuted),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final offer in buyable)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.local_pharmacy_outlined,
                            color: shifaGreen,
                          ),
                          title: Text(offer.pharmacyName),
                          subtitle: Text(offer.area),
                          trailing: Text(
                            shekel(offer.price),
                            style: TextStyle(
                              color: shifaDeepGreen,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          onTap: () => Navigator.of(context).pop(offer),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: ShifaSpacing.sm),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: shifaInk, fontSize: 12.5, height: 1.5),
          ),
        ),
      ],
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: shifaGreen),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            color: shifaDeepGreen,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
      ),
    ],
  );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.onPick});

  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) => Material(
    color: shifaGreen.withValues(alpha: 0.05),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: shifaGreen.withValues(alpha: 0.35)),
        ),
        child: Column(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: shifaGreen.withValues(alpha: 0.12),
              child: Icon(
                Icons.document_scanner_rounded,
                color: shifaGreen,
                size: 28,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              context.tr('أضف صورة الوصفة', 'Add the prescription'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: shifaInk,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr(
                'صورة واضحة ومستقيمة للوصفة كاملة، أو ملف PDF. JPG أو PNG أو PDF حتى 5 ميغابايت.',
                'A clear, straight photo of the whole prescription, or a PDF. JPG, PNG or PDF up to 5 MB.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: shifaMuted, fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.upload_file_rounded),
              label: Text(context.tr('اختر ملفًا', 'Choose a file')),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    this.busy = false,
  });

  final IconData icon;
  final String title;
  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          if (busy)
            const SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(strokeWidth: 3),
            )
          else
            CircleAvatar(
              radius: 26,
              backgroundColor: shifaGreen.withValues(alpha: 0.1),
              child: Icon(icon, color: shifaGreen, size: 26),
            ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: shifaInk,
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: shifaMuted, height: 1.6, fontSize: 13),
          ),
        ],
      ),
    ),
  );
}
