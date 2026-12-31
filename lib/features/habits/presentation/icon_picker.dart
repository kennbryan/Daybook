import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/icon_tile.dart';
import '../../../core/widgets/outline_ring.dart';
import '../../../core/widgets/tag_chip.dart';
import '../data/habit_icons.dart';

/// Every habit icon, by group and searchable. Returns the chosen key.
Future<String?> showIconPicker(BuildContext context, {required String selected, required HabitPalette palette}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _IconPicker(selected: selected, palette: palette),
    );

class _IconPicker extends StatefulWidget {
  const _IconPicker({required this.selected, required this.palette});

  final String selected;
  final HabitPalette palette;

  @override
  State<_IconPicker> createState() => _IconPickerState();
}

class _IconPickerState extends State<_IconPicker> {
  static final _groups = {for (final icon in habitIcons) icon.group}.toList();

  String _query = '';
  String? _group;

  @override
  Widget build(BuildContext context) {
    final searching = _query.trim().isNotEmpty;
    final found = [
      for (final icon in habitIcons)
        if (searching ? icon.matches(_query) : _group == null || icon.group == _group) icon,
    ];
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: media.size.height * 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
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
                  Semantics(header: true, child: Text('Choose an icon', style: AppText.titleSm)),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (text) => setState(() => _query = text),
                    textInputAction: TextInputAction.search,
                    style: AppText.bodyMedium,
                    decoration: const InputDecoration(
                      hintText: 'Search, e.g. swim or renang',
                      prefixIconConstraints: BoxConstraints(minWidth: 38, minHeight: 38),
                      prefixIcon: Padding(
                        padding: EdgeInsets.only(left: 12, right: 6),
                        child: AppIcon(AppIcons.search, size: 17, color: AppColors.muted),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!searching)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  spacing: 6,
                  children: [
                    TagChip(label: 'All', selected: _group == null, onTap: () => setState(() => _group = null)),
                    for (final group in _groups)
                      TagChip(label: group, selected: _group == group, onTap: () => setState(() => _group = group)),
                  ],
                ),
              ),
            Expanded(
              child: found.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text('No icon found. Try another word.', style: AppText.label),
                    )
                  : CustomScrollView(
                      // Starts at the top again for another group or search.
                      key: ValueKey((_group, _query)),
                      slivers: [
                        for (final group in _groups)
                          if (found.any((icon) => icon.group == group)) ...[
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                                child: Text(group, style: AppText.label),
                              ),
                            ),
                            _grid([
                              for (final icon in found)
                                if (icon.group == group) icon,
                            ]),
                          ],
                        SliverToBoxAdapter(child: SizedBox(height: 20 + media.padding.bottom)),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(List<HabitIcon> icons) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 82, mainAxisExtent: 84),
          itemCount: icons.length,
          itemBuilder: (context, i) {
            final icon = icons[i];
            void pick() => Navigator.pop(context, icon.key);
            return Semantics(
              button: true,
              selected: icon.key == widget.selected,
              label: 'Icon ${icon.label}',
              excludeSemantics: true,
              onTap: pick,
              child: GestureDetector(
                onTap: pick,
                behavior: HitTestBehavior.opaque,
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    OutlineRing(
                      enabled: icon.key == widget.selected,
                      radius: AppRadius.tile,
                      gap: 2,
                      gapColor: AppColors.surface,
                      color: AppColors.ink,
                      child: IconTile(icon: icon.svg, palette: widget.palette, size: 46, iconSize: 23),
                    ),
                    const SizedBox(height: 6),
                    Text(icon.label,
                        style: AppText.tiny, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            );
          },
        ),
      );
}
