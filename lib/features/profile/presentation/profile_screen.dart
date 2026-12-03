import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../data/profile.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(currentUserProvider);

    Widget row(String label, String value, {Widget? trailing}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(child: Text(label, style: AppText.label)),
              Text(value, style: AppText.body),
              if (trailing != null) ...[const SizedBox(width: 8), trailing],
            ],
          ),
        );

    return Scaffold(
      body: ScreenScroll(
        children: [
          Semantics(header: true, child: Text('Profile', style: AppText.title)),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(18)),
                  child: Text(u.initial, style: AppText.custom(22, FontWeight.w800, color: AppColors.accentInk)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(u.displayName, style: AppText.heading),
                      const SizedBox(height: 2),
                      Text('@${u.username}', style: AppText.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                row('Timezone', u.timezone),
                const Divider(),
                row('Check-in reminder', u.checkInReminder ?? 'Off'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
