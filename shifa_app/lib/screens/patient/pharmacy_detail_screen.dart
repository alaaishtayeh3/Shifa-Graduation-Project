import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/pharmacy_profile.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// One pharmacy: contact details, opening hours, delivery zones and reviews.
class PharmacyDetailScreen extends StatelessWidget {
  const PharmacyDetailScreen({super.key, required this.pharmacyId});

  final int pharmacyId;

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('الصيدلية', 'Pharmacy'),
    selectedIndex: 2,
    child: AsyncSection<PharmacyProfile>(
      load: () => PharmaciesApi.profile(pharmacyId),
      builder: (context, pharmacy, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeading(
            title: pharmacy.name,
            subtitle: pharmacy.area,
            trailing: pharmacy.openNow == null
                ? null
                : StatusChip(
                    label: pharmacy.openNow! ? context.tr('مفتوحة الآن', 'Open now') : context.tr('مغلقة الآن', 'Closed now'),
                    color: pharmacy.openNow! ? const Color(0xFF116B4A) : const Color(0xFFB3463A),
                  ),
          ),
          _Contact(pharmacy: pharmacy),
          _Hours(pharmacy: pharmacy),
          _Zones(pharmacy: pharmacy),
          _Reviews(pharmacyId: pharmacy.id),
        ],
      ),
    ),
  );
}

String dayName(BuildContext context, int day) {
  const ar = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
  const en = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  return context.tr(ar[day % 7], en[day % 7]);
}

class _Heading extends StatelessWidget {
  const _Heading(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Icon(icon, color: shifaGreen, size: 21),
        const SizedBox(width: 8),
        Text(text, style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w800)),
      ],
    ),
  );
}

class _Contact extends StatelessWidget {
  const _Contact({required this.pharmacy});

  final PharmacyProfile pharmacy;

  Widget _line(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Icon(icon, size: 18, color: shifaMuted),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(color: shifaInk))),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(Icons.info_outline_rounded, context.tr('معلومات الصيدلية', 'About the pharmacy')),
        _line(Icons.location_on_outlined, pharmacy.address ?? context.tr('العنوان غير متوفر', 'Address not available')),
        _line(Icons.phone_outlined, pharmacy.phone ?? context.tr('رقم الهاتف غير متوفر', 'Phone not available')),
        _line(
          Icons.delivery_dining_outlined,
          pharmacy.deliveryAvailable
              ? context.tr('تقدّم خدمة التوصيل', 'Offers delivery')
              : context.tr('لا تقدّم خدمة التوصيل', 'Does not offer delivery'),
        ),
        if (pharmacy.ratingCount > 0)
          Row(
            children: [
              StarRating(stars: pharmacy.averageRating ?? 0),
              const SizedBox(width: 8),
              Text(
                '${pharmacy.averageRating?.toStringAsFixed(1)} (${pharmacy.ratingCount})',
                style: const TextStyle(color: shifaMuted),
              ),
            ],
          ),
      ],
    ),
  );
}

class _Hours extends StatelessWidget {
  const _Hours({required this.pharmacy});

  final PharmacyProfile pharmacy;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(Icons.schedule_rounded, context.tr('ساعات العمل', 'Opening hours')),
        if (pharmacy.hours.isEmpty)
          Text(
            context.tr('لم تنشر الصيدلية ساعات عملها بعد.', 'The pharmacy has not published its opening hours yet.'),
            style: const TextStyle(color: shifaMuted),
          )
        else
          for (final hours in pharmacy.hours)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(width: 110, child: Text(dayName(context, hours.day))),
                  Text(
                    hours.closed
                        ? context.tr('مغلقة', 'Closed')
                        : '${hours.opens} - ${hours.closes}',
                    style: TextStyle(
                      color: hours.closed ? const Color(0xFFB3463A) : shifaInk,
                      fontWeight: FontWeight.w600,
                    ),
                    textDirection: TextDirection.ltr,
                  ),
                ],
              ),
            ),
      ],
    ),
  );
}

class _Zones extends StatelessWidget {
  const _Zones({required this.pharmacy});

  final PharmacyProfile pharmacy;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(Icons.map_outlined, context.tr('مناطق التوصيل', 'Delivery areas')),
        if (!pharmacy.deliveryAvailable || pharmacy.deliveryZones.isEmpty)
          Text(
            context.tr('لا يوجد توصيل من هذه الصيدلية حاليًا.', 'This pharmacy does not deliver at the moment.'),
            style: const TextStyle(color: shifaMuted),
          )
        else
          for (final DeliveryZone zone in pharmacy.deliveryZones)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(child: Text(zone.area)),
                  Text(
                    context.tr('رسوم التوصيل ${shekel(zone.fee)}', 'Fee ${shekel(zone.fee)}'),
                    style: const TextStyle(color: shifaDeepGreen, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
      ],
    ),
  );
}

class _Reviews extends StatelessWidget {
  const _Reviews({required this.pharmacyId});

  final int pharmacyId;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(Icons.reviews_outlined, context.tr('التقييمات', 'Reviews')),
        AsyncSection<PharmacyReviews>(
          load: () => PharmaciesApi.reviews(pharmacyId),
          builder: (context, data, _) {
            if (data.count == 0) {
              return Text(
                context.tr('لا توجد تقييمات بعد. تظهر التقييمات بعد اكتمال الطلبات.', 'No reviews yet. Reviews appear after orders are completed.'),
                style: const TextStyle(color: shifaMuted, height: 1.5),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      data.average?.toStringAsFixed(1) ?? '',
                      style: const TextStyle(color: shifaInk, fontWeight: FontWeight.w800, fontSize: 30),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StarRating(stars: data.average ?? 0),
                        Text(
                          context.tr('${data.count} تقييم', '${data.count} review(s)'),
                          style: const TextStyle(color: shifaMuted, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (var stars = 5; stars >= 1; stars--)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        SizedBox(width: 22, child: Text('$stars')),
                        const Icon(Icons.star_rounded, size: 14, color: Color(0xFFE0A526)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: data.count == 0 ? 0 : (data.breakdown[stars] ?? 0) / data.count,
                              minHeight: 7,
                              color: const Color(0xFFE0A526),
                              backgroundColor: const Color(0xFFF1F4F2),
                            ),
                          ),
                        ),
                        SizedBox(width: 32, child: Text('${data.breakdown[stars] ?? 0}', textAlign: TextAlign.end)),
                      ],
                    ),
                  ),
                const Divider(height: 26),
                for (final review in data.reviews)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StarRating(stars: review.stars.toDouble(), size: 16),
                            const SizedBox(width: 8),
                            Text(review.reviewer, style: const TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(width: 8),
                            Text(formatDate(review.createdAt), style: const TextStyle(color: shifaMuted, fontSize: 12)),
                          ],
                        ),
                        if (review.comment != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(review.comment!, style: const TextStyle(height: 1.5)),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
