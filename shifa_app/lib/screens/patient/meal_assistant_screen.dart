import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/health_chat.dart';
import '../../models/json_helpers.dart';
import '../../models/meal_analysis.dart';
import '../../services/api_http.dart';
import '../../services/file_choice.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// The meal assistant: the patient picks a photo of a meal and gets a rough estimate of its
/// calories and nutrients, its benefits and cautions, and notes for the conditions they chose.
/// Everything shown comes from the server; nothing here is nutrition data.
class MealAssistantScreen extends StatefulWidget {
  const MealAssistantScreen({super.key});

  @override
  State<MealAssistantScreen> createState() => _MealAssistantScreenState();
}

class _MealAssistantScreenState extends State<MealAssistantScreen> {
  final _note = TextEditingController();
  final Set<String> _conditions = {};
  ChosenFile? _photo;
  MealReply? _reply;
  bool _sending = false;
  String? _error;
  late final Future<HealthAssistantStatus> _status =
      HealthAssistantApi.status();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final file = await FileChoice.pick(allowPdf: false);
      if (file == null || !mounted) return;
      setState(() {
        _photo = file;
        _reply = null;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(context, error));
    }
  }

  void _clear() => setState(() {
    _photo = null;
    _reply = null;
    _error = null;
  });

  Future<void> _analyse() async {
    final photo = _photo;
    if (photo == null || _sending) return;
    final type = ApiHttp.contentTypeFor(photo.name) ?? 'image/jpeg';
    setState(() {
      _sending = true;
      _error = null;
      _reply = null;
    });
    try {
      final reply = await MealAssistantApi.analyse(
        bytes: photo.bytes,
        filename: photo.name,
        contentType: type,
        conditions: [
          for (final (key, _, _) in mealConditions)
            if (_conditions.contains(key)) key,
        ],
        note: _note.text,
        language: context.isArabic ? 'ar' : 'en',
      );
      if (mounted) setState(() => _reply = reply);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(context, error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('مساعد الوجبات', 'Meal assistant'),
    selectedIndex: 19,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('مساعد الوجبات', 'Meal assistant'),
          subtitle: context.tr(
            'صوّر وجبتك واعرف سعراتها التقريبية ومكوناتها وفوائدها وما يجب الانتباه له.',
            'Snap your meal to see its rough calories, nutrients, benefits and what to watch.',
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
          if (status == null || !status.isMealDemo) {
            return const SizedBox.shrink();
          }
          return _Notice(
            icon: Icons.science_outlined,
            color: ShifaColors.warning,
            text: context.tr(
              'نسخة تجريبية: مساعد الوجبات لم يُربط بنموذج ذكاء اصطناعي بعد، فالنتيجة هنا مثال ثابت.',
              'Demo version: the meal assistant is not connected to an AI model yet, so the result is a fixed example.',
            ),
          );
        },
      ),
      _Notice(
        icon: Icons.info_outline_rounded,
        color: ShifaColors.info,
        text: context.tr(
          'النتيجة تقدير تقريبي من الصورة وليست قياسًا دقيقًا، ولا تغني عن أخصائي التغذية أو الطبيب. الصورة لا تُحفظ، وتُرسل مع اختياراتك إلى خدمة الذكاء الاصطناعي لتحليلها فقط.',
          'The result is a rough estimate from the photo, not a measurement, and does not replace a dietitian or doctor. The photo is not saved; it is sent with your choices to the AI service only to analyse it.',
        ),
      ),
      LayoutBuilder(
        builder: (context, constraints) {
          final input = _InputCard(
            photo: _photo,
            conditions: _conditions,
            note: _note,
            sending: _sending,
            onPick: _pick,
            onClear: _clear,
            onToggle: (key) => setState(() {
              if (!_conditions.remove(key)) _conditions.add(key);
            }),
            onAnalyse: _analyse,
          );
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
              Expanded(flex: 5, child: input),
              const SizedBox(width: ShifaSpacing.md),
              Expanded(flex: 6, child: result),
            ],
          );
        },
      ),
    ],
  );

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
            if (_photo != null)
              TextButton(
                onPressed: _sending ? null : _analyse,
                child: Text(context.tr('إعادة المحاولة', 'Try again')),
              ),
          ],
        ),
      );
    }
    if (_sending) return const _Analysing();
    final reply = _reply;
    if (reply == null) return const _Waiting();
    final analysis = reply.analysis;
    if (reply.refused || analysis == null) {
      return _Message(
        icon: Icons.no_photography_outlined,
        title: context.tr(
          'تعذّر تحليل هذه الصورة',
          'This photo could not be analysed',
        ),
        text: context.tr(
          'جرّب صورة أخرى واضحة لطعام أو شراب.',
          'Try another clear photo of food or drink.',
        ),
      );
    }
    if (!analysis.isFood) {
      return _Message(
        icon: Icons.no_food_outlined,
        title: context.tr('لا تظهر وجبة في الصورة', 'No meal in this photo'),
        text: context.tr(
          'صوّر الطبق من الأعلى وفي إضاءة جيدة، ثم حاول مرة أخرى.',
          'Take the photo from above in good light, then try again.',
        ),
      );
    }
    return _ResultCard(analysis: analysis, demo: reply.demo);
  }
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

