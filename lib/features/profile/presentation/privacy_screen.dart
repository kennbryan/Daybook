import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/cloud_account.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../data/privacy_policy.dart';

/// The privacy policy, readable without internet.
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: ScreenScroll(
          children: [
            const BackHeader(title: 'Privacy policy', fallbackRoute: Routes.profile),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Last updated $privacyUpdated', style: AppText.caption),
                  for (final (title, text) in privacyPolicy(firebase: ref.watch(cloudAccountProvider) != null)) ...[
                    const SizedBox(height: 16),
                    Semantics(header: true, child: Text(title, style: AppText.custom(15, FontWeight.w700))),
                    const SizedBox(height: 4),
                    Text(text, style: AppText.custom(14, FontWeight.w500, color: AppColors.muted, height: 1.5)),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
}
