import 'package:flutter/material.dart';

import '../theme_tokens.dart';

/// A small coloured tile with an icon picked from a medicine's category.
///
/// Categories are free text typed by staff, so it matches on common Arabic and
/// English words and falls back to a plain pill icon for anything else.
class CategoryThumb extends StatelessWidget {
  const CategoryThumb({super.key, required this.category, this.size = 48});

  final String category;
  final double size;

  static const _kinds = <(List<String>, IconData, int)>[
    (['مسكن', 'pain', 'analges', 'حمى', 'fever'], Icons.healing_rounded, 0),
    (['فيتامين', 'vitamin', 'مكمل', 'supplement', 'معادن'], Icons.eco_rounded, 1),
    (['مضاد حيوي', 'مضادات حيوية', 'antibiotic', 'infect'], Icons.science_rounded, 2),
    (['سعال', 'برد', 'cough', 'cold', 'allerg', 'حساسية'], Icons.air_rounded, 3),
    (['سكر', 'diabet', 'insulin', 'أنسولين'], Icons.water_drop_rounded, 2),
    (['ضغط', 'قلب', 'heart', 'pressure', 'cardio'], Icons.favorite_rounded, 4),
    (['معدة', 'هضم', 'stomach', 'gastr', 'acid'], Icons.local_fire_department_rounded, 0),
    (['جلد', 'skin', 'derm', 'كريم', 'cream'], Icons.spa_rounded, 1),
    (['عين', 'eye', 'قطرة', 'drop'], Icons.visibility_rounded, 3),
    (['طفل', 'child', 'baby', 'pediat'], Icons.child_care_rounded, 3),
  ];

  /// The colour pairs (foreground, background) the tiles rotate through.
  static List<(Color, Color)> get _tones => [
    (ShifaColors.primary, ShifaColors.primaryContainer),
    (ShifaColors.warning, ShifaColors.warningContainer),
    (ShifaColors.info, ShifaColors.infoContainer),
    (ShifaColors.primaryDark, ShifaColors.successContainer),
    (ShifaColors.error, ShifaColors.errorContainer),
  ];

  @override
  Widget build(BuildContext context) {
    final text = category.toLowerCase();
    var icon = Icons.medication_rounded;
    var tone = 0;
    for (final (words, kindIcon, kindTone) in _kinds) {
      if (words.any(text.contains)) {
        icon = kindIcon;
        tone = kindTone;
        break;
      }
    }
    final (foreground, background) = _tones[tone];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        child: Icon(icon, color: foreground, size: size * 0.5),
      ),
    );
  }
}
