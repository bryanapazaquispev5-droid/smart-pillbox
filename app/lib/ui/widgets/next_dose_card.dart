import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/date_format.dart';
import '../../core/dose_tracker.dart';
import '../../core/health_theme.dart';
import '../../core/pillbox_controller.dart';

/// Highlighted Cupertino hero card showing the live countdown and dose confirmation.
class NextDoseCard extends StatelessWidget {
  const NextDoseCard({
    super.key,
    required this.focus,
    required this.controller,
    required this.now,
  });

  final DoseFocusState? focus;
  final PillboxController controller;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final item = focus;
    final colors = _cardGradient(item?.phase);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                controller.text('nextDose'),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.80),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              const Spacer(),
              if (item != null && item.isSnoozed)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    controller.text('snoozedBadge'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (item == null)
            Text(
              controller.text('noDose'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            )
          else ...[
            Text(
              item.medName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoChip(Icons.medication_outlined, item.doseLabel),
                _InfoChip(
                  Icons.grid_view_rounded,
                  '${controller.text('section')} ${item.slot}',
                ),
                _InfoChip(Icons.schedule_rounded, timeLabel(item.scheduledAt)),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 20,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _phaseLabel(item.phase),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _countdownHms(item.targetTime.difference(now)),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 14),
                color: item.canConfirm
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.18),
                disabledColor: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(16),
                onPressed: item.canConfirm
                    ? () {
                        HapticFeedback.mediumImpact();
                        controller.confirmCurrentDose();
                      }
                    : null,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.canConfirm
                          ? Icons.check_circle_rounded
                          : Icons.lock_clock_outlined,
                      size: 20,
                      color: item.canConfirm
                          ? colors.first
                          : Colors.white.withValues(alpha: 0.72),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      item.canConfirm
                          ? controller.text('confirmDose')
                          : controller.text('confirmUnavailable'),
                      style: TextStyle(
                        color: item.canConfirm
                            ? colors.first
                            : Colors.white.withValues(alpha: 0.72),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (item.phase == DosePhase.snoozeActiveWindow) ...[
              const SizedBox(height: 8),
              Text(
                controller.text('snoozeHint'),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  List<Color> _cardGradient(DosePhase? phase) {
    switch (phase) {
      case DosePhase.activeWindow:
        return [HealthTheme.systemGreen, const Color(0xFF248A3D)];
      case DosePhase.snoozeWaiting:
      case DosePhase.snoozeActiveWindow:
        return [HealthTheme.systemOrange, const Color(0xFFC93400)];
      case DosePhase.upcoming:
      case null:
        return [HealthTheme.accent, const Color(0xFF0051A8)];
    }
  }

  String _phaseLabel(DosePhase phase) {
    switch (phase) {
      case DosePhase.upcoming:
        return controller.text('in');
      case DosePhase.activeWindow:
        return controller.text('windowEndsIn');
      case DosePhase.snoozeWaiting:
        return controller.text('snoozeWaiting');
      case DosePhase.snoozeActiveWindow:
        return controller.text('snoozeActive');
    }
  }

  String _countdownHms(Duration d) {
    final v = d.isNegative ? Duration.zero : d;
    final h = v.inHours.toString().padLeft(2, '0');
    final m = v.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = v.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.white),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
