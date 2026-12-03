import 'dart:convert';

class Medication {
  const Medication({
    required this.slot,
    required this.name,
    required this.strength,
    required this.unitsPerDose,
    required this.intervalHours,
    required this.totalPills,
    required this.remainingPills,
    required this.firstDose,
    this.pickupWindowMinutes = 15,
  });

  final int slot;
  final String name;
  final String strength;
  final int unitsPerDose;
  final int intervalHours;
  final int totalPills;
  final int remainingPills;
  final DateTime firstDose;
  final int pickupWindowMinutes;

  int get plannedDoses => totalPills ~/ unitsPerDose;
  int get wholeDosesLeft => remainingPills ~/ unitsPerDose;
  int get remainder => remainingPills % unitsPerDose;
  String get doseLabel =>
      '$unitsPerDose ${unitsPerDose == 1 ? 'pastilla' : 'pastillas'}${strength.isEmpty ? '' : ' · $strength'}';
  String doseLabelFor(String locale) =>
      '$unitsPerDose ${locale == 'es' ? (unitsPerDose == 1 ? 'pastilla' : 'pastillas') : (unitsPerDose == 1 ? 'pill' : 'pills')}${strength.isEmpty ? '' : ' · $strength'}';

  Medication copyWith({
    int? remainingPills,
    DateTime? firstDose,
    int? pickupWindowMinutes,
  }) => Medication(
    slot: slot,
    name: name,
    strength: strength,
    unitsPerDose: unitsPerDose,
    intervalHours: intervalHours,
    totalPills: totalPills,
    remainingPills: remainingPills ?? this.remainingPills,
    firstDose: firstDose ?? this.firstDose,
    pickupWindowMinutes: pickupWindowMinutes ?? this.pickupWindowMinutes,
  );

  Map<String, Object?> toMap() => {
    'slot': slot,
    'name': name,
    'strength': strength,
    'unitsPerDose': unitsPerDose,
    'intervalHours': intervalHours,
    'totalPills': totalPills,
    'remainingPills': remainingPills,
    'firstDose': firstDose.toIso8601String(),
    'pickupWindowMinutes': pickupWindowMinutes,
  };
  factory Medication.fromMap(Map<String, dynamic> m) => Medication(
    slot: m['slot'] as int,
    name: m['name'] as String,
    strength: (m['strength'] ?? '') as String,
    unitsPerDose: m['unitsPerDose'] as int,
    intervalHours: m['intervalHours'] as int,
    totalPills: m['totalPills'] as int,
    remainingPills: m['remainingPills'] as int,
    firstDose: DateTime.parse(m['firstDose'] as String),
    pickupWindowMinutes: (m['pickupWindowMinutes'] ?? 15) as int,
  );
  static String encodeAll(Iterable<Medication> meds) =>
      jsonEncode(meds.map((m) => m.toMap()).toList());
  static List<Medication> decodeAll(String? data) {
    if (data == null || data.isEmpty) return [];
    return (jsonDecode(data) as List)
        .map((e) => Medication.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}
