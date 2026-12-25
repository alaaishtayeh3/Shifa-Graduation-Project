import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/json_helpers.dart';
import '../../services/csv_export.dart';
import '../../theme_tokens.dart';
import '../common_widgets.dart';

/// Lets "الأمل" be found by typing "الامل", whatever the letter case.
String searchKey(String text) => text
    .toLowerCase()
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .trim();

/// The title of an admin section with its buttons.
class AdminPageHeader extends StatelessWidget {
  const AdminPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ShifaSpacing.lg),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: ShifaSpacing.md,
      runSpacing: ShifaSpacing.sm,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: ShifaColors.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: TextStyle(
                  color: ShifaColors.textSecondary,
                  fontSize: 13,
                ),
              ),
          ],
        ),
        if (actions.isNotEmpty)
          Wrap(
            spacing: ShifaSpacing.xs,
            runSpacing: ShifaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
      ],
    ),
  );
}

BoxDecoration get _cardDecoration => BoxDecoration(
  color: ShifaColors.surface,
  borderRadius: const BorderRadius.all(Radius.circular(14)),
  border: Border.all(color: ShifaColors.border),
);

/// A titled white block.
class AdminPanel extends StatelessWidget {
  const AdminPanel({
    super.key,
    this.title,
    this.actions = const [],
    required this.child,
    this.padding = const EdgeInsets.all(ShifaSpacing.md),
  });

  final String? title;
  final List<Widget> actions;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: ShifaSpacing.md),
    decoration: _cardDecoration,
    // Rows inside paint their ink on this, not on the page behind the card.
    child: Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: ShifaSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title!,
                        style: TextStyle(
                          color: ShifaColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
            child,
          ],
        ),
      ),
    ),
  );
}

/// Cards side by side where there is room, stacked where there is not.
class AdminColumns extends StatelessWidget {
  const AdminColumns({
    super.key,
    required this.children,
    this.flex,
    this.breakpoint = 860,
  });

  final List<Widget> children;
  final List<int>? flex;
  final double breakpoint;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < breakpoint) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: ShifaSpacing.md),
            Expanded(flex: flex?[i] ?? 1, child: children[i]),
          ],
        ],
      );
    },
  );
}

/// Equal tiles, as many per line as fit.
class AdminTileGrid extends StatelessWidget {
  const AdminTileGrid({
    super.key,
    required this.children,
    // Narrow enough to put two tiles side by side on a phone.
    this.minWidth = 165,
  });

  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: ShifaSpacing.md),
    child: LayoutBuilder(
      builder: (context, constraints) {
        const gap = ShifaSpacing.sm;
        var columns = ((constraints.maxWidth + gap) / (minWidth + gap)).floor();
        columns = columns.clamp(1, children.length);
        // Avoid a last row with only one or two tiles left on their own.
        while (columns > 2) {
          final left = children.length % columns;
          if (left == 0 || left >= columns - 1) break;
          columns--;
        }
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (i, child) in children.indexed)
              SizedBox(
                // On a phone, a tile left alone takes the whole line.
                width:
                    columns == 2 &&
                        children.length.isOdd &&
                        i == children.length - 1
                    ? constraints.maxWidth
                    : width,
                child: child,
              ),
          ],
        );
      },
    ),
  );
}

/// Keeps a name with Latin letters ("فيتامين C") from reordering the text
/// that follows it.
String isolated(String text) =>
    RegExp('[A-Za-z]').hasMatch(text) ? '\u2068$text\u2069' : text;

/// Keeps phone numbers and signed percentages in order inside Arabic text.
String leftToRight(String text) => '\u2066$text\u2069';

