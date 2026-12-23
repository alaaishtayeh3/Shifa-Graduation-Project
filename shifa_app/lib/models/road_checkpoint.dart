import 'json_helpers.dart';

/// What a checkpoint status says, when the source gives one.
enum CheckpointState { open, congested, closed, unknown }

/// One direction (entering or leaving) of a checkpoint.
class DirectionStatus {
  const DirectionStatus({this.state, this.text, this.updatedAt});

  /// Null when the source gave no status for this direction.
  final CheckpointState? state;

  /// The status as the source wrote it, for example "سالك".
  final String? text;

  /// When this direction's status last changed, as the source wrote it.
  final String? updatedAt;

  bool get hasStatus => state != null;

  factory DirectionStatus.fromJson(Object? json) {
    final map = json is Map<String, dynamic> ? json : const <String, dynamic>{};
    final status = map['status'];
    final statusMap = status is Map<String, dynamic> ? status : null;
    return DirectionStatus(
      state: statusMap == null
          ? null
          : switch (statusMap['state']) {
              'open' => CheckpointState.open,
              'congested' => CheckpointState.congested,
              'closed' => CheckpointState.closed,
              _ => CheckpointState.unknown,
            },
      text: statusMap?['text'] as String?,
      updatedAt: map['updatedAt'] as String?,
    );
  }
}

class RoadCheckpoint {
  const RoadCheckpoint({
    required this.id,
    required this.name,
    this.city,
    this.entering = const DirectionStatus(),
    this.leaving = const DirectionStatus(),
  });

  final String id;
  final String name;
  final String? city;
  final DirectionStatus entering;
  final DirectionStatus leaving;

  factory RoadCheckpoint.fromJson(Map<String, dynamic> json) => RoadCheckpoint(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    city: json['city'] as String?,
    entering: DirectionStatus.fromJson(json['entering']),
    leaving: DirectionStatus.fromJson(json['leaving']),
  );
}

/// Everything the checkpoints page shows, as the server sent it.
class CheckpointBoard {
  const CheckpointBoard({
    required this.configured,
    required this.stale,
    required this.checkpoints,
    this.sourceArabic = 'تطبيق رايح وين؟',
    this.sourceEnglish = 'Aween Rayeh',
    this.generatedAt,
    this.fetchedAt,
  });

  /// False when the server has no key for the source yet.
  final bool configured;

  /// The source could not be reached, so this is the last copy that arrived.
  final bool stale;
  final List<RoadCheckpoint> checkpoints;
  final String sourceArabic;
  final String sourceEnglish;
  final String? generatedAt;
  final String? fetchedAt;

  /// The cities in the order they first appear.
  List<String> get cities => [
    ...{
      for (final c in checkpoints)
        if (c.city != null && c.city!.isNotEmpty) c.city!,
    },
  ];

  bool get anyStatus =>
      checkpoints.any((c) => c.entering.hasStatus || c.leaving.hasStatus);

  factory CheckpointBoard.fromJson(Map<String, dynamic> json) {
    final source = json['source'];
    final name = source is Map<String, dynamic> ? source['name'] : null;
    return CheckpointBoard(
      configured: json['configured'] == true,
      stale: json['stale'] == true,
      checkpoints: [
        for (final row in asMapList(json['checkpoints'] ?? const []))
          RoadCheckpoint.fromJson(row),
      ].where((c) => c.id.isNotEmpty && c.name.isNotEmpty).toList(),
      sourceArabic:
          (name is Map ? name['ar'] as String? : null) ?? 'تطبيق رايح وين؟',
      sourceEnglish:
          (name is Map ? name['en'] as String? : null) ?? 'Aween Rayeh',
      generatedAt: json['generatedAt'] as String?,
      fetchedAt: json['fetchedAt'] as String?,
    );
  }
}

/// A source time ("2026-08-16T18:28:32", or with "Z") as "2026-08-16 18:28". Times with a
/// zone are shown in the device's time; times without one are shown as written.
String checkpointTime(String? value) {
  if (value == null || value.isEmpty) return '';
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return ltr(value);
  final local = parsed.isUtc ? parsed.toLocal() : parsed;
  String two(int n) => n.toString().padLeft(2, '0');
  return ltr(
    '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}',
  );
}
