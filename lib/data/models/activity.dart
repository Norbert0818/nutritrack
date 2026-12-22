/// Standard MET estimates. One MET is approximately 1 kcal/kg/hour.
/// Source: 2024 Adult Compendium, https://pacompendium.com/ (ages 19–59).
class ActivityDefinition {
  final String id, en, hu, ro, category;
  final double? met, activeKcalPerHour;
  final bool custom, deleted;
  const ActivityDefinition({
    required this.id,
    required this.en,
    required this.hu,
    required this.ro,
    required this.category,
    this.met,
    this.activeKcalPerHour,
    this.custom = false,
    this.deleted = false,
  });

  String name(String lang) => lang == 'hu'
      ? hu
      : lang == 'ro'
      ? ro
      : en;
  double activeKcal(double minutes, double weightKg) => met != null
      ? (met! - 1) * weightKg * minutes / 60
      : activeKcalPerHour! * minutes / 60;
  double? grossKcal(double minutes, double weightKg) =>
      met == null ? null : met! * weightKg * minutes / 60;
  void validate() {
    if (id.isEmpty ||
        id.length > 100 ||
        [en, hu, ro].any((s) => s.trim().isEmpty || s.length > 180) ||
        ![
          'walk',
          'run',
          'bike',
          'fitness',
          'home',
          'custom',
        ].contains(category) ||
        (met == null) == (activeKcalPerHour == null) ||
        (met != null && (!met!.isFinite || met! < 1 || met! > 30)) ||
        (activeKcalPerHour != null &&
            (!activeKcalPerHour!.isFinite ||
                activeKcalPerHour! <= 0 ||
                activeKcalPerHour! > 5000))) {
      throw const FormatException('Invalid activity');
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'en': en,
    'hu': hu,
    'ro': ro,
    'category': category,
    'met': met,
    'active_kcal_per_hour': activeKcalPerHour,
    'custom': custom,
    'deleted': deleted,
  };
  factory ActivityDefinition.fromJson(Map<String, dynamic> j) {
    final result = ActivityDefinition(
      id: j['id'] as String,
      en: j['en'] as String,
      hu: j['hu'] as String,
      ro: j['ro'] as String,
      category: j['category'] as String,
      met: (j['met'] as num?)?.toDouble(),
      activeKcalPerHour: (j['active_kcal_per_hour'] as num?)?.toDouble(),
      custom: j['custom'] == true,
      deleted: j['deleted'] == true,
    );
    result.validate();
    return result;
  }
}

class ActivityEntry {
  final String id, date;

