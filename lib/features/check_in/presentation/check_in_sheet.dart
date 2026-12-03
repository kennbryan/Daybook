import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/mood_picker.dart';
import '../../../core/widgets/notice_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/segmented_numbers.dart';
import '../../../core/widgets/sleep_stepper.dart';
import '../../../core/widgets/tag_chip.dart';
import '../data/journal.dart';
import '../providers/check_in_providers.dart';

/// Opens the check-in as a modal bottom sheet (~96% of the screen).
Future<void> showCheckInSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const CheckInSheet(),
    );

class CheckInSheet extends ConsumerStatefulWidget {
  const CheckInSheet({super.key});

  @override
  ConsumerState<CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends ConsumerState<CheckInSheet> {
  late final TextEditingController _note;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(text: ref.read(checkInProvider).note);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await ref.read(checkInProvider.notifier).save();
    if (!mounted) return;
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    _close();
    messenger.showSnackBar(const SnackBar(content: Text('Check-in saved')));
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(checkInProvider);
    final ctrl = ref.read(checkInProvider.notifier);
    final showNudge = ref.watch(moodNudgeVisibleProvider);
    final now = ref.watch(clockProvider)();
    final media = MediaQuery.of(context);
    final height = media.size.height * (812 / 844);

    return Semantics(
      label: 'Daily check-in',
      container: true,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(now),
                      const SizedBox(height: 12),
                      MoodPicker(value: draft.mood, onChanged: ctrl.setMood),
                      const SizedBox(height: 12),
                      _Labeled(
                        label: 'Energy',
                        child: SegmentedNumbers(
                          value: draft.energy,
                          onChanged: ctrl.setEnergy,
                          semanticLabel: 'Energy',
                        ),
                      ),
                      const SizedBox(height: 12),
                      SleepStepper(hours: draft.sleepHours, onChanged: ctrl.setSleep),
                      const SizedBox(height: 12),
                      _Labeled(
                        label: 'What filled your day?',
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final t in checkInTags.entries)
                              TagChip(
                                label: t.value,
                                selected: draft.tags.contains(t.key),
                                onTap: () => ctrl.toggleTag(t.key),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _Labeled(
                        label: 'Note (only you can see this)',
                        gap: 6,
                        child: TextField(
                          controller: _note,
                          onChanged: ctrl.setNote,
                          minLines: 2,
                          maxLines: 2,
                          maxLength: 1000,
                          textCapitalization: TextCapitalization.sentences,
                          style: AppText.bodyMedium,
                          decoration: const InputDecoration(
                            hintText: 'Anything worth remembering?',
                            counterText: '',
                          ),
                        ),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOut,
                        alignment: Alignment.topCenter,
                        child: showNudge
                            ? Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: NoticeCard(
                                  colors: StatusColors.noticeGood,
                                  icon: AppIcons.walk,
                                  iconColor: HabitPalette.mint.fg,
                                  text: 'Rough day? A walk usually lifts your mood by about '
                                      '$moodBoosterDiff. Even 10 minutes counts.',
                                ),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      const Spacer(),
                      const SizedBox(height: 12),
                      PrimaryButton(
                        label: 'Save check-in',
                        showCheck: true,
                        loading: draft.saving,
                        onPressed: draft.canSave ? _save : null,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(DateTime now) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(Fmt.longDay(now), style: AppText.custom(13, FontWeight.w500, color: AppColors.muted)),
              const SizedBox(height: 2),
              Semantics(header: true, child: Text('How was today?', style: AppText.titleSm)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: 'Close',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: _close,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(AppRadius.button),
              ),
              child: const AppIcon(AppIcons.close, size: 18, strokeWidth: 2.2, color: AppColors.ink),
            ),
          ),
        ),
      ],
    );
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled({required this.label, required this.child, this.gap = 8});

  final String label;
  final Widget child;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: AppText.label),
        SizedBox(height: gap),
        child,
      ],
    );
  }
}
