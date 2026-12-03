import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/health_theme.dart';
import '../../core/pillbox_controller.dart';
import '../../core/date_format.dart';
import '../../medication.dart';
import '../glass.dart';
import '../widgets/next_dose_card.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onOpenRoutines,
  });
  final PillboxController controller;
  final VoidCallback onOpenRoutines;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DateTime now = DateTime.now();
  Timer? clock;
  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => now = DateTime.now());
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final focus = c.currentDoseFocus(now);
    final today = c.dosesBetween(
      DateTime(now.year, now.month, now.day),
      DateTime(now.year, now.month, now.day).add(const Duration(days: 1)),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
      children: [
        ScreenTitle(c.text('menu')),
        GlassSurface(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.isConnected
                      ? const Color(0xffdff4fa)
                      : const Color(0xffffeadb),
                ),
                child: Icon(
                  c.isConnected
                      ? Icons.bluetooth_connected
                      : Icons.bluetooth_searching,
                  size: 20,
                  color: c.isConnected ? HealthTheme.ink : HealthTheme.warning,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.isConnected
                          ? c.text('connected')
                          : c.message.isNotEmpty
                          ? c.message
                          : c.text('disconnected'),
                      style: const TextStyle(
                        color: HealthTheme.ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      c.text('deviceName'),
                      style: const TextStyle(
                        color: HealthTheme.inkSoft,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (!c.isConnected)
                IconButton(
                  onPressed: c.isSearching || c.isConnecting
                      ? null
                      : () => c.connect(),
                  icon: c.isSearching || c.isConnecting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(
                          Icons.refresh_rounded,
                          color: HealthTheme.ink,
                        ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        NextDoseCard(focus: focus, controller: c, now: now),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: c.text('routineCount'),
                value: '${c.medications.length}',
                icon: Icons.medication_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: c.text('doseToday'),
                value: '${today.length}',
                icon: Icons.notifications_none_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Label(
          c.text('todaySchedule'),
          trailing: TextButton(
            onPressed: widget.onOpenRoutines,
            child: Text(
              c.text('routines'),
              style: const TextStyle(color: HealthTheme.inkSoft),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (today.isEmpty)
          GlassSurface(
            child: Row(
              children: [
                const Icon(Icons.spa_outlined, color: HealthTheme.inkSoft),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    c.text(c.medications.isEmpty ? 'emptyBody' : 'noToday'),
                    style: const TextStyle(
                      color: HealthTheme.inkSoft,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          for (final dose in today.take(5))
            _DoseRow(medication: dose.$1, at: dose.$2, controller: c),
        if (c.medications.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: FilledButton.icon(
              onPressed: widget.onOpenRoutines,
              icon: const Icon(Icons.add_rounded),
              label: Text(c.text('addRoutine')),
              style: FilledButton.styleFrom(
                backgroundColor: HealthTheme.ink,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
              ),
            ),
          ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => GlassSurface(
    padding: const EdgeInsets.all(15),
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: HealthTheme.sage.withValues(alpha: .75),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 18, color: HealthTheme.ink),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: HealthTheme.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: HealthTheme.inkSoft,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DoseRow extends StatelessWidget {
  const _DoseRow({
    required this.medication,
    required this.at,
    required this.controller,
  });
  final Medication medication;
  final DateTime at;
  final PillboxController controller;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: GlassSurface(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: HealthTheme.sage.withValues(alpha: .72),
              shape: BoxShape.circle,
            ),
            child: Text(
              '${medication.slot}',
              style: const TextStyle(
                color: HealthTheme.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medication.name,
                  style: const TextStyle(
                    color: HealthTheme.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  medication.doseLabelFor(controller.language),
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
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}
