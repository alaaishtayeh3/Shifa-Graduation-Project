import 'package:flutter/material.dart';

import '../../l10n/app_locale.dart';
import '../../models/road_checkpoint.dart';
import '../../services/patient_api.dart';
import '../../theme_tokens.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/navigation/patient_shell.dart';

/// The latest checkpoint updates from the "رايح وين؟" app, by city, with a search box.
class CheckpointsScreen extends StatefulWidget {
  const CheckpointsScreen({super.key, this.load = RoadsApi.checkpoints});

  /// Tests pass a fake instead of the server.
  final Future<CheckpointBoard> Function() load;

  @override
  State<CheckpointsScreen> createState() => _CheckpointsScreenState();
}

class _CheckpointsScreenState extends State<CheckpointsScreen> {
  int _version = 0;
  String _query = '';
  String? _city;

  @override
  Widget build(BuildContext context) => PatientShell(
    title: context.tr('حالة الحواجز', 'Checkpoints'),
    selectedIndex: 18,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          title: context.tr('حالة الحواجز', 'Checkpoints'),
          subtitle: context.tr(
            'آخر التحديثات عن الحواجز من تطبيق رايح وين؟. تأكد دائمًا قبل أن تتحرك.',
            'The latest checkpoint updates from the Aween Rayeh app. Always double-check before you travel.',
          ),
          trailing: IconButton.outlined(
            tooltip: context.tr('تحديث', 'Refresh'),
            onPressed: () => setState(() => _version++),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ),
        AsyncSection<CheckpointBoard>(
          key: ValueKey(_version),
          load: widget.load,
          builder: (context, board, _) => _board(context, board),
        ),
      ],
    ),
  );

  Widget _board(BuildContext context, CheckpointBoard board) {
    if (!board.configured) {
      return EmptyState(
        icon: Icons.traffic_outlined,
        title: context.tr(
          'تحديثات الحواجز غير مفعّلة بعد',
          'Checkpoint updates are not switched on yet',
        ),
        message: context.tr(
          'لم يُربط الخادم بخدمة رايح وين؟ بعد.',
          'The server is not connected to the Aween Rayeh service yet.',
        ),
      );
    }

    final query = _query.trim();
    final shown = board.checkpoints.where((c) {
      if (_city != null && c.city != _city) return false;
      if (query.isEmpty) return true;
      return c.name.contains(query) || (c.city ?? '').contains(query);
    }).toList();

    final groups = <String, List<RoadCheckpoint>>{};
    for (final c in shown) {
      groups
          .putIfAbsent(c.city ?? context.tr('بدون مدينة', 'No city'), () => [])
          .add(c);
    }

    final secondary = TextStyle(color: shifaMuted, fontSize: 12.5, height: 1.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (board.stale)
          _Banner(
            icon: Icons.cloud_off_outlined,
            color: ShifaColors.warning,
            text: context.tr(
              'تعذّر تحديث البيانات الآن، وهذه آخر نسخة وصلت (${checkpointTime(board.fetchedAt)}).',
              'Could not refresh right now; this is the last copy received (${checkpointTime(board.fetchedAt)}).',
            ),
          ),
        if (!board.anyStatus && board.checkpoints.isNotEmpty)
          _Banner(
            icon: Icons.info_outline_rounded,
            color: shifaGreen,
            text: context.tr(
              'البيانات المتاحة حاليًا تبيّن متى تغيّرت حالة كل اتجاه، وليس الحالة نفسها. افتح تطبيق رايح وين؟ لمعرفة الحالة.',
              'The data available now shows when each direction last changed, not the status itself. Open the Aween Rayeh app for the status.',
            ),
          ),
        TextField(
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: context.tr(
              'ابحث باسم الحاجز أو المدينة',
              'Search by checkpoint or city',
            ),
          ),
        ),
        const SizedBox(height: ShifaSpacing.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: ShifaSpacing.xs),
                child: ChoiceChip(
                  label: Text(context.tr('كل المدن', 'All cities')),
                  selected: _city == null,
                  onSelected: (_) => setState(() => _city = null),
                ),
              ),
              for (final city in board.cities)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    end: ShifaSpacing.xs,
                  ),
                  child: ChoiceChip(
                    label: Text(city),
                    selected: _city == city,
                    onSelected: (_) => setState(() => _city = city),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: ShifaSpacing.sm),
        if (shown.isEmpty)
          EmptyState(
            icon: Icons.traffic_outlined,
            title: board.checkpoints.isEmpty
                ? context.tr(
                    'لا توجد حواجز في البيانات الآن',
                    'No checkpoints in the data right now',
                  )
                : context.tr(
                    'لا يوجد حاجز بهذا الاسم',
                    'No checkpoint matches',
                  ),
          )
        else
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(
                top: ShifaSpacing.xs,
                bottom: ShifaSpacing.xs,
              ),
              child: Text(
                entry.key,
                style: TextStyle(
                  color: shifaDeepGreen,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            CardGrid(
              minWidth: 300,
              children: [
                for (final c in entry.value) _CheckpointCard(checkpoint: c),
              ],
            ),
          ],
        const SizedBox(height: ShifaSpacing.xs),
        Text(
          context.tr(
            'المصدر: ${board.sourceArabic}${board.generatedAt == null ? '' : ' · آخر تحديث من المصدر ${checkpointTime(board.generatedAt)}'}',
            'Source: ${board.sourceEnglish}${board.generatedAt == null ? '' : ' · last updated by the source ${checkpointTime(board.generatedAt)}'}',
          ),
          style: secondary,
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.text});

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

Color _stateColor(CheckpointState? state) => switch (state) {
  CheckpointState.open => ShifaColors.success,
  CheckpointState.congested => ShifaColors.warning,
  CheckpointState.closed => ShifaColors.error,
  _ => shifaMuted,
};

class _CheckpointCard extends StatelessWidget {
  const _CheckpointCard({required this.checkpoint});

  final RoadCheckpoint checkpoint;

  @override
  Widget build(BuildContext context) => SectionCard(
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
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.traffic_outlined, color: shifaGreen, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                checkpoint.name,
                style: TextStyle(
                  color: shifaInk,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _DirectionRow(
          label: context.tr('الدخول', 'Entering'),
          status: checkpoint.entering,
        ),
        const SizedBox(height: 6),
        _DirectionRow(
          label: context.tr('الخروج', 'Leaving'),
          status: checkpoint.leaving,
        ),
      ],
    ),
  );
}

class _DirectionRow extends StatelessWidget {
  const _DirectionRow({required this.label, required this.status});

  final String label;
  final DirectionStatus status;

  @override
  Widget build(BuildContext context) {
    final time = checkpointTime(status.updatedAt);
    return Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(
            label,
            style: TextStyle(
              color: shifaMuted,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (status.hasStatus) ...[
          StatusChip(
            label: status.text ?? '',
            color: _stateColor(status.state),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            time.isEmpty
                ? context.tr('لا يوجد تحديث', 'No update')
                : context.tr('آخر تغيير $time', 'Changed $time'),
            style: TextStyle(color: shifaInk, fontSize: 12.5),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
