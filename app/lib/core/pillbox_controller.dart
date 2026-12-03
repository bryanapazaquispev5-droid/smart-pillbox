import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dose_history_entry.dart';
import '../medication.dart';
import '../reminder_service.dart';
import 'dose_tracker.dart';
import 'otc_pharmacy_links.dart';
import 'strings.dart';

const _serviceId = '6f8b0001-6a2d-4c93-a6f2-3c0e8f11a001';
const _commandId = '6f8b0002-6a2d-4c93-a6f2-3c0e8f11a001';
const _statusId = '6f8b0003-6a2d-4c93-a6f2-3c0e8f11a001';
const _deviceName = 'PastilleroESP32';

class PillboxController extends ChangeNotifier {
  BluetoothDevice? _device;
  BluetoothCharacteristic? _command;
  BluetoothCharacteristic? _status;
  StreamSubscription<BluetoothConnectionState>? _connection;
  Timer? _reconnectTimer;
  Timer? _doseMonitorTimer;
  bool _disposed = false;
  List<Medication> medications = [];
  List<DoseHistoryEntry> doseHistory = [];
  Set<String> resolvedDoseKeys = {};
  ActiveDoseSnooze? activeSnooze;
  final List<ChatMessage> assistantMessages = [];
  String language = 'es';
  String message = '';
  int pickupMinutes = 15;
  bool isConnected = false;
  bool isSearching = false;
  bool isConnecting = false;
  bool isSaving = false;
  bool initialized = false;