/// One number: label, value, and how it moved against the previous period.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color = ShifaColors.primary,
    this.change,
    this.upIsGood = true,
    this.hint,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  /// The change against the previous period, as a fraction (0.2 is +20%).
  final double? change;
  final bool upIsGood;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final moved = change;
    final good = moved == null || moved == 0 || (moved > 0) == upIsGood;
    return Material(
      color: ShifaColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: ShifaColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 17, color: color),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ShifaColors.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: ShifaSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      color: ShifaColors.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  if (moved != null)
                    Pill(
                      label: leftToRight(
                        '${moved > 0 ? '+' : ''}${(moved * 100).round()}%',
                      ),
                      icon: moved > 0
                          ? Icons.arrow_upward_rounded
                          : moved < 0
                          ? Icons.arrow_downward_rounded
                          : Icons.remove_rounded,
                      color: good ? ShifaColors.success : ShifaColors.error,
                    ),
                ],
              ),
              if (hint != null)
                Text(
                  hint!,
                  style: TextStyle(
                    color: ShifaColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(ShifaRadii.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.name, {super.key, this.color});

  final String name;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? ShifaColors.primaryDark;
    return CircleAvatar(
      radius: 17,
      backgroundColor: tone.withValues(alpha: 0.1),
      child: Text(
        name.trim().characters.take(1).toString().toUpperCase(),
        style: TextStyle(color: tone, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// A choice between a few filters, one line of chips.
class FilterChips<T> extends StatelessWidget {
  const FilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: ShifaSpacing.xs,
    runSpacing: ShifaSpacing.xs,
    children: [
      for (final MapEntry(:key, :value) in options.entries)
        ChoiceChip(
          label: Text(value),
          selected: key == selected,
          selectedColor: ShifaColors.selectedSurface,
          onSelected: (_) => onSelected(key),
        ),
    ],
  );
}

/// A search box that matches the rest of the admin pages.
class AdminSearchField extends StatelessWidget {
  const AdminSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: (_) => onChanged(),
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search_rounded),
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: ShifaColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: ShifaColors.border),
      ),
    ),
  );
}

class AdminColumn<T> {
  const AdminColumn(
    this.label, {
    required this.cell,
    this.flex = 2,
    this.sortBy,
  });

  final String label;
  final Widget Function(BuildContext context, T row) cell;
  final int flex;

  /// Makes the column header sort by this value.
  final Comparable<Object> Function(T row)? sortBy;
}

/// A sortable, paged table. On narrow screens each row becomes a card made of
/// the same cells.
class AdminTable<T> extends StatefulWidget {
  const AdminTable({
    super.key,
    required this.columns,
    required this.rows,
    this.onTap,
    this.pageSize = 10,
  });

  final List<AdminColumn<T>> columns;
  final List<T> rows;
  final ValueChanged<T>? onTap;
  final int pageSize;

  @override
  State<AdminTable<T>> createState() => _AdminTableState<T>();
}

class _AdminTableState<T> extends State<AdminTable<T>> {
  int? _sortColumn;
  bool _ascending = true;
  int _page = 0;
  late int _pageSize = widget.pageSize;

  void _sort(int column) => setState(() {
    if (_sortColumn == column) {
      _ascending = !_ascending;
    } else {
      _sortColumn = column;
      _ascending = true;
    }
    _page = 0;
  });

