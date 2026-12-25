import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/admin_models.dart';
import '../../models/json_helpers.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/admin_api.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_charts.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/common_widgets.dart';

/// Pick a pharmacy, read its reviews and remove abusive ones.
class AdminReviewsPage extends StatefulWidget {
  const AdminReviewsPage({super.key});

  @override
  State<AdminReviewsPage> createState() => _AdminReviewsPageState();
}

class _AdminReviewsPageState extends State<AdminReviewsPage> {
  int? _pharmacyId;
  int _version = 0;

  /// 0 shows every rating.
  int _stars = 0;

  Future<void> _delete(PharmacyReview review) async {
    final ok = await confirmAction(
      context,
      title: context.tr('حذف التقييم', 'Delete the review'),
      message: context.tr(
        'حذف هذا التقييم نهائيًا؟',
        'Delete this review permanently?',
      ),
      confirmLabel: context.tr('حذف', 'Delete'),
    );
    if (!ok || !mounted) return;
    try {
      await PlatformAdminApi.deleteRating(review.id);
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
        title: context.tr('مراجعة التقييمات', 'Review moderation'),
        subtitle: context.tr(
          'احذف التقييمات المسيئة أو المزيفة.',
          'Remove abusive or fake reviews.',
        ),
      ),
      AsyncSection<List<AdminPharmacy>>(
        load: PlatformAdminApi.pharmacies,
        builder: (context, pharmacies, _) {
          // Opens on the first pharmacy so there is something to read.
          final pharmacyId =
              _pharmacyId ?? (pharmacies.isEmpty ? null : pharmacies.first.id);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<int>(
                initialValue: pharmacyId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.tr('اختر صيدلية', 'Choose a pharmacy'),
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: ShifaColors.surface,
                ),
                items: [
                  for (final p in pharmacies)
                    DropdownMenuItem(
                      value: p.id,
                      child: Text('${p.name} · ${p.area}'),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _pharmacyId = value;
                  _stars = 0;
                  _version++;
                }),
              ),
              const SizedBox(height: ShifaSpacing.md),
              if (pharmacyId == null)
                EmptyState(
                  icon: Icons.reviews_outlined,
                  title: context.tr(
                    'اختر صيدلية لعرض تقييماتها.',
                    'Choose a pharmacy to see its reviews.',
                  ),
                )
              else
                AsyncSection<PharmacyReviews>(
                  key: ValueKey('reviews$pharmacyId$_version'),
                  load: () => PharmaciesApi.reviews(pharmacyId, limit: 100),
                  builder: (context, data, _) => _reviews(context, data),
                ),
            ],
          );
        },
      ),
    ],
  );

  Widget _reviews(BuildContext context, PharmacyReviews data) {
    if (data.reviews.isEmpty) {
      return EmptyState(
        icon: Icons.reviews_outlined,
        title: context.tr(
          'لا توجد تقييمات لهذه الصيدلية بعد.',
          'This pharmacy has no reviews yet.',
        ),
      );
    }
    final shown = data.reviews
        .where((r) => _stars == 0 || r.stars == _stars)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminColumns(
          flex: const [1, 2],
          children: [
            AdminPanel(
              title: context.tr('متوسط التقييم', 'Average rating'),
              child: Column(
                children: [
                  Text(
                    data.average?.toStringAsFixed(1) ?? '—',
                    style: const TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  StarRating(stars: data.average ?? 0, size: 22),
                  Text(
                    context.tr('${data.count} تقييم', '${data.count} ratings'),
                    style: TextStyle(color: ShifaColors.textSecondary),
                  ),
                ],
              ),
            ),
            AdminPanel(
              title: context.tr('توزيع النجوم', 'Stars given'),
              child: RankBars(
                emptyText: context.tr('لا توجد تقييمات.', 'No ratings.'),
                items: [
                  for (var stars = 5; stars >= 1; stars--)
                    (
                      label: context.tr('$stars نجوم', '$stars stars'),
                      value: (data.breakdown[stars] ?? 0).toDouble(),
                      display: '${data.breakdown[stars] ?? 0}',
                    ),
                ],
              ),
            ),
          ],
        ),
        FilterChips<int>(
          options: {
            0: context.tr('الكل', 'All'),
            for (var stars = 5; stars >= 1; stars--) stars: '$stars ★',
          },
          selected: _stars,
          onSelected: (value) => setState(() => _stars = value),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        if (shown.isEmpty)
          Text(
            context.tr(
              'لا توجد تقييمات بهذه النجوم.',
              'None with this rating.',
            ),
          ),
        for (final review in shown)
          AdminPanel(
            child: Row(
              children: [
                InitialsAvatar(review.reviewer),
                const SizedBox(width: ShifaSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: ShifaSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StarRating(stars: review.stars.toDouble(), size: 16),
                          Text(
                            '${review.reviewer} · ${ltr(formatDate(review.createdAt))}',
                            style: TextStyle(
                              color: ShifaColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      if (review.comment != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(review.comment!),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.tr('حذف', 'Delete'),
                  onPressed: () => _delete(review),
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: ShifaColors.error,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
