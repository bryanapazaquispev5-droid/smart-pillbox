import '../medication.dart';

/// Fixed 5-minute postponement duration when a dose is not confirmed on time.
const Duration kFixedSnoozeDelay = Duration(minutes: 5);

enum DosePhase { upcoming, activeWindow, snoozeWaiting, snoozeActiveWindow }

/// Snapshot of the current or next dose shown prominently on the Home screen.
class DoseFocusState {
  const DoseFocusState({
    required this.doseKey,
    required this.slot,
    required this.medName,
    required this.doseLabel,
    required this.scheduledAt,
    required this.targetTime,
    required this.phase,
    this.medication,
  });

  final String doseKey;
  final int slot;
  final String medName;
  final String doseLabel;
  final DateTime scheduledAt;
  final DateTime targetTime;
  final DosePhase phase;
  final Medication? medication;

  bool get canConfirm =>
      phase == DosePhase.activeWindow || phase == DosePhase.snoozeActiveWindow;

  bool get isSnoozed =>
      phase == DosePhase.snoozeWaiting || phase == DosePhase.snoozeActiveWindow;
}

String buildDoseKey(int slot, DateTime scheduledAt) =>
    '${slot}_${scheduledAt.millisecondsSinceEpoch}';

/// Finds the latest scheduled occurrence of [med] at or before [now] (if any),
/// or the next upcoming occurrence after [now].
DateTime? latestOrNextOccurrence(
  Medication med,
  DateTime now,
  Set<String> resolvedKeys,
) {
  if (med.wholeDosesLeft <= 0) return null;
  final interval = Duration(hours: med.intervalHours);
  var candidate = med.firstDose;

  if (!candidate.isAfter(now)) {
    final elapsed = now.difference(candidate).inSeconds;
    final steps = elapsed ~/ interval.inSeconds;
    candidate = candidate.add(interval * steps);
  }

  // If this occurrence is already resolved (taken or missed), advance to next.
  for (var guard = 0; guard < med.wholeDosesLeft + 2; guard++) {
    final key = buildDoseKey(med.slot, candidate);
    if (!resolvedKeys.contains(key)) return candidate;
    candidate = candidate.add(interval);
  }
  return candidate;
}
