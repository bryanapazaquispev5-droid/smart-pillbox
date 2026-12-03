import 'package:flutter/material.dart';

import '../../core/health_theme.dart';
import '../../core/strings.dart';
import '../../core/date_format.dart';
import '../glass.dart';

class DateTimePage extends StatefulWidget {
  const DateTimePage({
    super.key,
    required this.initial,
    required this.language,
    required this.onCancel,
    required this.onUse,
  });
  final DateTime initial;
  final String language;
  final VoidCallback onCancel;
  final ValueChanged<DateTime> onUse;
  @override
  State<DateTimePage> createState() => DateTimePageState();
}

class DateTimePageState extends State<DateTimePage> {
  late DateTime selected = widget.initial;
  late final TextEditingController hour = TextEditingController(
    text: selected.hour.toString().padLeft(2, '0'),
  );
  late final TextEditingController minute = TextEditingController(
    text: selected.minute.toString().padLeft(2, '0'),
  );
  String? error;
  @override
  void dispose() {
    hour.dispose();
    minute.dispose();
    super.dispose();
  }

  void confirmDate() {
    final h = int.tryParse(hour.text), m = int.tryParse(minute.text);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      setState(
        () => error = widget.language == 'es'
            ? 'Escribe una hora válida.'
            : 'Enter a valid time.',
      );
      return;
    }
    widget.onUse(DateTime(selected.year, selected.month, selected.day, h, m));
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.language;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScreenTitle(tr(lang, 'dateTitle')),
          Expanded(
            child: ListView(
              children: [
                Text(
                  tr(lang, 'selectDate'),
                  style: const TextStyle(
                    color: HealthTheme.inkSoft,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                GlassSurface(
                  padding: const EdgeInsets.all(8),
                  child: CalendarDatePicker(
                    initialDate: selected,
                    firstDate: DateTime.now().subtract(const Duration(days: 1)),
                    lastDate: DateTime.now().add(const Duration(days: 3650)),
                    onDateChanged: (value) => setState(
                      () => selected = DateTime(
                        value.year,
                        value.month,
                        value.day,
                        selected.hour,
                        selected.minute,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Label('${tr(lang, 'time')} · ${dateLabel(selected, lang)}'),
                const SizedBox(height: 10),
                GlassSurface(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: HealthTheme.inkSoft,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _TimePart(
                          label: lang == 'es' ? 'Hora' : 'Hour',
                          controller: hour,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          ':',
                          style: TextStyle(
                            color: HealthTheme.ink,
                            fontWeight: FontWeight.w900,
                            fontSize: 28,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _TimePart(
                          label: lang == 'es' ? 'Minuto' : 'Minute',
                          controller: minute,
                        ),
                      ),
                    ],
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      error!,
                      style: const TextStyle(color: HealthTheme.warning),
                    ),
                  ),
                const SizedBox(height: 12),
                Text(
                  lang == 'es'
                      ? 'Hora en formato de 24 horas'
                      : 'Use 24-hour time',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: HealthTheme.inkSoft,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimePart extends StatelessWidget {
  const _TimePart({required this.label, required this.controller});
  final String label;
  final TextEditingController controller;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    textAlign: TextAlign.center,
    maxLength: 2,
    style: const TextStyle(
      color: HealthTheme.ink,
      fontSize: 27,
      fontWeight: FontWeight.w800,
    ),
    decoration: InputDecoration(
      labelText: label,
      counterText: '',
      filled: false,
      contentPadding: EdgeInsets.zero,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    ),
  );
}
