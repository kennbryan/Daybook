// Small rounded status label.
//
//   StatusPill(text: 'Confirmed', colors: StatusColors.info)

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.text, required this.colors});

  final String text;
  final StatusColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(text, style: AppText.custom(11, FontWeight.w700, color: colors.fg)),
    );
  }
}
