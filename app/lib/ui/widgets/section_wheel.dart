import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/health_theme.dart';

class SectionWheel extends StatelessWidget {
  const SectionWheel({
    super.key,
    required this.selected,
    required this.occupied,
    required this.onSelected,
    required this.homeLabel,
  });

  final int selected;
  final Set<int> occupied;
  final ValueChanged<int> onSelected;
  final String homeLabel;

  static const _count = 7;

  int _sectionAt(Offset point) {
    const center = Offset(116, 116);
    var angle =
        math.atan2(point.dy - center.dy, point.dx - center.dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;
    return (angle / (math.pi * 2 / _count)).floor() + 1;
  }

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox(
      width: 232,
      height: 232,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (event) {
          final delta = event.localPosition - const Offset(116, 116);
          if (delta.distance < 40) return;
          final section = _sectionAt(event.localPosition);
          if (!occupied.contains(section)) onSelected(section);
        },
        child: CustomPaint(
          painter: _WheelPainter(selected: selected, occupied: occupied),
          child: Stack(
            children: [
              for (var slot = 1; slot <= _count; slot++)
                Positioned(
                  left:
                      101 +
                      math.cos(
                            -math.pi / 2 + (slot - .5) * math.pi * 2 / _count,
                          ) *
                          70,
                  top:
                      101 +
                      math.sin(
                            -math.pi / 2 + (slot - .5) * math.pi * 2 / _count,
                          ) *
                          70,
                  width: 30,
                  height: 30,
                  child: IgnorePointer(
                    child: Center(
                      child: Text(
                        '$slot',
                        style: TextStyle(
                          color: selected == slot
                              ? Colors.white
                              : HealthTheme.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 78,
                top: 78,
                width: 76,
                height: 76,
                child: IgnorePointer(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.home_rounded,
                        size: 21,
                        color: Colors.white,
                      ),
                      Text(
                        '8 · $homeLabel',
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _WheelPainter extends CustomPainter {
  const _WheelPainter({required this.selected, required this.occupied});
  final int selected;
  final Set<int> occupied;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const outer = 113.0;
    const sweep = math.pi * 2 / SectionWheel._count;
    for (var slot = 1; slot <= SectionWheel._count; slot++) {
      final start = -math.pi / 2 + (slot - 1) * sweep;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..arcTo(
          Rect.fromCircle(center: center, radius: outer),
          start,
          sweep,
          false,
        )
        ..close();
      final fill = Paint()
        ..style = PaintingStyle.fill
        ..color = slot == selected
            ? HealthTheme.ink
            : occupied.contains(slot)
            ? const Color(0xffe5f6fb)
            : Colors.white.withValues(alpha: .86);
      canvas.drawPath(path, fill);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xffdff4fa),
      );
    }
    canvas.drawCircle(center, 37, Paint()..color = HealthTheme.sage);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) =>
      selected != oldDelegate.selected || occupied != oldDelegate.occupied;
}
