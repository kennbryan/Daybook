// Fallback screen for unknown routes.
//
//   ComingSoonScreen(title: 'Not found', fallbackRoute: '/today')

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_card.dart';
import 'screen_scroll.dart';

class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({
    super.key,
    required this.title,
    required this.fallbackRoute,
    this.message = 'This screen is planned in the spec but not designed yet.',
  });

  final String title;
  final String fallbackRoute;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenScroll(
        children: [
          BackHeader(title: title, fallbackRoute: fallbackRoute),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Text(message, style: AppText.custom(14, FontWeight.w500, color: AppColors.muted, height: 1.45)),
          ),
        ],
      ),
    );
  }
}