  @override
  Widget build(BuildContext context) {
    final rows = [...widget.rows];
    if (_sortColumn case final column?) {
      final value = widget.columns[column].sortBy!;
      rows.sort(
        (a, b) => _ascending
            ? Comparable.compare(value(a), value(b))
            : Comparable.compare(value(b), value(a)),
      );
    }
    final pages = rows.isEmpty ? 1 : ((rows.length - 1) ~/ _pageSize) + 1;
    final page = _page.clamp(0, pages - 1);
    final from = page * _pageSize;
    final shown = rows.skip(from).take(_pageSize).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: ShifaSpacing.md),
      decoration: _cardDecoration,
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 720;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide) _header(),
                for (var i = 0; i < shown.length; i++) ...[
                  if (wide || i > 0)
                    Divider(height: 1, color: ShifaColors.border),
                  InkWell(
                    onTap: widget.onTap == null
                        ? null
                        : () => widget.onTap!(shown[i]),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ShifaSpacing.md,
                        vertical: 10,
                      ),
                      child: wide
                          ? _wideRow(context, shown[i])
                          : _card(context, shown[i]),
                    ),
                  ),
                ],
                Divider(height: 1, color: ShifaColors.border),
                _footer(context, from, shown.length, rows.length, page, pages),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: ShifaSpacing.md,
      vertical: 10,
    ),
    child: Row(
      children: [
        for (var i = 0; i < widget.columns.length; i++)
          Expanded(
            flex: widget.columns[i].flex,
            child: InkWell(
              onTap: widget.columns[i].sortBy == null ? null : () => _sort(i),
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      widget.columns[i].label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ShifaColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (widget.columns[i].sortBy != null)
                    Icon(
                      _sortColumn != i
                          ? Icons.unfold_more_rounded
                          : _ascending
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      size: 14,
                      color: ShifaColors.textSecondary,
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _wideRow(BuildContext context, T row) => Row(
    children: [
      for (final column in widget.columns)
        Expanded(
          flex: column.flex,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: ShifaSpacing.xs),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: column.cell(context, row),
            ),
          ),
        ),
    ],
  );

  Widget _card(BuildContext context, T row) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      widget.columns.first.cell(context, row),
      for (final column in widget.columns.skip(1))
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              if (column.label.isNotEmpty)
                SizedBox(
                  width: 96,
                  child: Text(
                    column.label,
                    style: TextStyle(
                      color: ShifaColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: column.cell(context, row),
                ),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _footer(
    BuildContext context,
    int from,
    int count,
    int total,
    int page,
    int pages,
  ) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: ShifaSpacing.sm),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          context.tr(
            '${total == 0 ? 0 : from + 1}–${from + count} من $total',
            '${total == 0 ? 0 : from + 1}–${from + count} of $total',
          ),
          style: TextStyle(color: ShifaColors.textSecondary, fontSize: 12),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButton<int>(
              value: _pageSize,
              underline: const SizedBox.shrink(),
              borderRadius: BorderRadius.circular(12),
              // A dropdown replaces the inherited text style, so it starts
              // from the theme's to keep the app's font.
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: ShifaColors.textSecondary, fontSize: 12),
              items: [
                for (final size in {10, 25, 50, widget.pageSize})
                  DropdownMenuItem(
                    value: size,
                    child: Text(context.tr('$size صفوف', '$size rows')),
                  ),
              ],
              onChanged: (size) => setState(() {
                _pageSize = size!;
                _page = 0;
              }),
            ),
            IconButton(
              tooltip: context.tr('الصفحة السابقة', 'Previous page'),
              onPressed: page == 0
                  ? null
                  : () => setState(() => _page = page - 1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Text('${page + 1} / $pages', style: const TextStyle(fontSize: 12)),
            IconButton(
              tooltip: context.tr('الصفحة التالية', 'Next page'),
              onPressed: page >= pages - 1
                  ? null
                  : () => setState(() => _page = page + 1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Saves what a table shows as a spreadsheet and says how it went.
class ExportButton extends StatelessWidget {
  const ExportButton({
    super.key,
    required this.fileName,
    required this.headers,
    required this.rows,
  });

  /// Without the date and extension.
  final String fileName;
  final List<String> headers;

  /// Built when pressed.
  final List<List<Object?>> Function() rows;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    icon: const Icon(Icons.download_outlined, size: 18),
    label: Text(context.tr('تصدير CSV', 'Export CSV')),
    onPressed: () => saveCsv(
      context,
      '$fileName-${apiDate(DateTime.now())}.csv',
      () async => CsvExport.build(headers, rows()),
    ),
  );
}

Future<void> saveCsv(
  BuildContext context,
  String fileName,
  Future<dynamic> Function() bytes,
) async {
  try {
    final saved = await CsvExport.save(fileName, await bytes());
    if (saved && context.mounted) {
      showMessage(
        context,
        context.tr('تم تجهيز ملف CSV.', 'The CSV file is ready.'),
      );
    }
  } catch (error) {
    if (context.mounted) showError(context, error);
  }
}

/// A button for something the server cannot do yet: it says so when pressed.
void explainNotConnected(BuildContext context, String what) => showDialog<void>(
  context: context,
  builder: (dialog) => AlertDialog(
    icon: Icon(Icons.construction_rounded, color: ShifaColors.warning),
    title: Text(what),
    content: Text(
      context.tr(
        'الواجهة جاهزة، لكن الخادم لا يدعم هذا بعد، فلم يتغيّر شيء.',
        'The screen is ready, but the server does not support this yet, so nothing was changed.',
      ),
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.of(dialog).pop(),
        child: Text(context.tr('حسنًا', 'OK')),
      ),
    ],
  ),
);

/// A label and its value on one line, for detail dialogs.
class DetailRow extends StatelessWidget {
  const DetailRow(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: TextStyle(color: ShifaColors.textSecondary),
          ),
        ),
        Expanded(
          child: SelectableText(
            value.isEmpty ? '—' : value,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
