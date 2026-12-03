import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/health_theme.dart';

class CapsuleItem {
  const CapsuleItem(this.icon, this.label);
  final IconData icon;
  final String label;
}

class CapsuleAction {
  const CapsuleAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.enabled = true,
    this.busy = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool primary, enabled, busy;
}

/// Floating Cupertino bottom pill bar matching Synapse Health's BottomFloatingPill.
class CapsuleBar extends StatefulWidget {
  const CapsuleBar({
    super.key,
    required this.index,
    required this.onSelect,
    required this.items,
    this.actions,
    this.modeKey = 'tabs',
  });

  final int index;
  final ValueChanged<int> onSelect;
  final List<CapsuleItem> items;
  final List<CapsuleAction>? actions;
  final String modeKey;

  @override
  State<CapsuleBar> createState() => _CapsuleBarState();
}

class _CapsuleBarState extends State<CapsuleBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _previousIndex = 0;
  int _targetIndex = 0;
  double _horizontalDragDistance = 0.0;

  @override
  void initState() {
    super.initState();
    _previousIndex = widget.index;
    _targetIndex = widget.index;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant CapsuleBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _previousIndex = _targetIndex;
      _targetIndex = widget.index;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onItemTapped(int index) {
    if (index < 0 || index >= widget.items.length) return;
    if (index == _targetIndex && !_controller.isAnimating) return;
    HapticFeedback.lightImpact();
    widget.onSelect(index);
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (widget.actions != null) return;
    final velocity = details.primaryVelocity ?? 0.0;
    if (velocity > 100 || _horizontalDragDistance > 15) {
      if (widget.index < widget.items.length - 1) {
        _onItemTapped(widget.index + 1);
      }
    } else if (velocity < -100 || _horizontalDragDistance < -15) {
      if (widget.index > 0) {
        _onItemTapped(widget.index - 1);
      }
    }
    _horizontalDragDistance = 0.0;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 18, right: 18, bottom: 16),
        child: GestureDetector(
          onHorizontalDragStart: (_) => _horizontalDragDistance = 0.0,
          onHorizontalDragUpdate: (d) =>
              _horizontalDragDistance += d.primaryDelta ?? 0.0,
          onHorizontalDragEnd: _onHorizontalDragEnd,
          onHorizontalDragCancel: () => _horizontalDragDistance = 0.0,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 66,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: HealthTheme.white,
              borderRadius: BorderRadius.circular(34),
              border: Border.all(color: HealthTheme.line, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: HealthTheme.ink.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: HealthTheme.pillCyan.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: widget.actions != null
                ? _ActionsRow(actions: widget.actions!)
                : _buildTabsTrack(),
          ),
        ),
      ),
    );
  }

  Widget _buildTabsTrack() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final slotWidth = totalWidth / widget.items.length;
        final t = _controller.value;

        final startLeft = _previousIndex * slotWidth;
        final startRight = startLeft + slotWidth;
        final endLeft = _targetIndex * slotWidth;
        final endRight = endLeft + slotWidth;

        double left;
        double right;

        if (_targetIndex == _previousIndex || !_controller.isAnimating) {
          left = endLeft;
          right = endRight;
        } else if (_targetIndex > _previousIndex) {
          final headT = const Interval(
            0.0,
            0.50,
            curve: Curves.easeOutCubic,
          ).transform(t);
          final tailT = const Interval(
            0.08,
            0.58,
            curve: Curves.easeInOutCubic,
          ).transform(t);
          left = startLeft + (endLeft - startLeft) * tailT;
          right = startRight + (endRight - startRight) * headT;
        } else {
          final headT = const Interval(
            0.0,
            0.50,
            curve: Curves.easeOutCubic,
          ).transform(t);
          final tailT = const Interval(
            0.08,
            0.58,
            curve: Curves.easeInOutCubic,
          ).transform(t);
          left = startLeft + (endLeft - startLeft) * headT;
          right = startRight + (endRight - startRight) * tailT;
        }

        final currentWidth = (right - left).abs();
        final stretchRatio = (currentWidth / slotWidth).clamp(1.0, 1.9);
        final verticalSquash = (1.0 - (stretchRatio - 1.0) * 0.20).clamp(
          0.82,
          1.0,
        );

        double scaleX = 1.0;
        double scaleY = 1.0;
        if (_controller.isAnimating && _targetIndex != _previousIndex) {
          if (t <= 0.58) {
            scaleY = verticalSquash;
          } else {
            final settleT = (t - 0.58) / 0.42;
            final decay = (1.0 - settleT) * (1.0 - settleT * 0.75);
            final wave = math.sin(settleT * math.pi * 3.5);
            final jelly = wave * decay * 0.16;
            scaleX = 1.0 + jelly;
            scaleY = 1.0 - (jelly * 0.82);
          }
        }

        return Stack(
          children: [
            Row(
              children: List.generate(widget.items.length, (i) {
                final item = widget.items[i];
                final active = i == widget.index;
                final color = active ? HealthTheme.ink : HealthTheme.textMuted;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _onItemTapped(i),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(item.icon, size: 22, color: color),
                          const SizedBox(height: 2),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: active
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: color,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
            Positioned(
              left: left + 3,
              width: (right - left - 6).clamp(slotWidth * 0.6, totalWidth),
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Center(
                  child: Transform.scale(
                    scaleX: scaleX,
                    scaleY: scaleY,
                    child: Container(
                      height: 53.5,
                      decoration: BoxDecoration(
                        color: HealthTheme.pillCyan.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(27),
                        border: Border.all(
                          color: HealthTheme.pillCyan.withValues(alpha: 0.85),
                          width: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ActionsRow extends StatelessWidget {
  const _ActionsRow({required this.actions});
  final List<CapsuleAction> actions;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 52),
              onPressed: actions[i].enabled && !actions[i].busy
                  ? () {
                      HapticFeedback.lightImpact();
                      actions[i].onPressed();
                    }
                  : null,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: actions[i].primary
                      ? HealthTheme.accent
                      : HealthTheme.paper,
                  borderRadius: BorderRadius.circular(27),
                  border: actions[i].primary
                      ? null
                      : Border.all(color: HealthTheme.line),
                ),
                alignment: Alignment.center,
                child: actions[i].busy
                    ? CupertinoActivityIndicator(
                        color: actions[i].primary
                            ? Colors.white
                            : HealthTheme.ink,
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            actions[i].icon,
                            size: 18,
                            color: actions[i].primary
                                ? Colors.white
                                : HealthTheme.ink,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              actions[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: actions[i].primary
                                    ? Colors.white
                                    : HealthTheme.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
