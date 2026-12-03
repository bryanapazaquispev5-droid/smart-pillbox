import 'package:flutter/material.dart';

import '../../core/health_theme.dart';
import '../../core/pillbox_controller.dart';
import '../glass.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.controller});
  final PillboxController controller;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
    children: [
      ScreenTitle(controller.text('settings')),
      const SizedBox(height: 16),
      GlassSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              controller.text('deviceStatus'),
              style: const TextStyle(
                color: HealthTheme.ink,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  controller.isConnected
                      ? Icons.check_circle_rounded
                      : Icons.bluetooth_disabled_rounded,
                  color: controller.isConnected
                      ? HealthTheme.blue
                      : HealthTheme.warning,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    controller.isConnected
                        ? controller.text('connected')
                        : controller.text('disconnected'),
                    style: const TextStyle(
                      color: HealthTheme.inkSoft,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (!controller.isConnected)
                  TextButton(
                    onPressed: controller.isSearching || controller.isConnecting
                        ? null
                        : () => controller.connect(),
                    child: Text(controller.text('retry')),
                  ),
              ],
            ),
            Text(
              controller.text('autoConnect'),
              style: const TextStyle(
                color: HealthTheme.inkSoft,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            if (controller.message.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  controller.message,
                  style: const TextStyle(
                    color: HealthTheme.warning,
                    fontSize: 11,
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      GlassSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              controller.text('language'),
              style: const TextStyle(
                color: HealthTheme.ink,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _LanguageButton(
                    label: controller.text('spanish'),
                    active: controller.language == 'es',
                    onTap: () => controller.setLanguage('es'),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _LanguageButton(
                    label: controller.text('english'),
                    active: controller.language == 'en',
                    onTap: () => controller.setLanguage('en'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      GlassSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              controller.text('window'),
              style: const TextStyle(
                color: HealthTheme.ink,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${controller.pickupMinutes} ${controller.text('minutes')}',
              style: const TextStyle(color: HealthTheme.inkSoft),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed:
                      controller.isConnected && controller.pickupMinutes > 1
                      ? () => controller.setPickupMinutes(
                          controller.pickupMinutes - 1,
                        )
                      : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                Expanded(
                  child: Text(
                    '${controller.pickupMinutes} ${controller.text('minutes')}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: HealthTheme.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  onPressed:
                      controller.isConnected && controller.pickupMinutes < 60
                      ? () => controller.setPickupMinutes(
                          controller.pickupMinutes + 1,
                        )
                      : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            if (!controller.isConnected)
              Text(
                controller.text('saveNeedsConnection'),
                style: const TextStyle(
                  color: HealthTheme.warning,
                  fontSize: 11,
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 15),
      Center(
        child: Text(
          'Smart Pillbox · ${controller.text('deviceName')}',
          style: const TextStyle(color: HealthTheme.inkSoft, fontSize: 11),
        ),
      ),
    ],
  );
}

class _LanguageButton extends StatelessWidget {
  const _LanguageButton({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 240),
    decoration: BoxDecoration(
      color: active ? HealthTheme.sage : Colors.white.withValues(alpha: .55),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: active
            ? HealthTheme.ink.withValues(alpha: .2)
            : HealthTheme.line,
      ),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: HealthTheme.ink,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    ),
  );
}
