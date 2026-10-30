import 'json_helpers.dart';

/// A text in both languages, as the server sends it.
class Bilingual {
  const Bilingual({required this.ar, required this.en});

  factory Bilingual.fromJson(Object? json) => json is Map<String, dynamic>
      ? Bilingual(ar: asString(json['ar']), en: asString(json['en']))
      : const Bilingual(ar: '', en: '');

  final String ar;
  final String en;

  String pick(bool arabic) => arabic ? ar : en;
}

class LabelSection {
  const LabelSection({
    required this.key,
    required this.title,
    required this.text,
    required this.truncated,
  });

  factory LabelSection.fromJson(Map<String, dynamic> json) => LabelSection(
    key: asString(json['key']),
    title: Bilingual.fromJson(json['title']),
    text: asString(json['text']),
    truncated: json['truncated'] == true,
  );

  final String key;
  final Bilingual title;

  /// Quoted word for word from the FDA label (in English).
  final String text;
  final bool truncated;
}

class TopicInfo {
  const TopicInfo({required this.key, required this.title});

  factory TopicInfo.fromJson(Map<String, dynamic> json) =>
      TopicInfo(key: asString(json['key']), title: Bilingual.fromJson(json['title']));

  final String key;
  final Bilingual title;
}

/// The assistant's answer: quotes from an official FDA drug label, with the source.
class AssistantAnswer {
  const AssistantAnswer({
    required this.medicineName,
    required this.searchedAs,
    this.labelTitle,
    this.labelEffectiveDate,
    required this.disclaimer,
    required this.availableTopics,
    required this.sections,
    this.question,
    this.notInLabel = const [],
    this.message,
    this.caution,
  });

  factory AssistantAnswer.fromJson(Map<String, dynamic> json) {
    final medicine = json['medicine'] is Map<String, dynamic>
        ? json['medicine'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final source = json['source'] is Map<String, dynamic>
        ? json['source'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return AssistantAnswer(
      medicineName: asString(medicine['name']),
      searchedAs: asString(medicine['searchedAs']),
      labelTitle: asStringOrNull(source['labelTitle']),
      labelEffectiveDate: asStringOrNull(source['labelEffectiveDate']),
      disclaimer: Bilingual.fromJson(json['disclaimer']),
      availableTopics: asMapList(json['availableTopics']).map(TopicInfo.fromJson).toList(),
      sections: asMapList(json['sections']).map(LabelSection.fromJson).toList(),
      question: asStringOrNull(json['question']),
      notInLabel: asMapList(json['notInLabel']).map(TopicInfo.fromJson).toList(),
      message: json['message'] is Map ? Bilingual.fromJson(json['message']) : null,
      caution: json['caution'] is Map ? Bilingual.fromJson(json['caution']) : null,
    );
  }

  final String medicineName;
  final String searchedAs;
  final String? labelTitle;

  /// FDA's date as `YYYYMMDD`.
  final String? labelEffectiveDate;
  final Bilingual disclaimer;
  final List<TopicInfo> availableTopics;
  final List<LabelSection> sections;
  final String? question;
  final List<TopicInfo> notInLabel;

  /// Said when no section could be shown (the topic is missing, or the question is unclear).
  final Bilingual? message;

  /// Said when the question sounds personal.
  final Bilingual? caution;

  String? get labelDate {
    final d = labelEffectiveDate;
    if (d == null || d.length != 8) return d;
    return '${d.substring(0, 4)}-${d.substring(4, 6)}-${d.substring(6)}';
  }
}