  String text(String key) => tr(language, key);
  int get upcomingDoseCount =>
      medications.fold(0, (n, m) => n + m.wholeDosesLeft);
  int? get firstAvailableSlot {
    for (var slot = 1; slot <= 7; slot++) {
      if (medicationAt(slot) == null) return slot;
    }
    return null;
  }

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    medications = Medication.decodeAll(prefs.getString('meds'));
    doseHistory = DoseHistoryEntry.decodeAll(prefs.getString('doseHistory'));
    resolvedDoseKeys = (prefs.getStringList('resolvedDoseKeys') ?? []).toSet();
    final rawSnooze = prefs.getString('activeSnooze');
    if (rawSnooze != null && rawSnooze.isNotEmpty) {
      activeSnooze = ActiveDoseSnooze.fromMap(
        Map<String, dynamic>.from(jsonDecode(rawSnooze) as Map),
      );
    }
    language = prefs.getString('lang') ?? 'es';
    pickupMinutes = prefs.getInt('pickupMinutes') ?? 15;
    await ReminderService.instance.initialize();
    await ReminderService.instance.rebuild(medications, locale: language);
    initialized = true;
    _doseMonitorTimer?.cancel();
    _doseMonitorTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!_disposed) unawaited(evaluateDoseLifecycle());
    });
    notifyListeners();
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_disposed && !isConnected && !isSearching && !isConnecting) {
        unawaited(connect(automatic: true));
      }
    });
    unawaited(connect(automatic: true));
  }

  Future<void> connect({bool automatic = false}) async {
    if (isSearching || isConnecting || isConnected) return;
    BluetoothDevice? candidate;
    isSearching = true;
    message = text('searching');
    notifyListeners();
    try {
      await FlutterBluePlus.startScan(
        withNames: const [_deviceName],
        timeout: const Duration(seconds: 32),
      );
      final results = await FlutterBluePlus.scanResults
          .firstWhere(
            (items) => items.any(
              (r) =>
                  r.device.platformName == _deviceName ||
                  r.advertisementData.advName == _deviceName,
            ),
          )
          .timeout(const Duration(seconds: 33));
      final found = results
          .firstWhere(
            (r) =>
                r.device.platformName == _deviceName ||
                r.advertisementData.advName == _deviceName,
          )
          .device;
      candidate = found;
      await FlutterBluePlus.stopScan();
      isSearching = false;
      isConnecting = true;
      message = text('searching');
      notifyListeners();
      await found.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 18),
        autoConnect: false,
      );
      await found.requestMtu(247).catchError((_) => 23);
      final services = await found.discoverServices();
      final service = services.firstWhere((s) => s.uuid == Guid(_serviceId));
      _command = service.characteristics.firstWhere(
        (c) => c.uuid == Guid(_commandId),
      );
      _status = service.characteristics.firstWhere(
        (c) => c.uuid == Guid(_statusId),
      );
      _device = found;
      _connection?.cancel();
      _connection = found.connectionState.listen((state) {
        if (_disposed) return;
        isConnected = state == BluetoothConnectionState.connected;
        if (!isConnected) {
          _command = null;
          _status = null;
          message = text('disconnected');
        }
        notifyListeners();
      });
      isConnected = true;
      isConnecting = false;
      await ReminderService.instance.requestPermissions();
      await _sync(reconcile: true);
      message = text('connected');
    } catch (_) {
      await FlutterBluePlus.stopScan();
      await _connection?.cancel();
      _connection = null;
      final failedDevice = candidate;
      if (failedDevice != null) {
        try {
          await failedDevice.disconnect();
        } catch (_) {}
      }
      _device = null;
      _command = null;
      _status = null;
      isSearching = false;
      isConnecting = false;
      isConnected = false;
      message = automatic ? text('disconnected') : text('saveFailed');
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _send(String value) async {
    final characteristic = _command;
    if (!isConnected || characteristic == null) {
      throw StateError('Bluetooth disconnected');
    }
    await characteristic.write(
      utf8.encode(value),
      withoutResponse: false,
      allowLongWrite: true,
    );
    await Future<void>.delayed(const Duration(milliseconds: 110));
  }

  Future<void> _sendAndWait(String value, String expected) async {
    await _send(value);
    final deadline = DateTime.now().add(const Duration(seconds: 4));
    while (DateTime.now().isBefore(deadline)) {
      if (await _readStatus() == expected) return;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    throw TimeoutException('ESP32 did not confirm $expected');
  }

  Future<String> _readStatus() async =>
      utf8.decode(await _status!.read(), allowMalformed: true);

  Future<void> _resetToHall() async {
    await _send('HOME');
    while (true) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final state = await _readStatus();
      if (state == 'HOME_DONE') return;
      if (state == 'ERROR|HALL') throw StateError(text('homeError'));
    }
  }

  Future<void> _sync({bool reconcile = false}) async {
    if (!isConnected) throw StateError('Bluetooth disconnected');
    final epoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final offset = DateTime.now().timeZoneOffset.inMinutes;
    await _sendAndWait(
      'SYNC|$epoch|$offset|$pickupMinutes|$language',
      'TIME_SET',
    );
    if (reconcile && _status != null) await _readStoredCounts();
    for (var slot = 1; slot <= 7; slot++) {
      final med = medicationAt(slot);
      if (med == null) {
        await _sendAndWait('DEL|$slot', 'DELETED|$slot');
        continue;
      }
      final next =
          _nextDose(med, DateTime.now()).millisecondsSinceEpoch ~/ 1000;
      final safeName = med.name
          .replaceAll('|', ' ')
          .replaceAll(',', ' ')
          .replaceAll('\n', ' ');
      await _sendAndWait(
        'MED|$slot|${med.unitsPerDose}|${med.intervalHours}|${med.remainingPills}|${med.wholeDosesLeft}|$next|${med.pickupWindowMinutes}|$safeName',
        'SAVED|$slot',
      );
    }
    await _sendAndWait('ARM', 'SYNCED');
  }

  Future<void> _readStoredCounts() async {
    for (var slot = 1; slot <= 7; slot++) {
      await _send('GET|$slot');
      final fields = (await _readStatus()).split('|');
      final current = medicationAt(slot);
      if (current == null || fields.length != 6 || fields[0] != 'STATE') {
        continue;
      }
      final pills = int.tryParse(fields[2]) ?? current.remainingPills;
      final epoch = int.tryParse(fields[4]) ?? 0;
      final window = int.tryParse(fields[5]) ?? current.pickupWindowMinutes;
      if (epoch > 0) {
        _replace(
          current.copyWith(
            remainingPills: pills,
            firstDose: DateTime.fromMillisecondsSinceEpoch(epoch * 1000),
            pickupWindowMinutes: window,
          ),
        );
      }
    }
    await _persist();
  }

  Medication? medicationAt(int slot) {
    for (final med in medications) {
      if (med.slot == slot) return med;
    }
    return null;
  }

  DateTime nextDose(Medication med, [DateTime? from]) =>
      _nextDose(med, from ?? DateTime.now());

  DateTime _nextDose(Medication med, DateTime from) {
    var at = med.firstDose;
    if (at.isBefore(from)) {
      final interval = Duration(hours: med.intervalHours);
      final elapsed = from.difference(at).inSeconds;
      at = at.add(interval * (elapsed / interval.inSeconds).ceil());
    }
    return at;
  }

  List<(Medication, DateTime)> dosesBetween(DateTime start, DateTime end) {
    final output = <(Medication, DateTime)>[];
    for (final med in medications) {
      var at = _nextDose(med, start);
      for (
        var i = 0;
        i < med.wholeDosesLeft && at.isBefore(end);
        i++, at = at.add(Duration(hours: med.intervalHours))
      ) {
        output.add((med, at));
      }
    }
    output.sort((a, b) => a.$2.compareTo(b.$2));
    return output;
  }

  Medication? get nextMedication {
    Medication? closest;
    DateTime? time;
    for (final med in medications) {
      if (med.wholeDosesLeft == 0) continue;
      final at = nextDose(med);
      if (time == null || at.isBefore(time)) {
        closest = med;
        time = at;
      }
    }
    return closest;
  }

  Future<void> saveMedication(Medication med, {int? oldSlot}) async {
    if (!isConnected) throw StateError(text('saveNeedsConnection'));
    final occupant = medicationAt(med.slot);
    if (occupant != null && occupant.slot != oldSlot) {
      throw StateError(text('sectionOccupied'));
    }
    isSaving = true;
    message = text('homeFirst');
    notifyListeners();
    try {
      await _resetToHall();
      if (oldSlot != null && oldSlot != med.slot) {
        medications.removeWhere((m) => m.slot == oldSlot);
      }
      _replace(med);
      await _persist();
      await _sync();
      message = text('saved');
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> deleteMedication(int slot) async {
    if (!isConnected) throw StateError(text('saveNeedsConnection'));
    isSaving = true;
    notifyListeners();
    try {
      await _resetToHall();
      medications.removeWhere((m) => m.slot == slot);
      await _persist();
      await _sync();
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  void _replace(Medication med) {
    medications.removeWhere((m) => m.slot == med.slot);
    medications.add(med);
    medications.sort((a, b) => a.slot.compareTo(b.slot));
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('meds', Medication.encodeAll(medications));
    await prefs.setString('lang', language);
    await prefs.setInt('pickupMinutes', pickupMinutes);
    await _saveDoseTracking(prefs);
    await ReminderService.instance.rebuild(medications, locale: language);
    notifyListeners();
  }

  Future<void> _saveDoseTracking([SharedPreferences? instance]) async {
    final prefs = instance ?? await SharedPreferences.getInstance();
    await prefs.setString('doseHistory', DoseHistoryEntry.encodeAll(doseHistory));
    await prefs.setStringList('resolvedDoseKeys', resolvedDoseKeys.toList());
    if (activeSnooze == null) {
      await prefs.remove('activeSnooze');
    } else {
      await prefs.setString(
        'activeSnooze',
        jsonEncode(activeSnooze!.toMap()),
      );
    }
  }

  /// Evaluates the current focus dose for the Home screen.
  DoseFocusState? currentDoseFocus([DateTime? referenceNow]) {
    final now = referenceNow ?? DateTime.now();
    final snooze = activeSnooze;
    if (snooze != null) {
      final med = medicationAt(snooze.slot);
      final inSnoozeWindow = !now.isBefore(snooze.snoozeAt);
      return DoseFocusState(
        doseKey: snooze.doseKey,
        slot: snooze.slot,
        medName: snooze.medName,
        doseLabel: snooze.doseLabel,
        scheduledAt: snooze.originalScheduledAt,
        targetTime: inSnoozeWindow ? snooze.windowEnd : snooze.snoozeAt,
        phase: inSnoozeWindow
            ? DosePhase.snoozeActiveWindow
            : DosePhase.snoozeWaiting,
        medication: med,
      );
    }

    DoseFocusState? best;
    for (final med in medications) {
      final occ = latestOrNextOccurrence(med, now, resolvedDoseKeys);
      if (occ == null) continue;
      final windowEnd = occ.add(Duration(minutes: med.pickupWindowMinutes));
      if (!now.isBefore(windowEnd)) continue;
      final inWindow = !now.isBefore(occ);
      final candidate = DoseFocusState(
        doseKey: buildDoseKey(med.slot, occ),
        slot: med.slot,
        medName: med.name,
        doseLabel: med.doseLabelFor(language),
        scheduledAt: occ,
        targetTime: inWindow ? windowEnd : occ,
        phase: inWindow ? DosePhase.activeWindow : DosePhase.upcoming,
        medication: med,
      );
      if (best == null ||
          (candidate.canConfirm && !best.canConfirm) ||
          (candidate.canConfirm == best.canConfirm &&
              candidate.scheduledAt.isBefore(best.scheduledAt))) {
        best = candidate;
      }
    }
    return best;
  }

  /// Marks the active dose (or snoozed dose) as taken by the user.
  Future<void> confirmCurrentDose() async {
    final focus = currentDoseFocus();
    if (focus == null || !focus.canConfirm) return;
    final now = DateTime.now();
    doseHistory.insert(
      0,
      DoseHistoryEntry(
        id: focus.doseKey,
        slot: focus.slot,
        medName: focus.medName,
        doseLabel: focus.doseLabel,
        scheduledAt: focus.scheduledAt,
        resolvedAt: now,
        status: DoseStatus.taken,
        wasSnoozed: focus.isSnoozed,
      ),
    );
    resolvedDoseKeys.add(focus.doseKey);
    if (activeSnooze?.doseKey == focus.doseKey) {
      activeSnooze = null;
      await ReminderService.instance.cancelSnoozeReminder(focus.slot);
    }
    await _saveDoseTracking();
    notifyListeners();
  }

  /// Checks whether an unconfirmed dose needs a 5-min snooze, dispenser reopen, or missed logging.
  Future<void> evaluateDoseLifecycle() async {
    final now = DateTime.now();
    var changed = false;

    final snooze = activeSnooze;
    if (snooze != null) {
      if (!snooze.dispenserOpened && !now.isBefore(snooze.snoozeAt)) {
        activeSnooze = snooze.copyWith(dispenserOpened: true);
        changed = true;
        unawaited(_openSlotOnDispenser(snooze.slot));
      } else if (!now.isBefore(snooze.windowEnd)) {
        doseHistory.insert(
          0,
          DoseHistoryEntry(
            id: snooze.doseKey,
            slot: snooze.slot,
            medName: snooze.medName,
            doseLabel: snooze.doseLabel,
            scheduledAt: snooze.originalScheduledAt,
            resolvedAt: now,
            status: DoseStatus.missed,
            wasSnoozed: true,
          ),
        );
        resolvedDoseKeys.add(snooze.doseKey);
        activeSnooze = null;
        changed = true;
      }
    }

    if (activeSnooze == null) {
      for (final med in medications) {
        final occ = latestOrNextOccurrence(med, now, resolvedDoseKeys);
        if (occ == null) continue;
        final key = buildDoseKey(med.slot, occ);
        final windowEnd = occ.add(Duration(minutes: med.pickupWindowMinutes));
        if (!now.isBefore(windowEnd)) {
          final snoozeAt = now.add(kFixedSnoozeDelay);
          activeSnooze = ActiveDoseSnooze(
            doseKey: key,
            slot: med.slot,
            medName: med.name,
            doseLabel: med.doseLabelFor(language),
            originalScheduledAt: occ,
            snoozeAt: snoozeAt,
            pickupWindowMinutes: med.pickupWindowMinutes,
          );
          changed = true;
          unawaited(
            ReminderService.instance.scheduleSnoozeReminder(
              slot: med.slot,
              medName: med.name,
              doseLabel: med.doseLabelFor(language),
              at: snoozeAt,
              locale: language,
            ),
          );
          break;
        }
      }
    }

    if (changed) {
      await _saveDoseTracking();
      notifyListeners();
    }
  }

  Future<void> _openSlotOnDispenser(int slot) async {
    if (!isConnected) return;
    try {
      await _send('OPEN|$slot');
    } catch (_) {}
  }

  Future<void> setLanguage(String value) async {
    language = value;
    await _persist();
    if (isConnected) await _sync();
  }

  Future<void> setPickupMinutes(int value) async {
    if (!isConnected) throw StateError(text('saveNeedsConnection'));
    pickupMinutes = value.clamp(1, 180);
    await _persist();
    await _sync();
  }

  Future<void> disconnect() async => _device?.disconnect();

  @override
  void dispose() {
    _disposed = true;
    _doseMonitorTimer?.cancel();
    _reconnectTimer?.cancel();
    _connection?.cancel();
    _device?.disconnect();
    super.dispose();
  }
}
