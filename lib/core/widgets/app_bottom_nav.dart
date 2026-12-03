// Bottom navigation: Today · Habits · [+] · Insights · Profile.
//
//   AppBottomNav(activeIndex: 0, onTab: (i) {}, onAdd: () {})
//   activeIndex: 0 Today, 1 Habits, 2 Insights, 3 Profile, null = none.

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.activeIndex,
    required this.onTab,
    required this.onAdd,
  });

  final int? activeIndex;
  final ValueChanged<int> onTab;
  final VoidCallback onAdd;

  static const _tabs = [
    (AppIcons.sun, 'Today'),
    (AppIcons.habits, 'Habits'),
    (AppIcons.sparkles, 'Insights'),
    (AppIcons.user, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    Widget tab(int i) => _Tab(
          icon: _tabs[i].$1,
          label: _tabs[i].$2,
          active: activeIndex == i,
          onTap: () => onTab(i),
        );

    return Container(
      height: 84 + bottomInset,
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tab(0),
          tab(1),
          Transform.translate(
            offset: const Offset(0, -4),
            child: Semantics(
              button: true,
              label: 'Quick add',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onAdd,
                child: Container(
                  width: 54,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const AppIcon(AppIcons.plus, size: 24, strokeWidth: 2.4, color: AppColors.accentInk),
                ),
              ),
            ),
          ),
          tab(2),
          tab(3),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.icon, required this.label, required this.active, required this.onTap});

  final String icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.ink : AppColors.muted;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 64,
          height: 48,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: 22, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                style: AppText.custom(11, active ? FontWeight.w700 : FontWeight.w600, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
