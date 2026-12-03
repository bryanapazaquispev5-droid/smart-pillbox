import 'package:flutter_test/flutter_test.dart';
import 'package:pastillero_control/core/dose_tracker.dart';
import 'package:pastillero_control/core/otc_pharmacy_links.dart';
import 'package:pastillero_control/dose_history_entry.dart';
import 'package:pastillero_control/medication.dart';

void main() {
  test('latestOrNextOccurrence skips resolved doses and finds next', () {
    final start = DateTime(2026, 11, 29, 8, 0);
    final med = Medication(
      slot: 1,
      name: 'Paracetamol',
      strength: '500mg',
      unitsPerDose: 1,
      intervalHours: 8,
      totalPills: 10,
      remainingPills: 10,
      firstDose: start,
      pickupWindowMinutes: 15,
    );

    final now = DateTime(2026, 11, 29, 8, 5);
    final resolved = <String>{buildDoseKey(1, start)};
    final next = latestOrNextOccurrence(med, now, resolved);
    expect(next, DateTime(2026, 11, 29, 16, 0));
  });

  test('DoseHistoryEntry and ActiveDoseSnooze round-trip serialization', () {
    final now = DateTime(2026, 11, 29, 10, 0);
    final entry = DoseHistoryEntry(
      id: '1_1000',
      slot: 1,
      medName: 'Ibuprofeno',
      doseLabel: '1 pastilla',
      scheduledAt: now,
      resolvedAt: now.add(const Duration(minutes: 2)),
      status: DoseStatus.taken,
      wasSnoozed: true,
    );

    final decoded = DoseHistoryEntry.decodeAll(
      DoseHistoryEntry.encodeAll([entry]),
    );
    expect(decoded.length, 1);
    expect(decoded.first.status, DoseStatus.taken);
    expect(decoded.first.wasSnoozed, isTrue);

    final snooze = ActiveDoseSnooze(
      doseKey: '1_1000',
      slot: 1,
      medName: 'Ibuprofeno',
      doseLabel: '1 pastilla',
      originalScheduledAt: now,
      snoozeAt: now.add(kFixedSnoozeDelay),
      pickupWindowMinutes: 15,
    );
    final snoozeBack = ActiveDoseSnooze.fromMap(snooze.toMap());
    expect(snoozeBack.windowEnd, snooze.snoozeAt.add(const Duration(minutes: 15)));
  });

  test('parseOtcReply extracts OTC medication names and cleans tags', () {
    const raw =
        'Para la fiebre leve suelen usarse analgésicos como paracetamol. [[OTC:Paracetamol]] [[OTC:paracetamol]]';
    final parsed = parseOtcReply(raw);
    expect(parsed.cleanText, 'Para la fiebre leve suelen usarse analgésicos como paracetamol.');
    expect(parsed.medicationNames, ['Paracetamol']);
  });
}
