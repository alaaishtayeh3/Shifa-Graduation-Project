import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/donation_record.dart';
import '../../models/json_helpers.dart';
import '../../services/admin_api.dart';
import '../../services/csv_export.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/admin_widgets.dart';

/// The donation review queue, with an export of every donation.
class AdminDonationsPage extends StatelessWidget {
  const AdminDonationsPage({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AdminPageHeader(
        title: context.tr('التبرعات بالأدوية', 'Medicine donations'),
        subtitle: context.tr(
          'راجع ما يعرضه المتبرعون. الأقدم أولًا حتى لا يُنسى شيء.',
          'Review what donors offer. Oldest first, so nothing is forgotten.',
        ),
        actions: [
          OutlinedButton.icon(
            icon: const Icon(Icons.download_outlined, size: 18),
            label: Text(context.tr('تصدير CSV', 'Export CSV')),
            onPressed: () {
              // Read the labels now; the download happens after a wait.
              final headers = [
                'ID',
                context.tr('الدواء', 'Medicine'),
                context.tr('التركيز', 'Strength'),
                context.tr('الكمية', 'Quantity'),
                context.tr('انتهاء الصلاحية', 'Expiry'),
                context.tr('المنطقة', 'Area'),
                context.tr('المتبرع', 'Donor'),
                context.tr('الحالة', 'Status'),
              ];
              final labels = {
                for (final status in const [
                  'pending_review',
                  'under_review',
                  'preliminarily_accepted',
                  'rejected',
                ])
                  status: donationStatusLabel(context, status),
              };
              saveCsv(
                context,
                'shifa-donations-${apiDate(DateTime.now())}.csv',
                () async => CsvExport.build(headers, [
                  for (final d in await DonationReviewApi.queue())
                    [
                      d.id,
                      d.medicineName,
                      d.strength,
                      d.quantity,
                      d.expiryDate,
                      d.approximateArea,
                      d.donorName,
                      labels[d.status] ?? d.status,
                    ],
                ]),
              );
            },
          ),
        ],
      ),
      const DonationReviewView(showHeading: false),
    ],
  );
}
