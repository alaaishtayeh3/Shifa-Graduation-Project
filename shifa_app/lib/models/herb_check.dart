import 'json_helpers.dart';

/// A herb or food the check knows by name.
class HerbInfo {
  const HerbInfo({required this.id, required this.arabic, required this.english});

  factory HerbInfo.fromJson(Map<String, dynamic> json) => HerbInfo(
    id: asString(json['id']),
    arabic: asString(json['ar']),
    english: asString(json['en']),
  );

  final String id;
  final String arabic;
  final String english;
}

/// One sentence of the official label, and the section it is in.
class LabelMention {
  const LabelMention({required this.section, required this.text});

  factory LabelMention.fromJson(Map<String, dynamic> json) =>
      LabelMention(section: asString(json['section']), text: asString(json['text']));

  final String section;
  final String text;
}

class HerbResult {
  const HerbResult({required this.herb, required this.mentions});

  factory HerbResult.fromJson(Map<String, dynamic> json) => HerbResult(
    herb: HerbInfo.fromJson(json['herb'] is Map<String, dynamic> ? json['herb'] : const {}),
    mentions: _mentions(json['mentions']),
  );

  final HerbInfo herb;
  final List<LabelMention> mentions;

  bool get mentioned => mentions.isNotEmpty;
}

List<LabelMention> _mentions(Object? value) => [
  for (final item in (value is List ? value : const []))
    if (item is Map<String, dynamic>) LabelMention.fromJson(item),
];

/// What a medicine's official label says about the herbs asked for.
class HerbCheck {
  const HerbCheck({
    required this.medicineName,
    required this.searchedAs,
    required this.searchedSections,
    required this.results,
    required this.general,
    this.explanation,
    this.explanationNote,
  });

  factory HerbCheck.fromJson(Map<String, dynamic> json) {
    final medicine = json['medicine'] is Map<String, dynamic> ? json['medicine'] as Map<String, dynamic> : const <String, dynamic>{};
    return HerbCheck(
      medicineName: asString(medicine['name']),
      searchedAs: asString(medicine['searchedAs']),
      searchedSections: [
        for (final s in (json['searchedSections'] as List? ?? const [])) '$s',
      ],
      results: [
        for (final item in (json['results'] as List? ?? const []))
          if (item is Map<String, dynamic>) HerbResult.fromJson(item),
      ],
      general: _mentions(json['general']),
      explanation: json['explanation'] is String ? json['explanation'] as String : null,
      explanationNote: json['explanationNote'] is String ? json['explanationNote'] as String : null,
    );
  }

  final String medicineName;
  final String searchedAs;
  final List<String> searchedSections;
  final List<HerbResult> results;

  /// Sentences about herbal products or supplements in general.
  final List<LabelMention> general;

  /// The AI assistant's plain-words version of the found sentences, when asked for.
  final String? explanation;
  final String? explanationNote;
}
