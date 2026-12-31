import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../data/habit_icons.dart';
import '../data/habit_ideas.dart';
import '../data/habit_repository.dart';
import '../providers/habits_providers.dart';
import 'icon_picker.dart';

/// Create (`/habits/new`) or edit (`/habits/:id/edit`) a habit (spec §5.2).
class HabitFormScreen extends ConsumerStatefulWidget {
  const HabitFormScreen({super.key, this.habitId});

  final String? habitId;

  @override
  ConsumerState<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends ConsumerState<HabitFormScreen> {
  /// Shown in the form itself; the picker has all of them.
  static const _commonIcons = [
    'droplet', 'book', 'walk', 'dumbbell', 'graduation-cap', 'moon', //
    'apple', 'flower-2', 'broom', 'piggy-bank', 'phone-off',
  ];
  static const _countUnits = ['times', 'glasses', 'pages', 'km', 'sets'];
  static const _minutes = [10, 15, 30, 45, 60];
  static const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _unit = TextEditingController();
  final _target = TextEditingController(text: '1');
  String _icon = 'book';

  /// Until someone picks an icon, it follows the name.
  bool _iconPicked = false;
  String _color = 'lavender';
  HabitType _type = HabitType.check;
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
    _fillFields(h);
  }

  void _fillFields(Habit h) {
    _name.text = h.name;
    _unit.text = h.unit ?? '';
    _icon = h.icon;
    _iconPicked = true;
    _color = h.color;
    _type = h.type;
    _target.text = '${h.target}';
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
    _target.dispose();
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
    if ((value ?? '').trim().isEmpty) return 'Add a unit, e.g. “glasses”.';
    return _serverErrors['unit'];
  }

  int get _targetValue => int.tryParse(_target.text) ?? 0;

  String? _validateTarget(String? _) =>
      _targetValue < 1 || _targetValue > 999 ? '1 to 999' : _serverErrors['target'];

  void _setTarget(int value) => setState(() => _target.text = '${value.clamp(1, 999)}');

  void _setType(HabitType type) {
    if (type == _type) return;
    setState(() {
      _type = type;
      _target.text = switch (type) { HabitType.check => '1', HabitType.count => '8', HabitType.duration => '30' };
      _unit.text = type == HabitType.duration ? 'min' : '';
    });
  }

  void _onName(String name) {
    setState(() {
      if (!_iconPicked) _icon = suggestHabitIcon(name)?.key ?? 'book';
    });
  }

  void _pickIcon(String key) => setState(() {
        _icon = key;
        _iconPicked = true;
      });

  Future<void> _openIcons() async {
    FocusScope.of(context).unfocus();
    final key = await showIconPicker(context, selected: _icon, palette: HabitPalette.forKey(_color));
    if (key != null && mounted) _pickIcon(key);
  }

