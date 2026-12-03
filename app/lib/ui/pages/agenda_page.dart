import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/date_format.dart';
import '../../core/health_theme.dart';
import '../../core/pillbox_controller.dart';
import '../../dose_history_entry.dart';
import '../../medication.dart';
import '../glass.dart';

class AgendaPage extends StatefulWidget {
  const AgendaPage({super.key, required this.controller});
  final PillboxController controller;

  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

class _AgendaPageState extends State<AgendaPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final now = DateTime.now();
    final upcoming = c.dosesBetween(now, now.add(const Duration(days: 7)));
    final history = c.doseHistory;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        ScreenTitle(c.text('agenda')),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<int>(
            groupValue: _tab,
            backgroundColor: HealthTheme.line,
            thumbColor: HealthTheme.white,
            children: {
              0: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  c.text('upcomingTab'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
              1: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  c.text('historyTab'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
            },
            onValueChanged: (value) {
              if (value != null) setState(() => _tab = value);
            },
          ),
        ),
        const SizedBox(height: 16),
        if (_tab == 0) ...[
          if (upcoming.isEmpty)
            _EmptyBox(c.text('noUpcoming'))
          else
            for (var i = 0; i < upcoming.length; i++)
              _AgendaDose(
                med: upcoming[i].$1,
                at: upcoming[i].$2,
                controller: c,
                showDate:
                    i == 0 || !_sameDay(upcoming[i].$2, upcoming[i - 1].$2),
              ),
        ] else ...[
          if (history.isEmpty)
            _EmptyBox(c.text('noHistory'))
          else
            for (var i = 0; i < history.length; i++)
              _HistoryRow(
                entry: history[i],
                controller: c,
                showDate:
                    i == 0 ||
                    !_sameDay(
                      history[i].scheduledAt,
                      history[i - 1].scheduledAt,
                    ),
              ),
        ],
      ],
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _EmptyBox extends StatelessWidget {
  const _EmptyBox(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => GlassSurface(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: HealthTheme.inkSoft),
        ),
      ),
    ),
  );
}

class _AgendaDose extends StatelessWidget {
  const _AgendaDose({
    required this.med,
    required this.at,
    required this.controller,
    required this.showDate,
  });
  final Medication med;
  final DateTime at;
  final PillboxController controller;
  final bool showDate;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (showDate)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
          child: Text(
            dateLabel(at, controller.language),
            style: const TextStyle(
              color: HealthTheme.ink,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlassSurface(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: HealthTheme.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.medication_outlined,
                  color: HealthTheme.accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      med.name,
                      style: const TextStyle(
                        color: HealthTheme.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${controller.text('section')} ${med.slot} · ${med.doseLabelFor(controller.language)}',
                      style: const TextStyle(
                        color: HealthTheme.inkSoft,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                timeLabel(at),
                style: const TextStyle(
                  color: HealthTheme.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.entry,
    required this.controller,
    required this.showDate,
  });
  final DoseHistoryEntry entry;
  final PillboxController controller;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final isTaken = entry.status == DoseStatus.taken;
    final badgeColor = isTaken
        ? HealthTheme.systemGreen
        : HealthTheme.systemRed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showDate)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
            child: Text(
              dateLabel(entry.scheduledAt, controller.language),
              style: const TextStyle(
                color: HealthTheme.ink,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    isTaken ? Icons.check_circle_rounded : Icons.cancel_rounded,
                    color: badgeColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.medName,
                        style: const TextStyle(
                          color: HealthTheme.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${controller.text('section')} ${entry.slot} · ${entry.doseLabel}',
                        style: const TextStyle(
                          color: HealthTheme.inkSoft,
                          fontSize: 12,
                        ),
                      ),
                      if (entry.wasSnoozed)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            controller.text('snoozedBadge'),
                            style: const TextStyle(
                              color: HealthTheme.systemOrange,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      timeLabel(entry.scheduledAt),
                      style: const TextStyle(
                        color: HealthTheme.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        controller.text(
                          isTaken ? 'statusTaken' : 'statusMissed',
                        ),
                        style: TextStyle(
                          color: badgeColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
