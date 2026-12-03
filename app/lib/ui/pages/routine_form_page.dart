import 'package:flutter/material.dart';

import '../../core/health_theme.dart';
import '../../core/pillbox_controller.dart';
import '../../core/strings.dart';
import '../../medication.dart';
import '../glass.dart';
import '../widgets/section_wheel.dart';

class RoutineFormPage extends StatefulWidget {
  const RoutineFormPage({
    super.key,
    required this.controller,
    required this.onCancel,
    required this.onPickDate,
    required this.onDone,
    this.initial,
  });
  final PillboxController controller;
  final Medication? initial;
  final VoidCallback onCancel, onDone;
  final ValueChanged<DateTime> onPickDate;
  @override
  State<RoutineFormPage> createState() => RoutineFormPageState();
}

class RoutineFormPageState extends State<RoutineFormPage> {
  final formKey = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.initial?.name ?? '');
  late final strength = TextEditingController(
    text: widget.initial?.strength ?? '',
  );
  int units = 1, interval = 8, quantity = 0, section = 1, pickupWindow = 15;
  late DateTime firstDose = DateTime.now().add(const Duration(minutes: 5));
  String? error;
  bool confirmDelete = false;
  PillboxController get c => widget.controller;
  String t(String key) => tr(c.language, key);

  @override
  void initState() {
    super.initState();
    final med = widget.initial;
    units = med?.unitsPerDose ?? 1;
    interval = med?.intervalHours ?? 8;
    quantity = med?.remainingPills ?? 0;
    section = med?.slot ?? _firstAvailable();
    pickupWindow = med?.pickupWindowMinutes ?? c.pickupMinutes;
    firstDose = med?.firstDose ?? firstDose;
  }

  int _firstAvailable() {
    return c.firstAvailableSlot ?? 1;
  }

  void setFirstDose(DateTime value) => setState(() => firstDose = value);

  Future<void> submit() async {
    if (!c.isConnected) {
      setState(() => error = t('saveNeedsConnection'));
      return;
    }
    final occupant = c.medicationAt(section);
    if (occupant != null && occupant.slot != widget.initial?.slot) {
      setState(() => error = t('sectionOccupied'));
      return;
    }
    if (!(formKey.currentState?.validate() ?? false)) {
      setState(() => error = t('formError'));
      return;
    }
    final med = Medication(
      slot: section,
      name: name.text.trim(),
      strength: strength.text.trim(),
      unitsPerDose: units,
      intervalHours: interval,
      totalPills: quantity,
      remainingPills: quantity,
      firstDose: firstDose,
      pickupWindowMinutes: pickupWindow,
    );
    setState(() {
      error = null;
      confirmDelete = false;
    });
    try {
      await c.saveMedication(med, oldSlot: widget.initial?.slot);
      widget.onDone();
    } catch (_) {
      if (mounted) setState(() => error = t('saveFailed'));
    }
  }

  Future<void> deleteRoutine() async {
    if (widget.initial == null || !c.isConnected) {
      setState(() => error = t('saveNeedsConnection'));
      return;
    }
    if (!confirmDelete) {
      setState(() => confirmDelete = true);
      return;
    }
    try {
      await c.deleteMedication(widget.initial!.slot);
      widget.onDone();
    } catch (_) {
      if (mounted) setState(() => error = t('saveFailed'));
    }
  }

  @override
  void dispose() {
    name.dispose();
    strength.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    builder: (context, _) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScreenTitle(t(widget.initial == null ? 'new' : 'edit')),
          if (c.isSaving)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Text(
                c.message,
                style: const TextStyle(
                  color: HealthTheme.inkSoft,
                  fontSize: 12,
                ),
              ),
            ),
          Expanded(
            child: Form(
              key: formKey,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 18),
                children: [
                  GlassSurface(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          c.isConnected
                              ? Icons.bluetooth_connected
                              : Icons.bluetooth_disabled,
                          color: c.isConnected
                              ? HealthTheme.ink
                              : HealthTheme.warning,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.isConnected
                                ? t('connected')
                                : t('saveNeedsConnection'),
                            style: const TextStyle(
                              color: HealthTheme.ink,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 17),
                  Label(t('chooseSection')),
                  const SizedBox(height: 8),
                  SectionWheel(
                    selected: section,
                    occupied: {
                      for (final med in c.medications)
                        if (med.slot != widget.initial?.slot) med.slot,
                    },
                    onSelected: (value) => setState(() {
                      section = value;
                      error = null;
                    }),
                    homeLabel: t('homePoint'),
                  ),
                  if (widget.initial == null && c.firstAvailableSlot == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        t('noFreeSections'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: HealthTheme.warning),
                      ),
                    ),
                  const SizedBox(height: 12),
                  const SizedBox(height: 15),
                  GlassSurface(
                    child: Column(
                      children: [
                        TextFormField(
                          controller: name,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: t('name'),
                            prefixIcon: const Icon(Icons.medication_outlined),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? t('formError')
                              : null,
                        ),
                        const SizedBox(height: 11),
                        TextFormField(
                          controller: strength,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            labelText: t('strength'),
                            prefixIcon: const Icon(Icons.info_outline_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 13),
                  GlassSurface(
                    child: Column(
                      children: [
                        _CounterRow(
                          label: t('quantity'),
                          value: quantity,
                          min: 0,
                          max: 999,
                          suffix: ' ${t('pills')}',
                          onChanged: (v) => setState(() => quantity = v),
                        ),
                        const Divider(height: 22, color: HealthTheme.line),
                        _CounterRow(
                          label: t('interval'),
                          value: interval,
                          min: 1,
                          max: 168,
                          suffix: ' ${t('hours')}',
                          onChanged: (v) => setState(() => interval = v),
                        ),
                        const Divider(height: 22, color: HealthTheme.line),
                        _CounterRow(
                          label: t('window'),
                          value: pickupWindow,
                          min: 1,
                          max: 180,
                          suffix: ' ${t('minutes')}',
                          onChanged: (v) => setState(() => pickupWindow = v),
                        ),
                        const Divider(height: 22, color: HealthTheme.line),
                        _CounterRow(
                          label: t('units'),
                          value: units,
                          min: 1,
                          max: 20,
                          onChanged: (v) => setState(() => units = v),
                        ),
                      ],
                    ),
                  ),
                  if (quantity > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, left: 4),
                      child: Text(
                        '${quantity ~/ units} ${t('planned')}${quantity % units == 0 ? '' : ' · ${t('leftover').replaceAll('{n}', '${quantity % units}').replaceAll('{d}', '$units')}'}',
                        style: TextStyle(
                          color: quantity % units == 0
                              ? HealthTheme.inkSoft
                              : HealthTheme.warning,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 15),
                  Label(t('firstDose')),
                  const SizedBox(height: 9),
                  GlassSurface(
                    padding: EdgeInsets.zero,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => widget.onPickDate(firstDose),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 17,
                          vertical: 17,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_month_rounded,
                              color: HealthTheme.inkSoft,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${_date(firstDose)}   ${_clock(firstDose)}',
                                style: const TextStyle(
                                  color: HealthTheme.ink,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                              color: HealthTheme.inkSoft,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (confirmDelete)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: GlassSurface(
                        color: const Color(0xffe5f6fb).withValues(alpha: .8),
                        child: Text(
                          t('confirmDelete'),
                          style: const TextStyle(
                            color: HealthTheme.warning,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 13),
                      child: Text(
                        error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: HealthTheme.warning,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  if (!c.isConnected)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: OutlinedButton.icon(
                        onPressed: c.isSearching || c.isConnecting
                            ? null
                            : () => c.connect(),
                        icon: const Icon(Icons.bluetooth_searching),
                        label: Text(t('connect')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: HealthTheme.ink,
                          shape: const StadiumBorder(),
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  String _clock(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

class _CounterRow extends StatelessWidget {
  const _CounterRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.suffix = '',
  });
  final String label;
  final int value, min, max;
  final String suffix;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            color: HealthTheme.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      IconButton.filledTonal(
        onPressed: value > min ? () => onChanged(value - 1) : null,
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.remove_rounded, size: 18),
      ),
      SizedBox(
        width: 82,
        child: Text(
          '$value$suffix',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: HealthTheme.ink,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
      IconButton.filledTonal(
        onPressed: value < max ? () => onChanged(value + 1) : null,
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.add_rounded, size: 18),
      ),
    ],
  );
}
