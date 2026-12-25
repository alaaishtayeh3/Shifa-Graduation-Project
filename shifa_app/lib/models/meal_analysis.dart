/// The health conditions the patient can pick on the meal assistant. The keys are what the
/// server expects.
const mealConditions = <(String, String, String)>[
  ('diabetes', 'سكري', 'Diabetes'),
  ('hypertension', 'ضغط مرتفع', 'High blood pressure'),
  ('heart', 'القلب أو الكولسترول', 'Heart or cholesterol'),
  ('kidney', 'أمراض الكلى', 'Kidney disease'),
  ('weight_loss', 'إنقاص الوزن', 'Losing weight'),
  ('pregnancy', 'حمل أو رضاعة', 'Pregnancy or breastfeeding'),
  ('celiac', 'حساسية القمح', 'Gluten intolerance'),
];

class MealDish {
  const MealDish({required this.name, this.portion});

  final String name;
  final String? portion;

  factory MealDish.fromJson(Map<String, dynamic> json) => MealDish(
    name: json['name'] as String? ?? '',
    portion: json['portion'] as String?,
  );
}

/// The model's estimate for one meal photo.
class MealAnalysis {
  const MealAnalysis({
    required this.isFood,
    required this.title,
    this.servingBasis = '',
    required this.dishes,
    required this.caloriesMin,
    required this.caloriesMax,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
    required this.benefits,
    required this.cautions,
    required this.conditionNotes,
    required this.tips,
    required this.confidence,
  });

  final bool isFood;
  final String title;

  /// What the numbers are for, in the model's words: the whole plate, or one person's serving.
  final String servingBasis;
  final List<MealDish> dishes;
  final int caloriesMin;
  final int caloriesMax;

  /// Grams.
  final int protein;
  final int carbs;
  final int fat;
  final int fiber;
  final List<String> benefits;
  final List<String> cautions;
  final List<String> conditionNotes;
  final List<String> tips;

  /// low, medium or high.
  final String confidence;

  static int _int(dynamic v) => (v as num?)?.round() ?? 0;
  static List<String> _strings(dynamic v) => v is List
      ? [
          for (final s in v)
            if (s is String && s.trim().isNotEmpty) s,
        ]
      : const [];

  factory MealAnalysis.fromJson(Map<String, dynamic> json) {
    final calories = json['calories'] as Map<String, dynamic>? ?? const {};
    final nutrients = json['nutrients'] as Map<String, dynamic>? ?? const {};
    return MealAnalysis(
      isFood: json['isFood'] == true,
      title: json['title'] as String? ?? '',
      servingBasis: json['servingBasis'] as String? ?? '',
      dishes: [
        for (final d in (json['dishes'] as List? ?? const []))
          if (d is Map<String, dynamic> &&
              (d['name'] as String? ?? '').isNotEmpty)
            MealDish.fromJson(d),
      ],
      caloriesMin: _int(calories['min']),
      caloriesMax: _int(calories['max']),
      protein: _int(nutrients['protein']),
      carbs: _int(nutrients['carbs']),
      fat: _int(nutrients['fat']),
      fiber: _int(nutrients['fiber']),
      benefits: _strings(json['benefits']),
      cautions: _strings(json['cautions']),
      conditionNotes: _strings(json['conditionNotes']),
      tips: _strings(json['tips']),
      confidence: json['confidence'] as String? ?? 'low',
    );
  }
}

/// What the server answered for one photo.
class MealReply {
  const MealReply({
    required this.analysis,
    required this.demo,
    required this.refused,
  });

  /// Null when the model refused the photo.
  final MealAnalysis? analysis;
  final bool demo;
  final bool refused;

  factory MealReply.fromJson(Map<String, dynamic> json) => MealReply(
    analysis: json['analysis'] is Map<String, dynamic>
        ? MealAnalysis.fromJson(json['analysis'] as Map<String, dynamic>)
        : null,
    demo: json['demo'] == true,
    refused: json['refused'] == true,
  );
}
