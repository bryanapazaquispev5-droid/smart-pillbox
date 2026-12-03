import 'package:flutter/material.dart';

import '../../core/health_theme.dart';
import '../../core/pillbox_controller.dart';
import '../../medication.dart';
import '../glass.dart';

class RoutinesPage extends StatelessWidget {
  const RoutinesPage({
    super.key,
    required this.controller,
    required this.onAdd,
    required this.onEdit,
  });
  final PillboxController controller;
  final VoidCallback onAdd;
  final ValueChanged<Medication> onEdit;

  @override
  Widget build(BuildContext context) {
    final canAdd =
        controller.isConnected && controller.firstAvailableSlot != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        ScreenTitle(controller.text('routines')),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: canAdd ? onAdd : null,
            icon: const Icon(Icons.add_rounded, size: 19),
            label: Text(controller.text('addRoutine')),
            style: TextButton.styleFrom(foregroundColor: HealthTheme.ink),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          controller.isConnected
              ? controller.text('connected')
              : controller.text('saveNeedsConnection'),
          style: TextStyle(
            fontSize: 12,
            color: controller.isConnected
                ? HealthTheme.inkSoft
                : HealthTheme.warning,
          ),
        ),
        const SizedBox(height: 16),
        if (controller.medications.isEmpty)
          _EmptyRoutines(controller: controller, onAdd: onAdd)
        else
          for (final med in controller.medications)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _RoutineCard(
                medication: med,
                controller: controller,
                onTap: () => onEdit(med),
              ),
            ),
        if (controller.medications.isNotEmpty && canAdd)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: OutlinedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: Text(controller.text('addRoutine')),
              style: OutlinedButton.styleFrom(
                foregroundColor: HealthTheme.ink,
                side: const BorderSide(color: HealthTheme.line),
                minimumSize: const Size.fromHeight(50),
                shape: const StadiumBorder(),
              ),
            ),
          ),
        if (controller.message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              controller.message,
              style: const TextStyle(color: HealthTheme.inkSoft, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}

class _EmptyRoutines extends StatelessWidget {
  const _EmptyRoutines({required this.controller, required this.onAdd});
  final PillboxController controller;
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) => GlassSurface(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
    child: Column(
      children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: HealthTheme.sage.withValues(alpha: .8),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.medication_outlined,
            size: 34,
            color: HealthTheme.ink,
          ),
        ),
        const SizedBox(height: 15),
        Text(
          controller.text('emptyTitle'),
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: HealthTheme.ink,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          controller.text('emptyBody'),
          textAlign: TextAlign.center,
          style: const TextStyle(height: 1.45, color: HealthTheme.inkSoft),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed:
              controller.isConnected && controller.firstAvailableSlot != null
              ? onAdd
              : null,
          icon: const Icon(Icons.add_rounded),
          label: Text(controller.text('addRoutine')),
          style: FilledButton.styleFrom(
            backgroundColor: HealthTheme.ink,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape: const StadiumBorder(),
          ),
        ),
      ],
    ),
  );
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.medication,
    required this.controller,
    required this.onTap,
  });
  final Medication medication;
  final PillboxController controller;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GlassSurface(
    padding: EdgeInsets.zero,
    child: InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: controller.isConnected ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 58,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xffe2f5fa), Color(0xffccebf5)],
                ),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${medication.slot}',
                    style: const TextStyle(
                      color: HealthTheme.ink,
                      fontWeight: FontWeight.w900,
                      fontSize: 19,
                    ),
                  ),
                  Text(
                    controller.language == 'es' ? 'SECC.' : 'COMP.',
                    style: const TextStyle(
                      color: HealthTheme.inkSoft,
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    medication.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: HealthTheme.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  if (medication.strength.isNotEmpty)
                    Text(
                      medication.strength,
                      style: const TextStyle(
                        color: HealthTheme.inkSoft,
                        fontSize: 12,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    '${medication.doseLabelFor(controller.language)} · ${controller.text('every')} ${medication.intervalHours} ${controller.text('hours')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: HealthTheme.inkSoft,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${medication.remainingPills} ${controller.text('pills')} · ${medication.wholeDosesLeft} ${controller.text('planned')}',
                    style: const TextStyle(
                      color: HealthTheme.ink,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (medication.remainder > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        controller
                            .text('leftover')
                            .replaceAll('{n}', '${medication.remainder}')
                            .replaceAll('{d}', '${medication.unitsPerDose}'),
                        style: const TextStyle(
                          color: HealthTheme.warning,
                          fontSize: 10,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filledTonal(
              tooltip: controller.text('editShort'),
              onPressed: controller.isConnected ? onTap : null,
              icon: const Icon(Icons.edit_rounded, size: 18),
              style: IconButton.styleFrom(
                foregroundColor: HealthTheme.ink,
                backgroundColor: HealthTheme.sage.withValues(alpha: .7),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