  /// What the habit asks for, in one line.
  String get _summary {
    final goal = switch (_type) {
      HabitType.check => null,
      _ => '${_target.text} ${_unit.text.trim()}'.trim(),
    };
    final when = _schedule == ScheduleKind.weekdays && _days.isEmpty ? 'No days yet' : _builtSchedule.label;
    return [?goal, when == 'Daily' ? 'Every day' : when].join(' · ');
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
    final target = _type == HabitType.check ? 1 : _targetValue;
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
    return Scaffold(
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: ScreenScroll(children: [
          BackHeader(title: widget.habitId == null ? 'New habit' : 'Edit habit', fallbackRoute: Routes.habits),
          if (widget.habitId == null) _ideas(),
          _look(HabitPalette.forKey(_color)),
          _goal(),
          _when(),
        ]),
      ),
      // Here messages appear above it instead of covering the button.
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: _saveBar(),
      ),
    );
  }

  Widget _ideas() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Start from an idea, or make your own', style: AppText.label),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: habitIdeas.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => _Idea(
                habit: habitIdeas[i],
                onTap: () => setState(() {
                  FocusScope.of(context).unfocus();
                  _fillFields(habitIdeas[i]);
                }),
              ),
            ),
          ),
        ],
      );

  Widget _look(HabitPalette palette) {
    final icons = _commonIcons.contains(_icon) ? _commonIcons : [_icon, ..._commonIcons.take(10)];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            color: palette.bg,
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  button: true,
                  label: 'Change icon',
                  excludeSemantics: true,
                  onTap: _openIcons,
                  child: GestureDetector(
                    onTap: _openIcons,
                    child: Container(
                      width: 58,
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: palette.fg, borderRadius: BorderRadius.circular(18)),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                        child: AppIcon(habitIconSvg(_icon), key: ValueKey(_icon), size: 28, color: palette.bg),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _name,
                    maxLength: 40,
                    onChanged: _onName,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.done,
                    style: AppText.custom(17, FontWeight.w700),
                    validator: _validateName,
                    decoration: const InputDecoration(
                      hintText: 'Name your habit',
                      counterText: '',
                      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 17),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text('Icon', style: AppText.label),
                ),
                const SizedBox(height: 6),
                _rows(6, [
                  for (final key in icons)
                    _Choice(
                      selected: _icon == key,
                      label: 'Icon ${habitIcons.where((i) => i.key == key).firstOrNull?.label ?? key}',
                      onTap: () => _pickIcon(key),
                      child: IconTile(icon: habitIconSvg(key), palette: palette),
                    ),
                  _Choice(
                    selected: false,
                    label: 'All icons',
                    onTap: _openIcons,
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.ink,
                        borderRadius: BorderRadius.circular(AppRadius.tile),
                      ),
                      child: Text('All', style: AppText.custom(12, FontWeight.w700, color: AppColors.surface)),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text('Color', style: AppText.label),
                ),
                const SizedBox(height: 6),
                _rows(5, [
                  for (final MapEntry(key: name, value: color) in HabitPalette.byName.entries)
                    _Choice(
                      selected: identical(HabitPalette.forKey(_color), color),
                      label: 'Color $name',
                      circle: true,
                      onTap: () => setState(() => _color = name),
                      child: Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: color.bg, shape: BoxShape.circle),
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(color: color.fg, shape: BoxShape.circle),
                        ),
                      ),
                    ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Equal columns, so the choices line up on any screen width.
  static Widget _rows(int columns, List<Widget> items) => Column(
        spacing: 6,
        children: [
          for (var i = 0; i < items.length; i += columns)
            Row(children: [
              for (var j = i; j < i + columns; j++)
                Expanded(child: j < items.length ? Center(child: items[j]) : const SizedBox()),
            ]),
        ],
      );

  Widget _goal() => _Section(
        label: 'Goal',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: 8,
              children: [
                _GoalType(
                  icon: AppIcons.check,
                  label: 'Yes or no',
                  selected: _type == HabitType.check,
                  onTap: () => _setType(HabitType.check),
                ),
                _GoalType(
                  icon: AppIcons.plus,
                  label: 'Count',
                  selected: _type == HabitType.count,
                  onTap: () => _setType(HabitType.count),
                ),
                _GoalType(
                  icon: habitIconSvg('timer'),
                  label: 'Minutes',
                  selected: _type == HabitType.duration,
                  onTap: () => _setType(HabitType.duration),
                ),
              ],
            ),
            if (_type != HabitType.check) ...[
              const SizedBox(height: 14),
              _targetRow(),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (_type == HabitType.duration)
                    for (final m in _minutes)
                      TagChip(label: '$m min', selected: _targetValue == m, onTap: () => _setTarget(m))
                  else
                    for (final unit in _countUnits)
                      TagChip(
                        label: unit,
                        selected: _unit.text.trim() == unit,
                        onTap: () => setState(() => _unit.text = unit),
                      ),
                ],
              ),
              if (_type == HabitType.duration) ...[
                const SizedBox(height: 10),
                Text('Start a timer from Today, or add minutes by hand.', style: AppText.caption),
              ],
            ],
          ],
        ),
      );

  Widget _targetRow() {
    final step = _type == HabitType.duration ? 5 : 1;
    // Steps of five land on 5, 10, 15 even after typing 12.
    void lower() => _setTarget(((_targetValue - 1) ~/ step) * step);
    void raise() => _setTarget((_targetValue ~/ step + 1) * step);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RoundStep(icon: AppIcons.minus, label: 'Lower target', onTap: _targetValue > 1 ? lower : null),
        const SizedBox(width: 6),
        SizedBox(
          width: 72,
          child: Semantics(
            label: 'Target',
            child: TextFormField(
              key: const ValueKey('target'),
              controller: _target,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
              onChanged: (_) => setState(() {}),
              textAlign: TextAlign.center,
              style: AppText.tabular(AppText.custom(17, FontWeight.w700)),
              validator: _validateTarget,
              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 11)),
            ),
          ),
        ),
        const SizedBox(width: 6),
        _RoundStep(icon: AppIcons.plus, label: 'Raise target', onTap: _targetValue < 999 ? raise : null),
        const SizedBox(width: 12),
        Expanded(
          child: _type == HabitType.duration
              ? Padding(
                  padding: const EdgeInsets.only(top: 13),
                  child: Text('minutes', style: AppText.label),
                )
              : TextFormField(
                  key: const ValueKey('unit'),
                  controller: _unit,
                  maxLength: 20,
                  onChanged: (_) => setState(() {}),
                  style: AppText.bodyMedium,
                  validator: _validateUnit,
                  decoration: const InputDecoration(hintText: 'glasses', counterText: '', errorMaxLines: 2),
                ),
        ),
      ],
    );
  }

  Widget _when() => _Section(
        label: 'Schedule',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              TagChip(
                label: 'Every day',
                selected: _schedule == ScheduleKind.daily,
                onTap: () => setState(() => _schedule = ScheduleKind.daily),
              ),
              TagChip(
                label: 'Some days',
                selected: _schedule == ScheduleKind.weekdays,
                onTap: () => setState(() => _schedule = ScheduleKind.weekdays),
              ),
              TagChip(
                label: 'Times a week',
                selected: _schedule == ScheduleKind.timesPerWeek,
                onTap: () => setState(() => _schedule = ScheduleKind.timesPerWeek),
              ),
            ]),
            if (_schedule == ScheduleKind.weekdays) ...[
              const SizedBox(height: 12),
              Row(
                spacing: 6,
                children: [for (var d = 1; d <= 7; d++) Expanded(child: _day(d))],
              ),
            ],
            if (_schedule == ScheduleKind.timesPerWeek) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  _RoundStep(
                    icon: AppIcons.minus,
                    label: 'Fewer times',
                    onTap: _timesPerWeek > 1 ? () => setState(() => _timesPerWeek--) : null,
                  ),
                  SizedBox(
                    width: 56,
                    child: Text('$_timesPerWeek×',
                        textAlign: TextAlign.center, style: AppText.tabular(AppText.custom(17, FontWeight.w700))),
                  ),
                  _RoundStep(
                    icon: AppIcons.plus,
                    label: 'More times',
                    onTap: _timesPerWeek < 6 ? () => setState(() => _timesPerWeek++) : null,
                  ),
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
      );

  Widget _day(int d) {
    const names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final on = _days.contains(d);
    void toggle() => setState(() {
          on ? _days.remove(d) : _days.add(d);
          _scheduleError = null;
        });
    return Semantics(
      button: true,
      toggled: on,
      label: names[d - 1],
      excludeSemantics: true,
      onTap: toggle,
      child: GestureDetector(
        onTap: toggle,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? AppColors.ink : AppColors.bg,
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          child: Text(_dayLetters[d - 1],
              style: AppText.custom(14, FontWeight.w700, color: on ? AppColors.surface : AppColors.ink)),
        ),
      ),
    );
  }

  /// Always in reach, also above the keyboard.
  Widget _saveBar() => Container(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 14 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_summary, style: AppText.captionStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            PrimaryButton(
              label: widget.habitId == null ? 'Create habit' : 'Save changes',
              showCheck: true,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      );
}

class _Idea extends StatelessWidget {
  const _Idea({required this.habit, required this.onTap});

  final Habit habit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Idea: ${habit.name}',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(7, 0, 14, 0),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                IconTile(
                  icon: habitIconSvg(habit.icon),
                  palette: HabitPalette.forKey(habit.color),
                  size: 34,
                  iconSize: 18,
                  radius: 11,
                ),
                const SizedBox(width: 9),
                Text(habit.name, style: AppText.custom(13, FontWeight.w600)),
              ],
            ),
          ),
        ),
      );
}

class _GoalType extends StatelessWidget {
  const _GoalType({required this.icon, required this.label, required this.selected, required this.onTap});

  final String icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 76,
              decoration: BoxDecoration(
                color: selected ? AppColors.ink : AppColors.bg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppIcon(icon, size: 20, strokeWidth: 2.2, color: selected ? AppColors.accent : AppColors.muted),
                  const SizedBox(height: 7),
                  Text(label,
                      style:
                          AppText.custom(13, FontWeight.w700, color: selected ? AppColors.surface : AppColors.ink)),
                ],
              ),
            ),
          ),
        ),
      );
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
      onTap: onTap,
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
      onTap: onTap,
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