  /// Snapshot: editing a custom exercise or profile cannot change old entries.
  final ActivityDefinition activity;
  final double minutes, weightKg;
  final String note;
  final bool deleted;
  const ActivityEntry({
    required this.id,
    required this.date,
    required this.activity,
    required this.minutes,
    required this.weightKg,
    this.note = '',
    this.deleted = false,
  });
  double get activeKcal => activity.activeKcal(minutes, weightKg);
  double? get grossKcal => activity.grossKcal(minutes, weightKg);
  void validate() {
    activity.validate();
    final d = DateTime.tryParse(date);
    if (id.isEmpty ||
        id.length > 100 ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
        d == null ||
        d.toIso8601String().substring(0, 10) != date ||
        !minutes.isFinite ||
        minutes <= 0 ||
        minutes > 1440 ||
        !weightKg.isFinite ||
        weightKg < 20 ||
        weightKg > 500 ||
        note.length > 1000) {
      throw const FormatException('Invalid activity entry');
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'activity': activity.toJson(),
    'minutes': minutes,
    'weight_kg': weightKg,
    'note': note,
    'deleted': deleted,
  };
  factory ActivityEntry.fromJson(Map<String, dynamic> j) {
    final result = ActivityEntry(
      id: j['id'] as String,
      date: j['date'] as String,
      activity: ActivityDefinition.fromJson(
        Map<String, dynamic>.from(j['activity'] as Map),
      ),
      minutes: (j['minutes'] as num).toDouble(),
      weightKg: (j['weight_kg'] as num).toDouble(),
      note: j['note'] as String? ?? '',
      deleted: j['deleted'] == true,
    );
    result.validate();
    return result;
  }
}

/// METs and distinct activity codes are kept unchanged from the 2024 source.
/// The localized short names below are app labels, not an official translation.
const activityPresets = <ActivityDefinition>[
  ActivityDefinition(
    id: 'comp:17152',
    en: 'Walking · 3.2–3.9 km/h, level',
    hu: 'Séta · 3,2–3,9 km/h, sík terep',
    ro: 'Mers · 3,2–3,9 km/h, teren drept',
    category: 'walk',
    met: 2.8,
  ),
  ActivityDefinition(
    id: 'comp:17190',
    en: 'Walking · 4.5–5.5 km/h, level',
    hu: 'Séta · 4,5–5,5 km/h, sík terep',
    ro: 'Mers · 4,5–5,5 km/h, teren drept',
    category: 'walk',
    met: 3.8,
  ),
  ActivityDefinition(
    id: 'comp:17200',
    en: 'Brisk walk · 5.6–6.3 km/h, level',
    hu: 'Tempós séta · 5,6–6,3 km/h, sík terep',
    ro: 'Mers alert · 5,6–6,3 km/h, teren drept',
    category: 'walk',
    met: 4.8,
  ),
  ActivityDefinition(
    id: 'comp:17080',
    en: 'Cross-country hiking',
    hu: 'Túrázás terepen',
    ro: 'Drumeție pe teren variat',
    category: 'walk',
    met: 6.0,
  ),
  ActivityDefinition(
    id: 'comp:17131',
    en: 'Stair climbing',
    hu: 'Lépcsőzés felfelé',
    ro: 'Urcat scări',
    category: 'walk',
    met: 6.8,
  ),
  ActivityDefinition(
    id: 'comp:12028',
    en: 'Running · 6.4–6.8 km/h',
    hu: 'Futás · 6,4–6,8 km/h',
    ro: 'Alergare · 6,4–6,8 km/h',
    category: 'run',
    met: 6.5,
  ),
  ActivityDefinition(
    id: 'comp:12030',
    en: 'Running · 8.0–8.4 km/h',
    hu: 'Futás · 8,0–8,4 km/h',
    ro: 'Alergare · 8,0–8,4 km/h',
    category: 'run',
    met: 8.5,
  ),
  ActivityDefinition(
    id: 'comp:12050',
    en: 'Running · 9.7–10.1 km/h',
    hu: 'Futás · 9,7–10,1 km/h',
    ro: 'Alergare · 9,7–10,1 km/h',
    category: 'run',
    met: 9.3,
  ),
  ActivityDefinition(
    id: 'comp:12080',
    en: 'Running · 12.1 km/h',
    hu: 'Futás · 12,1 km/h',
    ro: 'Alergare · 12,1 km/h',
    category: 'run',
    met: 11.8,
  ),
  ActivityDefinition(
    id: 'comp:01010',
    en: 'Leisure cycling · under 16 km/h',
    hu: 'Könnyű kerékpározás · 16 km/h alatt',
    ro: 'Ciclism lejer · sub 16 km/h',
    category: 'bike',
    met: 4.0,
  ),
  ActivityDefinition(
    id: 'comp:01020',
    en: 'Cycling · 16.1–19.2 km/h',
    hu: 'Kerékpározás · 16,1–19,2 km/h',
    ro: 'Ciclism · 16,1–19,2 km/h',
    category: 'bike',
    met: 6.8,
  ),
  ActivityDefinition(
    id: 'comp:01030',
    en: 'Cycling · 19.3–22.4 km/h',
    hu: 'Kerékpározás · 19,3–22,4 km/h',
    ro: 'Ciclism · 19,3–22,4 km/h',
    category: 'bike',
    met: 8.0,
  ),
  ActivityDefinition(
    id: 'comp:01200',
    en: 'Stationary cycling',
    hu: 'Szobakerékpározás',
    ro: 'Bicicletă staționară',
    category: 'bike',
    met: 6.8,
  ),
  ActivityDefinition(
    id: 'comp:02005',
    en: 'Low-impact aerobics, moderate',
    hu: 'Kímélő aerobik, közepes intenzitás',
    ro: 'Aerobic fără sărituri, moderat',
    category: 'fitness',
    met: 4.8,
  ),
  ActivityDefinition(
    id: 'comp:02006',
    en: 'High-impact aerobics, vigorous',
    hu: 'Aerobik ugrásokkal, intenzív',
    ro: 'Aerobic cu sărituri, intens',
    category: 'fitness',
    met: 8.0,
  ),
  ActivityDefinition(
    id: 'comp:02054',
    en: 'Strength training · varied exercises',
    hu: 'Erősítés · többféle gyakorlat',
    ro: 'Antrenament de forță · exerciții variate',
    category: 'fitness',
    met: 3.5,
  ),
  ActivityDefinition(
    id: 'comp:02050',
    en: 'Weight training · vigorous',
    hu: 'Súlyzós edzés · intenzív',
    ro: 'Antrenament cu greutăți · intens',
    category: 'fitness',
    met: 6.0,
  ),
  ActivityDefinition(
    id: 'comp:02048',
    en: 'Elliptical trainer · moderate',
    hu: 'Elliptikus tréner · közepes intenzitás',
    ro: 'Bicicletă eliptică · moderat',
    category: 'fitness',
    met: 5.0,
  ),
  ActivityDefinition(
    id: 'comp:02105',
    en: 'Pilates',
    hu: 'Pilates',
    ro: 'Pilates',
    category: 'fitness',
    met: 2.8,
  ),
  ActivityDefinition(
    id: 'comp:02175',
    en: 'Yoga',
    hu: 'Jóga',
    ro: 'Yoga',
    category: 'fitness',
    met: 2.3,
  ),
  ActivityDefinition(
    id: 'comp:02101',
    en: 'Gentle stretching',
    hu: 'Könnyű nyújtás',
    ro: 'Stretching ușor',
    category: 'fitness',
    met: 2.3,
  ),
  ActivityDefinition(
    id: 'comp:05030',
    en: 'House cleaning · moderate',
    hu: 'Takarítás · közepes intenzitás',
    ro: 'Curățenie · intensitate moderată',
    category: 'home',
    met: 3.3,
  ),
  ActivityDefinition(
    id: 'comp:05043',
    en: 'Vacuuming',
    hu: 'Porszívózás',
    ro: 'Aspirat',
    category: 'home',
    met: 3.0,
  ),
];
