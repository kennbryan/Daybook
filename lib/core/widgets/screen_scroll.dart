// Standard tab-screen body: SafeArea + scroll + 20/22/14 padding + 12 gaps.
//
//   ScreenScroll(children: [header, card, card])

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import 'app_icon.dart';

class ScreenScroll extends StatelessWidget {
  const ScreenScroll({super.key, required this.children, this.gap = AppSpace.sectionGap, this.onRefresh});

  final List<Widget> children;
  final double gap;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final scroll = SingleChildScrollView(
      physics: onRefresh != null ? const AlwaysScrollableScrollPhysics() : null,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screenH,
        AppSpace.screenTop,
        AppSpace.screenH,
        AppSpace.screenBottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            children[i],
          ],
        ],
      ),
    );
    return SafeArea(
      bottom: false,
      child: onRefresh == null
          ? scroll
          : RefreshIndicator(onRefresh: onRefresh!, color: AppColors.ink, backgroundColor: AppColors.surface, child: scroll),
    );
  }
}

/// Header for pushed screens: back button · title · optional trailing widget.
class BackHeader extends StatelessWidget {
  const BackHeader({super.key, required this.title, required this.fallbackRoute, this.trailing});

  final String title;

  /// Where "back" goes when there is nothing to pop (e.g. deep link).
  final String fallbackRoute;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        HeaderButton(
          semanticLabel: 'Back',
          onTap: () => context.canPop() ? context.pop() : context.go(fallbackRoute),
          child: const AppIcon(AppIcons.chevronLeft, size: 18, strokeWidth: 2, color: AppColors.ink),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: AppText.titleSm, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 10), trailing!],
      ],
    );
  }
}

/// Square-ish 44px header button (white with line border, or dark).
class HeaderButton extends StatelessWidget {
  const HeaderButton({
    super.key,
    required this.onTap,
    required this.semanticLabel,
    this.child,
    this.dark = false,
    this.padding = EdgeInsets.zero,
    this.width = 44,
  });

  final VoidCallback onTap;
  final String semanticLabel;
  final Widget? child;
  final bool dark;
  final EdgeInsets padding;

  /// null = size to content.
  final double? width;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 44,
          width: width,
          padding: padding,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: dark ? AppColors.ink : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: dark ? null : Border.all(color: AppColors.line),
          ),
          child: child,
        ),
      ),
    );
  }
}
