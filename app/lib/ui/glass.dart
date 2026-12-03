import 'package:flutter/material.dart';

import '../core/health_theme.dart';

/// Clean iOS System Grouped Background matching Synapse Health.
class LiquidBackground extends StatelessWidget {
  const LiquidBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: HealthTheme.paper, child: child);
}

/// Pure white iOS card surface with subtle 1px separator border.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? HealthTheme.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: HealthTheme.line, width: 1.0),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 42});
  final double size;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .30),
    child: Image.asset(
      'assets/curadia_mark.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
    ),
  );
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, required this.controller, this.trailing});
  final dynamic controller;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      const BrandMark(),
      const SizedBox(width: 11),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Smart Pillbox',
              style: TextStyle(
                color: HealthTheme.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
              ),
            ),
            Text(
              controller.text('careToday'),
              style: const TextStyle(color: HealthTheme.inkSoft, fontSize: 12),
            ),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

class Label extends StatelessWidget {
  const Label(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            color: HealthTheme.ink,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
      ),
      ?trailing,
    ],
  );
}

class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Text(
      title,
      style: const TextStyle(
        color: HealthTheme.ink,
        fontSize: 32,
        height: 1.08,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
      ),
    ),
  );
}
