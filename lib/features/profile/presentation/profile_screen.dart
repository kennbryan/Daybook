import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_config.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../../../core/widgets/status_pill.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/profile.dart';
import '../providers/profile_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(currentUserProvider);
    final auth = ref.watch(authProvider);
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final profileState = ref.watch(profileControllerProvider);

    Future<void> refreshProfile() async {
      final error = await ref.read(profileControllerProvider.notifier).refresh();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'Profile synced')),
      );
    }

    Future<void> confirmLogout() async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
          title: Text('Sign out?', style: AppText.heading),
          content: Text(
            'Your saved token will be removed from this device.',
            style: AppText.custom(14, FontWeight.w500, color: AppColors.muted, height: 1.4),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel', style: AppText.body)),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text('Sign out', style: AppText.custom(15, FontWeight.w700, color: AppColors.expenseText)),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      await ref.read(authProvider.notifier).logout();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Signed out')));
    }

    Widget row(String label, String value, {Widget? trailing}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Text(label, style: AppText.label),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body,
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing],
            ],
          ),
        );

    return Scaffold(
      body: ScreenScroll(
        children: [
          Row(
            children: [
              Expanded(child: Semantics(header: true, child: Text('Profile', style: AppText.title))),
              HeaderButton(
                width: null,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                semanticLabel: 'Edit profile',
                onTap: () => context.push(Routes.profileEdit),
                child: Text('Edit', style: AppText.custom(14, FontWeight.w700)),
              ),
            ],
          ),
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
                      Text(u.displayName, style: AppText.heading, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(
                        u.email != null ? '@${u.username} · ${u.email}' : '@${u.username}',
                        style: AppText.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      StatusPill(
                        text: auth.isAuthenticated ? 'Signed in' : 'Demo mode',
                        colors: auth.isAuthenticated ? StatusColors.success : StatusColors.info,
                      ),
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
                const Divider(),
                row('Server', baseUrl),
              ],
            ),
          ),
          if (!auth.isAuthenticated)
            PrimaryButton(
              label: 'Sign in or create account',
              onPressed: () => context.push(Routes.login),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: profileState.isLoading ? null : refreshProfile,
                    child: Text(profileState.isLoading ? 'Syncing…' : 'Sync profile'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: confirmLogout,
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.expenseText),
                    child: const Text('Sign out'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
