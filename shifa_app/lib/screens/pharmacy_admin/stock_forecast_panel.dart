import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../models/stock_forecast.dart';
import '../../services/admin_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/admin/admin_ui.dart';
import '../../widgets/common_widgets.dart';

Color _levelColor(String level) => switch (level) {
  'out' || 'critical' => ShifaColors.error,
  'soon' => ShifaColors.warning,
  _ => ShifaColors.textSecondary,
};

String _levelLabel(BuildContext context, StockForecastItem item) => switch (item.level) {
  'out' => context.tr('نفد', 'Out of stock'),
  'critical' => item.daysLeft == 0
      ? context.tr('ينفد اليوم', 'Runs out today')
      : context.tr('ينفد خلال ${item.daysLeft} يوم', 'Runs out in ${item.daysLeft} days'),
  'soon' => context.tr('ينفد خلال ${item.daysLeft} يوم', 'Runs out in ${item.daysLeft} days'),
  'unknown' => context.tr('عليه طلب ولا كمية مسجّلة', 'In demand, no quantity recorded'),
  _ => '',
};

String _rate(double rate) =>
    rate >= 10 ? rate.round().toString() : rate.toStringAsFixed(rate >= 1 ? 1 : 2);

/// Medicines expected to run out soon, from what patients ordered lately.
class StockForecastPanel extends StatelessWidget {
  const StockForecastPanel({super.key, this.onRestock});

  /// Opens the stock dialog for a medicine (by id), to record a new quantity.
  final void Function(String medicineId)? onRestock;

  @override
  Widget build(BuildContext context) => AdminPanel(
    title: context.tr('توقّع نفاد المخزون', 'Running-out forecast'),
    child: AsyncSection<StockForecast>(
      load: PharmacyAdminApi.stockForecast,
      builder: (context, data, _) {
        final watch = [
          for (final i in data.items)
            if (i.urgent || i.level == 'unknown') i,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr(
                'من طلبات المرضى في آخر ${data.windowDays} يومًا (آخر أسبوع له وزن أكبر)، ومن الكمية التي سجّلتها. الطلبات لا تُنقص الكمية تلقائيًا، فحدّثها بعد الجرد.',
                'From patients\' orders in the last ${data.windowDays} days (the last week counts more) and the quantity you recorded. Orders do not lower the quantity by themselves, so update it after a count.',
              ),
              style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: ShifaSpacing.sm),
            if (watch.isEmpty)
              Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded, color: ShifaColors.success),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr(
                        'لا يُتوقع نفاد أي دواء خلال أسبوعين.',
                        'Nothing is expected to run out in the next two weeks.',
                      ),
                    ),
                  ),
                ],
              )
            else
              for (final item in watch.take(8)) _Row(item: item, onRestock: onRestock),
            if (watch.length > 8)
              Text(
                context.tr('و${watch.length - 8} أدوية أخرى.', 'And ${watch.length - 8} more.'),
                style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5),
              ),
          ],
        );
      },
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.item, this.onRestock});

  final StockForecastItem item;
  final void Function(String medicineId)? onRestock;

  @override
  Widget build(BuildContext context) {
    final color = _levelColor(item.level);
    final details = [
      if (item.quantity != null) context.tr('الكمية: ${item.quantity}', 'Quantity: ${item.quantity}'),
      context.tr('الطلب: ${ltr(_rate(item.dailyRate))} يوميًا', 'Demand: ${_rate(item.dailyRate)} a day'),
      context.tr('آخر أسبوع: ${item.sold7}', 'Last week: ${item.sold7}'),
      if (item.runOutDate != null) context.tr('حتى ${ltr(item.runOutDate!)}', 'Until ${item.runOutDate}'),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(ShifaRadii.control),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      [item.name, ?item.strength].join(' '),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    StatusChip(label: _levelLabel(context, item), color: color),
                    if (item.rising)
                      StatusChip(
                        label: context.tr('الطلب يزداد', 'Demand rising'),
                        color: ShifaColors.warning,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  details.join(' · '),
                  style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12.5),
                ),
                if (item.suggestedReorder case final n? when n > 0)
                  Text(
                    context.tr('اقتراح: اطلب حوالي $n لتكفي شهرًا.', 'Suggestion: order about $n to last a month.'),
                    style: TextStyle(color: ShifaColors.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
          if (onRestock != null)
            TextButton(
              onPressed: () => onRestock!(item.medicineId),
              child: Text(context.tr('تحديث الكمية', 'Update quantity')),
            ),
        ],
      ),
    );
  }
}
