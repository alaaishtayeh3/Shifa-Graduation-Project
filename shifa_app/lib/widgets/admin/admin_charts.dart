import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../theme_tokens.dart';

/// Checked together for colour-blind readers; every part also carries a label.
const chartColors = [Color(0xFF16845B), Color(0xFF257DE0), Color(0xFFF47230)];

typedef ChartPoint = ({String label, double value, String detail});

/// The next round number at or above [value], for the top of an axis.
double niceCeiling(double value) {
  if (value <= 0) return 1;
  var scale = 1.0;
  while (scale * 10 < value) {
    scale *= 10;
  }
  // Every step halves into a readable middle grid line.
  for (final step in const [
    1.0,
    1.2,
    1.6,
    2.0,
    3.0,
    4.0,
    5.0,
    6.0,
    8.0,
    10.0,
  ]) {
    if (step * scale >= value) return step * scale;
  }
  return 10 * scale;
}

String _axisNumber(double value) => value >= 10000
    ? '${(value / 1000).round()}K'
    : value == value.roundToDouble()
    ? '${value.round()}'
    : value.toStringAsFixed(1);

/// One series over time as thin columns, with hairline grid, a tooltip on each
/// column and the same numbers as a table.
class TimeColumnChart extends StatefulWidget {
  const TimeColumnChart({
    super.key,
    required this.points,
    required this.emptyText,
    this.color = const Color(0xFF16845B),
    this.height = 180,
  });

  final List<ChartPoint> points;
  final String emptyText;
  final Color color;
  final double height;

  @override
  State<TimeColumnChart> createState() => _TimeColumnChartState();
}

class _TimeColumnChartState extends State<TimeColumnChart> {
  bool _asTable = false;

  static TextStyle get _muted =>
      TextStyle(color: ShifaColors.textSecondary, fontSize: 11);

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final peak = points.fold<double>(0, (m, p) => p.value > m ? p.value : m);
    if (peak == 0) {
      return SizedBox(
        height: widget.height,
        child: Center(child: Text(widget.emptyText, style: _muted)),
      );
    }
    final top = niceCeiling(peak);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: () => setState(() => _asTable = !_asTable),
            icon: Icon(
              _asTable ? Icons.bar_chart_rounded : Icons.table_rows_outlined,
              size: 16,
            ),
            label: Text(
              _asTable
                  ? context.tr('رسم', 'Chart')
                  : context.tr('جدول', 'Table'),
            ),
          ),
        ),
        if (_asTable)
          SizedBox(
            height: widget.height + 18,
            child: ListView(
              primary: false,
              children: [
                for (final point in points.reversed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(child: Text(point.label, style: _muted)),
                        Text(
                          point.detail,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          )
        else ...[
          SizedBox(
            height: widget.height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 40,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_axisNumber(top), style: _muted),
                      Text(_axisNumber(top / 2), style: _muted),
                      Text('0', style: _muted),
                    ],
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Divider(height: 1, color: ShifaColors.border),
                          Divider(height: 1, color: ShifaColors.border),
                          Divider(height: 1, color: ShifaColors.border),
                        ],
                      ),
                      Positioned.fill(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final point in points)
                              Expanded(
                                child: Tooltip(
                                  message: '${point.label}\n${point.detail}',
                                  waitDuration: Duration.zero,
                                  child: Container(
                                    // The whole slot answers to the pointer.
                                    color: Colors.transparent,
                                    alignment: Alignment.bottomCenter,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 1,
                                    ),
                                    child: FractionallySizedBox(
                                      heightFactor: point.value / top,
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          maxWidth: 24,
                                        ),
                                        decoration: BoxDecoration(
                                          color: widget.color,
                                          borderRadius:
                                              const BorderRadius.vertical(
                                                top: Radius.circular(4),
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 40, top: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(points.first.label, style: _muted),
                if (points.length > 4)
                  Text(points[points.length ~/ 2].label, style: _muted),
                Text(points.last.label, style: _muted),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

typedef RankItem = ({String label, double value, String display});

/// Ranked horizontal bars in one colour, each with its value at the end.
class RankBars extends StatelessWidget {
  const RankBars({super.key, required this.items, required this.emptyText});

  final List<RankItem> items;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final peak = items.fold<double>(0, (m, i) => i.value > m ? i.value : m);
    if (peak == 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: ShifaSpacing.md),
        child: Text(
          emptyText,
          style: TextStyle(color: ShifaColors.textSecondary),
        ),
      );
    }
    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    const SizedBox(width: ShifaSpacing.xs),
                    Text(
                      item.display,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: item.value / peak,
                    minHeight: 8,
                    color: chartColors.first,
                    backgroundColor: ShifaColors.primaryContainer,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One whole split into at most three named parts.
class SegmentBar extends StatelessWidget {
  const SegmentBar({super.key, required this.parts, required this.emptyText});

  final List<({String label, int value})> parts;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    assert(parts.length <= chartColors.length);
    final total = parts.fold<int>(0, (sum, p) => sum + p.value);
    if (total == 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: ShifaSpacing.md),
        child: Text(
          emptyText,
          style: TextStyle(color: ShifaColors.textSecondary),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 16,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 2,
            children: [
              for (var i = 0; i < parts.length; i++)
                if (parts[i].value > 0)
                  Expanded(
                    flex: parts[i].value,
                    child: Tooltip(
                      message: '${parts[i].label}: ${parts[i].value}',
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: chartColors[i],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        for (var i = 0; i < parts.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: chartColors[i],
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: ShifaSpacing.xs),
                Expanded(
                  child: Text(
                    parts[i].label,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                Text(
                  '${parts[i].value} · ${(parts[i].value * 100 / total).round()}%',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
