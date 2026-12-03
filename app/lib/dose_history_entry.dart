import 'dart:convert';

enum DoseStatus { taken, missed }

/// Immutable record of a scheduled pill intake outcome.
class DoseHistoryEntry {
  const DoseHistoryEntry({
    required this.id,
    required this.slot,
    required this.medName,
    required this.doseLabel,
    required this.scheduledAt,
    required this.resolvedAt,
    required this.status,
    this.wasSnoozed = false,
  });

  final String id;
  final int slot;
  final String medName;
  final String doseLabel;
  final DateTime scheduledAt;
  final DateTime resolvedAt;
  final DoseStatus status;
  final bool wasSnoozed;

  Map<String, Object?> toMap() => {
    'id': id,
    'slot': slot,
    'medName': medName,
    'doseLabel': doseLabel,
    'scheduledAt': scheduledAt.toIso8601String(),
    'resolvedAt': resolvedAt.toIso8601String(),
    'status': status.name,
    'wasSnoozed': wasSnoozed,
  };

  factory DoseHistoryEntry.fromMap(Map<String, dynamic> map) =>
      DoseHistoryEntry(
        id: map['id'] as String,
        slot: map['slot'] as int,
        medName: map['medName'] as String,
        doseLabel: map['doseLabel'] as String,
        scheduledAt: DateTime.parse(map['scheduledAt'] as String),
        resolvedAt: DateTime.parse(map['resolvedAt'] as String),
        status: map['status'] == 'taken'
            ? DoseStatus.taken
            : DoseStatus.missed,
        wasSnoozed: (map['wasSnoozed'] ?? false) as bool,
      );

  static String encodeAll(Iterable<DoseHistoryEntry> entries) =>
      jsonEncode(entries.map((e) => e.toMap()).toList());

  static List<DoseHistoryEntry> decodeAll(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    return (jsonDecode(raw) as List)
        .map(
          (e) => DoseHistoryEntry.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }
}

/// Single-dose 5-minute automatic postponement state.
class ActiveDoseSnooze {
  const ActiveDoseSnooze({
    required this.doseKey,
    required this.slot,
    required this.medName,
    required this.doseLabel,
    required this.originalScheduledAt,
    required this.snoozeAt,
    required this.pickupWindowMinutes,
    this.dispenserOpened = false,
  });

  final String doseKey;
  final int slot;
  final String medName;
  final String doseLabel;
  final DateTime originalScheduledAt;
  final DateTime snoozeAt;
  final int pickupWindowMinutes;
  final bool dispenserOpened;

  DateTime get windowEnd =>
      snoozeAt.add(Duration(minutes: pickupWindowMinutes));

  ActiveDoseSnooze copyWith({bool? dispenserOpened}) => ActiveDoseSnooze(
    doseKey: doseKey,
    slot: slot,
    medName: medName,
    doseLabel: doseLabel,
    originalScheduledAt: originalScheduledAt,
    snoozeAt: snoozeAt,
    pickupWindowMinutes: pickupWindowMinutes,
    dispenserOpened: dispenserOpened ?? this.dispenserOpened,
  );

  Map<String, Object?> toMap() => {
    'doseKey': doseKey,
    'slot': slot,
    'medName': medName,
    'doseLabel': doseLabel,
    'originalScheduledAt': originalScheduledAt.toIso8601String(),
    'snoozeAt': snoozeAt.toIso8601String(),
    'pickupWindowMinutes': pickupWindowMinutes,
    'dispenserOpened': dispenserOpened,
  };

  factory ActiveDoseSnooze.fromMap(Map<String, dynamic> map) =>
      ActiveDoseSnooze(
        doseKey: map['doseKey'] as String,
        slot: map['slot'] as int,
        medName: map['medName'] as String,
        doseLabel: map['doseLabel'] as String,
        originalScheduledAt: DateTime.parse(
          map['originalScheduledAt'] as String,
        ),
        snoozeAt: DateTime.parse(map['snoozeAt'] as String),
        pickupWindowMinutes: (map['pickupWindowMinutes'] ?? 15) as int,
        dispenserOpened: (map['dispenserOpened'] ?? false) as bool,
      );
}
