import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/notice_card.dart';
import '../../../core/widgets/outline_ring.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../../../core/widgets/tag_chip.dart';
import '../data/habit.dart';
import '../data/habit_repository.dart';
import '../providers/habits_providers.dart';

/// Create (`/habits/new`) or edit (`/habits/:id/edit`) a habit (spec §5.2).
class HabitFormScreen extends ConsumerStatefulWidget {
  const HabitFormScreen({super.key, this.habitId});

  final String? habitId;

  @override
  ConsumerState<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends ConsumerState<HabitFormScreen> {
  static const _icons = ['book', 'droplet', 'walk', 'phone-off', 'leaf', 'dumbbell', 'moon', 'heart'];
  static const _colors = ['lavender', 'sky', 'mint', 'rose', 'peach'];
  static const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _unit = TextEditingController();
  String _icon = 'book';
  String _color = 'lavender';
  HabitType _type = HabitType.check;
  int _target = 1;
  ScheduleKind _schedule = ScheduleKind.daily;
  Set<int> _days = {1, 2, 3, 4, 5};
  int _timesPerWeek = 3;
  bool _saving = false;
  bool _loadingInitial = false;
  String? _loadError;
  String? _scheduleError;
  Map<String, String> _serverErrors = const {};
  Habit? _editing;

  @override
  void initState() {
    super.initState();
    final id = widget.habitId;
    if (id == null) return;
    final h = ref.read(habitsProvider.notifier).byId(id);
    if (h != null) {
      _fillFrom(h);
    } else {
      _loadingInitial = true;
      Future.microtask(() => _loadRemote(id));
    }
  }

  void _fillFrom(Habit h) {
    _editing = h;
    _name.text = h.name;
    _unit.text = h.unit ?? '';
    _icon = h.icon;
    _color = h.color;
    _type = h.type;
    _target = h.target;
    _schedule = h.schedule.kind;
    if (h.schedule.kind == ScheduleKind.weekdays) _days = h.schedule.days.toSet();
    _timesPerWeek = h.schedule.timesPerWeek ?? 3;
  }

  Future<void> _loadRemote(String id) async {
    setState(() {
      _loadingInitial = true;
      _loadError = null;
    });
    try {
      final fetched = await ref.read(habitRepositoryProvider).fetchById(id);
      if (!mounted) return;
      ref.read(habitsProvider.notifier).upsertLocal(fetched);
      setState(() {
        _fillFrom(fetched);
        _loadingInitial = false;
      });
    } catch (e) {
      if (mounted) setState(() { _loadingInitial = false; _loadError = '$e'; });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  HabitSchedule get _builtSchedule => switch (_schedule) {
        ScheduleKind.daily => const HabitSchedule.daily(),
        ScheduleKind.weekdays => HabitSchedule.weekdays(_days.toList()..sort()),
        ScheduleKind.timesPerWeek => HabitSchedule.timesPerWeek(_timesPerWeek),
      };

  String? _validateName(String? value) {
    final name = (value ?? '').trim();
    if (name.isEmpty) return 'Give the habit a name.';
    if (name.length > 40) return 'Keep the name under 40 characters.';
    return _serverErrors['name'] ?? _serverErrors['nama'];
  }

  String? _validateUnit(String? value) {
    if (_type != HabitType.check && (value ?? '').trim().isEmpty) return 'Add a unit, e.g. “glasses”.';
    return _serverErrors['unit'];
  }

  Future<void> _save() async {
    setState(() {
      _serverErrors = const {};
      _scheduleError = _schedule == ScheduleKind.weekdays && _days.isEmpty ? 'Pick at least one day.' : null;
    });
    if (!_formKey.currentState!.validate() || _scheduleError != null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    final ctrl = ref.read(habitsProvider.notifier);
    final unit = _type == HabitType.check ? null : _unit.text.trim();
    final target = _type == HabitType.check ? 1 : _target;
    String? error;
    if (_editing case final e?) {
      error = await ctrl.update(Habit(
        id: e.id,
        name: _name.text.trim(),
        icon: _icon,
        color: _color,
        type: _type,
        target: target,
        unit: unit,
        schedule: _builtSchedule,
        reminderTime: e.reminderTime,
        streakBeforeToday: e.streakBeforeToday,
        bestStreak: e.bestStreak,
        rate30: e.rate30,
        history: e.history,
        archived: e.archived,
      ));
    } else {
      error = await ctrl.create(Habit(
        id: '',
        name: _name.text.trim(),
        icon: _icon,
        color: _color,
        type: _type,
        target: target,
        unit: unit,
        schedule: _builtSchedule,
        history: const [null, null, null, null, null, null],
      ));
    }
    if (!mounted) return;
    setState(() => _saving = false);
    if (error != null) {
      if (ctrl.lastFieldErrors.isNotEmpty) {
        setState(() {
          _serverErrors = ctrl.lastFieldErrors;
          _scheduleError = ctrl.lastFieldErrors['schedule'];
        });
        _formKey.currentState!.validate();
      }
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    context.canPop() ? context.pop() : context.go(Routes.habits);
    messenger.showSnackBar(SnackBar(content: Text(_editing == null ? 'Habit created' : 'Changes saved')));
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingInitial || _loadError != null) {
      return Scaffold(
        body: ScreenScroll(children: [
          const BackHeader(title: 'Edit habit', fallbackRoute: Routes.habits),
          if (_loadingInitial)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else ...[
            NoticeCard(colors: StatusColors.danger, text: _loadError!),
            OutlinedButton(onPressed: () => _loadRemote(widget.habitId!), child: const Text('Try again')),
          ],
        ]),
      );
    }
    final palette = HabitPalette.forKey(_color);
    return Scaffold(
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: _buildForm(palette),
      ),
    );
  }

  Widget _buildForm(HabitPalette palette) {
    return ScreenScroll(
        children: [
          BackHeader(title: widget.habitId == null ? 'New habit' : 'Edit habit', fallbackRoute: Routes.habits),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconTile(icon: AppIcons.forKey(_icon), palette: palette),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _name,
                    maxLength: 40,
                    textCapitalization: TextCapitalization.sentences,
                    style: AppText.bodyMedium,
                    validator: _validateName,
                    decoration: const InputDecoration(hintText: 'e.g. Read 20 pages', counterText: ''),
                  ),
                ),
              ],
            ),
          ),
          _Section(
            label: 'Icon and color',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final i in _icons)
                      _Choice(
                        selected: _icon == i,
                        label: 'Icon $i',
                        onTap: () => setState(() => _icon = i),
                        child: IconTile(icon: AppIcons.forKey(i), palette: palette),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final c in _colors) ...[
                      _Choice(
                        selected: _color == c,
                        label: 'Color $c',
                        circle: true,
                        onTap: () => setState(() => _color = c),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: HabitPalette.forKey(c).bg,
                            shape: BoxShape.circle,
                            border: Border.all(color: HabitPalette.forKey(c).fg, width: 2),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                  ],
                ),
              ],
            ),
          ),
          _Section(
            label: 'Type',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  TagChip(label: 'Done / not done', selected: _type == HabitType.check,
                      onTap: () => setState(() => _type = HabitType.check)),
                  TagChip(label: 'Count', selected: _type == HabitType.count, onTap: () => setState(() {
                        _type = HabitType.count;
                        if (_target < 2) _target = 8;
                      })),
                  TagChip(label: 'Minutes', selected: _type == HabitType.duration, onTap: () => setState(() {
                        _type = HabitType.duration;
                        if (_target < 5) _target = 30;
                        if (_unit.text.isEmpty) _unit.text = 'min';
                      })),
                ]),
                if (_type != HabitType.check) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _RoundStep(icon: AppIcons.minus, label: 'Lower target',
                          onTap: _target > 1 ? () => setState(() => _target--) : null),
                      SizedBox(
                        width: 56,
                        child: Text('$_target', textAlign: TextAlign.center,
                            style: AppText.tabular(AppText.custom(17, FontWeight.w700))),
                      ),
                      _RoundStep(icon: AppIcons.plus, label: 'Raise target',
                          onTap: _target < 999 ? () => setState(() => _target++) : null),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _unit,
                          style: AppText.bodyMedium,
                          validator: _validateUnit,
                          decoration: const InputDecoration(hintText: 'unit, e.g. glasses'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          _Section(
            label: 'Schedule',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  TagChip(label: 'Every day', selected: _schedule == ScheduleKind.daily,
                      onTap: () => setState(() => _schedule = ScheduleKind.daily)),
                  TagChip(label: 'Some days', selected: _schedule == ScheduleKind.weekdays,
                      onTap: () => setState(() => _schedule = ScheduleKind.weekdays)),
                  TagChip(label: 'Times a week', selected: _schedule == ScheduleKind.timesPerWeek,
                      onTap: () => setState(() => _schedule = ScheduleKind.timesPerWeek)),
                ]),
                if (_schedule == ScheduleKind.weekdays) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (var d = 1; d <= 7; d++) ...[
                        if (d > 1) const SizedBox(width: 6),
                        Expanded(
                          child: Semantics(
                            button: true,
                            toggled: _days.contains(d),
                            label: ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][d - 1],
                            excludeSemantics: true,
                            child: GestureDetector(
                              onTap: () => setState(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                              child: Container(
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _days.contains(d) ? AppColors.ink : AppColors.bg,
                                  borderRadius: BorderRadius.circular(AppRadius.button),
                                ),
                                child: Text(_dayLetters[d - 1],
                                    style: AppText.custom(14, FontWeight.w700,
                                        color: _days.contains(d) ? AppColors.surface : AppColors.ink)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                if (_schedule == ScheduleKind.timesPerWeek) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _RoundStep(icon: AppIcons.minus, label: 'Fewer times',
                          onTap: _timesPerWeek > 1 ? () => setState(() => _timesPerWeek--) : null),
                      SizedBox(
                        width: 56,
                        child: Text('$_timesPerWeek×', textAlign: TextAlign.center,
                            style: AppText.tabular(AppText.custom(17, FontWeight.w700))),
                      ),
                      _RoundStep(icon: AppIcons.plus, label: 'More times',
                          onTap: _timesPerWeek < 6 ? () => setState(() => _timesPerWeek++) : null),
                      const SizedBox(width: 12),
                      Text('a week', style: AppText.label),
                    ],
                  ),
                ],
                if (_scheduleError != null) ...[
                  const SizedBox(height: 8),
                  Text(_scheduleError!, style: AppText.custom(12, FontWeight.w500, color: AppColors.expenseText)),
                ],
              ],
            ),
          ),
          PrimaryButton(
            label: widget.habitId == null ? 'Create habit' : 'Save changes',
            showCheck: true,
            loading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ],
      );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Text(label, style: AppText.label), const SizedBox(height: 10), child],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.selected,
    required this.label,
    required this.onTap,
    required this.child,
    this.circle = false,
  });

  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: OutlineRing(
              enabled: selected,
              circle: circle,
              radius: AppRadius.tile,
              gap: 2,
              gapColor: AppColors.surface,
              width: 2,
              color: AppColors.ink,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundStep extends StatelessWidget {
  const _RoundStep({required this.icon, required this.label, required this.onTap});

  final String icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: AppColors.line),
          ),
          child: AppIcon(icon, size: 18, strokeWidth: 2.2,
              color: onTap == null ? AppColors.checkOff : AppColors.ink),
        ),
      ),
    );
  }
}

