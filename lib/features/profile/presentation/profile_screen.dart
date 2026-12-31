import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/account_sync.dart';
import '../../../core/data/cloud_account.dart';
import '../../../core/data/daybook_store.dart';
import '../../../core/network/api_config.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../../../core/widgets/status_pill.dart';
import '../../auth/presentation/finish_sign_in.dart';
import '../../auth/providers/auth_providers.dart';
import '../../check_in/data/journal_repository.dart';
import '../../check_in/providers/check_in_providers.dart';
import '../../habits/providers/habits_providers.dart';
import '../data/profile.dart';
import '../providers/profile_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(currentUserProvider);
    final auth = ref.watch(authProvider);
    final isLocal = ref.watch(isLocalProfileProvider);
    // The number of check-ins changes together with today's.
    ref.watch(todayJournalProvider);
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final cloud = ref.watch(cloudAccountProvider);
    final profileState = ref.watch(profileControllerProvider);

    Future<void> refreshProfile() async {
      final error = await ref.read(profileControllerProvider.notifier).refresh();
      if (error == null && cloud != null) await ref.read(accountSyncProvider.notifier).run();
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
            'You will need your password to sign in again on this phone.',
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
      final messenger = ScaffoldMessenger.of(context);
      await ref.read(authProvider.notifier).logout();
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Signed out')));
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
                  child: u.initial.isEmpty
                      ? const AppIcon(AppIcons.user, size: 26, color: AppColors.accentInk)
                      : Text(u.initial, style: AppText.custom(22, FontWeight.w800, color: AppColors.accentInk)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        u.displayName.isEmpty ? 'Add your name' : u.displayName,
                        style: AppText.heading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isLocal
                            ? 'Your data stays on this phone'
                            : u.email != null
                                ? '@${u.username} · ${u.email}'
                                : '@${u.username}',
                        style: AppText.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      StatusPill(
                        text: auth.isAuthenticated
                            ? 'Signed in'
                            : isLocal
                                ? 'No account'
                                : 'Demo mode',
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
                if (isLocal) ...[
                  row('Active habits', '${ref.watch(activeHabitsProvider).length}'),
                  const Divider(),
                  row('Check-ins', '${ref.watch(journalRepositoryProvider).count}'),
                ] else
                  row('Timezone', u.timezone),
                const Divider(),
                row('Check-in reminder', u.checkInReminder ?? 'Off'),
                if (!isLocal) ...[
                  if (auth.isAuthenticated) ...[
                    const Divider(),
                    if (cloud == null)
                      row('Cloud backup', ref.watch(accountSyncProvider) ? 'On' : 'Off')
                    else
                      row('Cloud sync', ref.watch(accountSyncProvider) ? 'Up to date' : 'Waiting for internet'),
                  ],
                  if (!kReleaseMode && cloud == null) ...[
                    const Divider(),
                    row('Server', baseUrl),
                  ],
                ],
              ],
            ),
          ),
          if (!auth.isAuthenticated) ...[
            // Without a usable server there is nothing to sign in to.
            if (ref.watch(accountsAvailableProvider))
              PrimaryButton(
                label: 'Sign in or create account',
                onPressed: () => context.push(Routes.login),
              ),
          ] else ...[
            if (ref.read(accountSyncProvider.notifier).phoneData != null)
              PrimaryButton(
                label: 'Add data from this phone',
                onPressed: () => showMovePhoneData(context),
              ),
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
            Center(
              child: TextButton(
                onPressed: () => showDialog<void>(context: context, builder: (_) => const _DeleteAccountDialog()),
                child: Text('Delete account', style: AppText.custom(14, FontWeight.w700, color: AppColors.expenseText)),
              ),
            ),
          ],
          // The sample-data demo stores nothing.
          if (isLocal || auth.isAuthenticated)
            Center(
              child: TextButton(
                onPressed: () => context.push(Routes.privacy),
                child: Text('Privacy policy', style: AppText.label),
              ),
            ),
        ],
      ),
    );
  }
}

/// Asks for the password again before deleting everything.
class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final messenger = ScaffoldMessenger.of(context);
    final auth = ref.read(authProvider.notifier);
    setState(() => _busy = true);
    final error = await auth.deleteAccount(_password.text);
    // No error means the account is gone. The sign-in screen may already have
    // replaced this dialog.
    if (error == null) {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) Navigator.pop(context);
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Account deleted')));
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
        title: Text('Delete your account?', style: AppText.heading),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your habits, history and check-ins are deleted for good. Enter your password to confirm.',
              style: AppText.custom(14, FontWeight.w500, color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              style: AppText.bodyMedium,
              decoration: InputDecoration(hintText: 'Password', errorText: _error),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text('Cancel', style: AppText.body),
          ),
          TextButton(
            onPressed: _busy ? null : _delete,
            child: Text('Delete', style: AppText.custom(15, FontWeight.w700, color: AppColors.expenseText)),
          ),
        ],
      );
}
