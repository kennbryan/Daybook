import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/daybook_store.dart';
import '../../../core/router/routes.dart';
import '../../../core/service/notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../../../core/widgets/tag_chip.dart';
import '../data/profile.dart';
import '../providers/profile_providers.dart';

/// Edit display name, timezone, and check-in reminder (`/profile/edit`).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  static const _timezones = ['Asia/Jakarta', 'Asia/Makassar', 'Asia/Jayapura', 'UTC'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late String _timezone;
  late bool _reminderEnabled;
  late TimeOfDay _reminderTime;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _nameCtrl = TextEditingController(text: user.displayName);
    _timezone = user.timezone;
    _reminderEnabled = user.checkInReminder != null && user.checkInReminder!.isNotEmpty;
    _reminderTime = _parseTime(user.checkInReminder) ?? const TimeOfDay(hour: 21, minute: 0);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  static TimeOfDay? _parseTime(String? hhmm) {
    if (hhmm == null || !hhmm.contains(':')) return null;
    final parts = hhmm.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  static String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(context: context, initialTime: _reminderTime);
    if (picked != null && mounted) {
      setState(() => _reminderTime = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final current = ref.read(currentUserProvider);
    final updated = current.copyWith(
      displayName: _nameCtrl.text.trim(),
      timezone: _timezone,
      checkInReminder: _reminderEnabled ? _formatTime(_reminderTime) : null,
      clearCheckInReminder: !_reminderEnabled,
    );

    final messenger = ScaffoldMessenger.of(context);
    final error = await ref.read(profileControllerProvider.notifier).save(updated);
    if (!mounted) return;

    if (error != null) {
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    // The profile change also reaches the scheduler; this waits for its answer.
    final reminderWorks =
        ref.read(daybookStoreProvider) == null ||
        await ref.read(reminderSchedulerProvider).apply(updated.checkInReminder);
    if (!mounted) return;
    setState(() => _saving = false);

    context.canPop() ? context.pop() : context.go(Routes.profile);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          reminderWorks
              ? 'Profile updated'
              : 'Saved, but the reminder can’t be shown. Allow notifications for Daybook in your phone’s settings.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Username and time zone belong to an account.
    final username = ref.watch(currentUserProvider.select((u) => u.username));
    final isLocal = ref.watch(isLocalProfileProvider);
    final zones = _timezones.contains(_timezone) ? _timezones : [..._timezones, _timezone];

    return Scaffold(
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: ScreenScroll(
          children: [
            const BackHeader(title: 'Edit profile', fallbackRoute: Routes.profile),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Display name', style: AppText.label),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _nameCtrl,
                    maxLength: 50,
                    textCapitalization: TextCapitalization.words,
                    style: AppText.bodyMedium,
                    decoration: const InputDecoration(hintText: 'Your name', counterText: ''),
                    validator: (v) => (v ?? '').trim().length < 2 ? 'Enter at least 2 characters.' : null,
                  ),
                  if (!isLocal) ...[
                    const SizedBox(height: 12),
                    Text('Username', style: AppText.label),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(16)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('@$username',
                                style: AppText.bodyMedium.copyWith(color: AppColors.muted),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                          ),
                          const AppIcon(AppIcons.lock, size: 17, color: AppColors.muted),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text("Your username can't be changed.", style: AppText.caption),
                  ],
                ],
              ),
            ),
            if (!isLocal)
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Timezone', style: AppText.label),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final tz in zones)
                          TagChip(label: tz, selected: _timezone == tz, onTap: () => setState(() => _timezone = tz)),
                      ],
                    ),
                  ],
                ),
              ),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Check-in reminder', style: AppText.body),
                            const SizedBox(height: 2),
                            Text('Daily gentle reminder', style: AppText.caption),
                          ],
                        ),
                      ),
                      Switch.adaptive(value: _reminderEnabled, onChanged: (v) => setState(() => _reminderEnabled = v)),
                    ],
                  ),
                  if (_reminderEnabled) ...[
                    const Divider(),
                    InkWell(
                      onTap: _pickReminderTime,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Expanded(child: Text('Reminder time', style: AppText.label)),
                            Text(_formatTime(_reminderTime), style: AppText.tabular(AppText.body)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            PrimaryButton(label: 'Save changes', showCheck: true, loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
