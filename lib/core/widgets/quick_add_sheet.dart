// The sheet behind the + button: Check in / New habit.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router/routes.dart';
import '../theme/app_theme.dart';
import 'app_icon.dart';
import 'icon_tile.dart';

Future<void> showQuickAddSheet(BuildContext context) {
  final router = GoRouter.of(context);
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (sheet) {
      void go(String route) {
        Navigator.of(sheet).pop();
        router.push(route);
      }

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Text('Add', style: AppText.titleSm),
            const SizedBox(height: 8),
            _Option(AppIcons.moon, HabitPalette.lavender, 'Check in', 'Mood, energy and sleep in 30 seconds',
                () => go(Routes.checkIn())),
            _Option(AppIcons.habits, HabitPalette.mint, 'New habit', 'Something to do regularly',
                () => go(Routes.habitNew)),
          ],
        ),
      );
    },
  );
}

class _Option extends StatelessWidget {
  const _Option(this.icon, this.palette, this.title, this.subtitle, this.onTap);

  final String icon;
  final HabitPalette palette;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              IconTile(icon: icon, palette: palette),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.body),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppText.caption),
                  ],
                ),
              ),
              const AppIcon(AppIcons.chevronRight, size: 18, strokeWidth: 2, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
