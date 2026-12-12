import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class FamilyPlan {
  FamilyPlan({
    required this.medicineName,
    required this.time,
    this.instructions = '',
    required this.source,
  });

  factory FamilyPlan.fromJson(Map<String, dynamic> json) => FamilyPlan(
    medicineName: json['medicineName'] as String,
    time: json['time'] as String,
    instructions: json['instructions'] as String? ?? '',
    source: json['source'] as String? ?? '',
  );

  final String medicineName;
  final String time;
  final String instructions;
  final String source;

  Map<String, dynamic> toJson() => {
    'medicineName': medicineName,
    'time': time,
    'instructions': instructions,
    'source': source,
  };
}

/// "This medicine was taken", as recorded by the user.
class FamilyDose {
  const FamilyDose({required this.medicineName, required this.takenAt});

  factory FamilyDose.fromJson(Map<String, dynamic> json) => FamilyDose(
    medicineName: json['medicineName'] as String,
    takenAt: DateTime.parse(json['takenAt'] as String),
  );

  final String medicineName;
  final DateTime takenAt;

  Map<String, dynamic> toJson() => {
    'medicineName': medicineName,
    'takenAt': takenAt.toIso8601String(),
  };
}

class FamilyMember {
  FamilyMember({
    required this.name,
    this.relationship = '',
    List<FamilyPlan>? plans,
    List<FamilyDose>? doses,
  }) : plans = plans ?? [],
       doses = doses ?? [];

  factory FamilyMember.fromJson(Map<String, dynamic> json) => FamilyMember(
    name: json['name'] as String,
    relationship: json['relationship'] as String? ?? '',
    plans: [
      for (final p in json['plans'] as List? ?? const [])
        FamilyPlan.fromJson(p as Map<String, dynamic>),
    ],
    doses: [
      for (final d in json['doses'] as List? ?? const [])
        FamilyDose.fromJson(d as Map<String, dynamic>),
    ],
  );

  final String name;
  final String relationship;
  final List<FamilyPlan> plans;

  /// Newest first.
  final List<FamilyDose> doses;

  Map<String, dynamic> toJson() => {
    'name': name,
    'relationship': relationship,
    'plans': [for (final p in plans) p.toJson()],
    'doses': [for (final d in doses.take(50)) d.toJson()],
  };
}

/// The family organizer's data, kept on this device only and separately for
/// each account that signs in on it.
class FamilyStore {
  FamilyStore._();

  static String _key(String owner) => 'shifa.family.$owner';

  static Future<List<FamilyMember>> load(String owner) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(owner));
      if (raw == null) return [];
      return [
        for (final m in jsonDecode(raw) as List)
          FamilyMember.fromJson(m as Map<String, dynamic>),
      ];
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(String owner, List<FamilyMember> members) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key(owner),
        jsonEncode([for (final m in members) m.toJson()]),
      );
    } catch (_) {
      // The data stays on screen for this run.
    }
  }
}