class _InputCard extends StatelessWidget {
  const _InputCard({
    required this.photo,
    required this.conditions,
    required this.note,
    required this.sending,
    required this.onPick,
    required this.onClear,
    required this.onToggle,
    required this.onAnalyse,
  });

  final ChosenFile? photo;
  final Set<String> conditions;
  final TextEditingController note;
  final bool sending;
  final VoidCallback onPick;
  final VoidCallback onClear;
  final ValueChanged<String> onToggle;
  final VoidCallback onAnalyse;

  @override
  Widget build(BuildContext context) {
    final picked = photo;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading(
            icon: Icons.photo_camera_outlined,
            text: context.tr('صورة الوجبة', 'Meal photo'),
          ),
          const SizedBox(height: ShifaSpacing.sm),
          if (picked == null)
            _PhotoPlaceholder(onPick: sending ? null : onPick)
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Image.memory(
                  picked.bytes,
                  fit: BoxFit.cover,
                  semanticLabel: context.tr('صورة الوجبة', 'Meal photo'),
                  errorBuilder: (context, _, _) => Container(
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
            Wrap(
              spacing: ShifaSpacing.xs,
              children: [
                TextButton.icon(
                  onPressed: sending ? null : onPick,
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: Text(context.tr('تغيير الصورة', 'Change photo')),
                ),
                TextButton.icon(
                  onPressed: sending ? null : onClear,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(context.tr('إزالة', 'Remove')),
                ),
              ],
            ),
          ],
          const SizedBox(height: ShifaSpacing.sm),
          _Heading(
            icon: Icons.favorite_border_rounded,
            text: context.tr(
              'حالتك الصحية (اختياري)',
              'Your health (optional)',
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr(
              'اختر ما ينطبق عليك لتحصل على ملاحظات تناسبك.',
              'Pick what applies to you to get notes that fit you.',
            ),
            style: TextStyle(color: shifaMuted, fontSize: 12.5),
          ),
          const SizedBox(height: ShifaSpacing.xs),
          Wrap(
            spacing: ShifaSpacing.xs,
            runSpacing: ShifaSpacing.xs,
            children: [
              for (final (key, arabic, english) in mealConditions)
                FilterChip(
                  label: Text(context.tr(arabic, english)),
                  selected: conditions.contains(key),
                  onSelected: sending ? null : (_) => onToggle(key),
                ),
            ],
          ),
          const SizedBox(height: ShifaSpacing.sm),
          TextField(
            controller: note,
            enabled: !sending,
            maxLength: 300,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: context.tr('ملاحظة (اختياري)', 'Note (optional)'),
              hintText: context.tr(
                'مثلًا: صحن كامل، أو مطبوخ بزيت الزيتون',
                'For example: a full plate, or cooked in olive oil',
              ),
            ),
          ),
          const SizedBox(height: ShifaSpacing.xs),
          FilledButton.icon(
            onPressed: picked == null || sending ? null : onAnalyse,
            icon: sending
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
              sending
                  ? context.tr('جارٍ التحليل...', 'Analysing...')
                  : context.tr('حلّل الوجبة', 'Analyse the meal'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder({required this.onPick});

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
                Icons.restaurant_rounded,
                color: shifaGreen,
                size: 28,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              context.tr(
                'أضف صورة واضحة لوجبتك',
                'Add a clear photo of your meal',
              ),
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
                'صوّر الطبق من الأعلى وفي إضاءة جيدة. JPG أو PNG حتى 5 ميغابايت.',
                'Shoot the plate from above in good light. JPG or PNG up to 5 MB.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: shifaMuted, fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(context.tr('اختر صورة', 'Choose a photo')),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: color ?? shifaGreen),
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

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => _Message(
    icon: Icons.auto_awesome_outlined,
    title: context.tr('النتيجة تظهر هنا', 'The result appears here'),
    text: context.tr(
      'اختر صورة الوجبة ثم اضغط "حلّل الوجبة". ستعرف السعرات التقريبية والبروتين والكربوهيدرات والدهون، مع الفوائد والمحاذير.',
      'Choose a meal photo, then press "Analyse the meal". You will see the rough calories, protein, carbs and fat, with benefits and cautions.',
    ),
  );
}

class _Analysing extends StatelessWidget {
  const _Analysing();

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          const SizedBox(
            width: 32,
            height: 32,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 14),
          Text(
            context.tr('جارٍ تحليل الصورة...', 'Analysing the photo...'),
            style: TextStyle(color: shifaInk, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr(
              'قد يستغرق ذلك حتى دقيقة.',
              'This can take up to a minute.',
            ),
            style: TextStyle(color: shifaMuted, fontSize: 12.5),
          ),
        ],
      ),
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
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

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.analysis, required this.demo});

  final MealAnalysis analysis;
  final bool demo;

  String _confidence(BuildContext context) => switch (analysis.confidence) {
    'high' => context.tr('دقة التقدير: عالية', 'Estimate: fairly sure'),
    'medium' => context.tr('دقة التقدير: متوسطة', 'Estimate: somewhat sure'),
    _ => context.tr('دقة التقدير: منخفضة', 'Estimate: unsure'),
  };

  Color get _confidenceColor => switch (analysis.confidence) {
    'high' => ShifaColors.success,
    'medium' => ShifaColors.info,
    _ => ShifaColors.warning,
  };

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    final calories = a.caloriesMin == a.caloriesMax
        ? '${a.caloriesMax}'
        : '${a.caloriesMin}–${a.caloriesMax}';
    final grams = context.tr('غ', 'g');
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (a.title.isNotEmpty)
            Text(
              a.title,
              style: TextStyle(
                color: shifaInk,
                fontWeight: FontWeight.w800,
                fontSize: 17,
                height: 1.4,
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: ShifaSpacing.xs,
            runSpacing: ShifaSpacing.xs,
            children: [
              StatusChip(label: _confidence(context), color: _confidenceColor),
              if (demo)
                StatusChip(
                  label: context.tr('نتيجة تجريبية', 'Demo result'),
                  color: ShifaColors.warning,
                ),
            ],
          ),
          const SizedBox(height: ShifaSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: shifaGreen.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.local_fire_department_outlined,
                  color: shifaGreen,
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ltr(calories),
                        style: TextStyle(
                          color: shifaDeepGreen,
                          fontWeight: FontWeight.w900,
                          fontSize: 28,
                        ),
                      ),
                      Text(
                        a.servingBasis.isEmpty
                            ? context.tr(
                                'سعرة حرارية تقريبًا',
                                'calories, roughly',
                              )
                            : context.tr(
                                'سعرة حرارية تقريبًا · ${a.servingBasis}',
                                'calories, roughly · ${a.servingBasis}',
                              ),
                        style: TextStyle(color: shifaMuted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ShifaSpacing.sm),
          Row(
            children: [
              _Nutrient(
                label: context.tr('بروتين', 'Protein'),
                value: '${a.protein} $grams',
              ),
              const SizedBox(width: 8),
              _Nutrient(
                label: context.tr('كربوهيدرات', 'Carbs'),
                value: '${a.carbs} $grams',
              ),
              const SizedBox(width: 8),
              _Nutrient(
                label: context.tr('دهون', 'Fat'),
                value: '${a.fat} $grams',
              ),
              const SizedBox(width: 8),
              _Nutrient(
                label: context.tr('ألياف', 'Fiber'),
                value: '${a.fiber} $grams',
              ),
            ],
          ),
          if (a.dishes.isNotEmpty) ...[
            const SizedBox(height: ShifaSpacing.md),
            _Heading(
              icon: Icons.restaurant_menu_rounded,
              text: context.tr('ما في الطبق', 'On the plate'),
            ),
            const SizedBox(height: 6),
            for (final dish in a.dishes)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: Icon(Icons.circle, size: 6, color: shifaGreen),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: dish.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (dish.portion != null &&
                                dish.portion!.isNotEmpty)
                              TextSpan(
                                text: ' · ${dish.portion}',
                                style: TextStyle(color: shifaMuted),
                              ),
                          ],
                        ),
                        style: TextStyle(color: shifaInk, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          _Points(
            icon: Icons.check_circle_outline_rounded,
            color: ShifaColors.success,
            title: context.tr('الفوائد', 'Benefits'),
            items: a.benefits,
          ),
          _Points(
            icon: Icons.warning_amber_rounded,
            color: ShifaColors.warning,
            title: context.tr('انتبه إلى', 'Watch out for'),
            items: a.cautions,
          ),
          _Points(
            icon: Icons.favorite_border_rounded,
            color: ShifaColors.info,
            title: context.tr('ملاحظات لحالتك', 'Notes for your health'),
            items: a.conditionNotes,
          ),
          _Points(
            icon: Icons.lightbulb_outline_rounded,
            color: shifaGreen,
            title: context.tr('نصائح', 'Tips'),
            items: a.tips,
          ),
          const SizedBox(height: ShifaSpacing.sm),
          Text(
            context.tr(
              'الأرقام تقديرية من الصورة. إذا كنت تتبع حمية لحالة صحية، فالطبيب أو أخصائي التغذية يحدد ما يناسبك.',
              'The numbers are estimates from the photo. If you follow a diet for a health condition, your doctor or dietitian decides what suits you.',
            ),
            style: TextStyle(color: shifaMuted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _Nutrient extends StatelessWidget {
  const _Nutrient({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ShifaColors.border),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: shifaInk,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(color: shifaMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Points extends StatelessWidget {
  const _Points({
    required this.icon,
    required this.color,
    required this.title,
    required this.items,
  });

  final IconData icon;
  final Color color;
  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: ShifaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading(icon: icon, text: title, color: color),
          const SizedBox(height: 6),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Icon(Icons.circle, size: 6, color: color),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item,
                      style: TextStyle(color: shifaInk, height: 1.55),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
