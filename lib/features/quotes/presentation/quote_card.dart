import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_icon.dart';
import '../data/quote.dart';
import '../data/quote_repository.dart';

/// "Quote of the day" card on Today, loaded from the DummyJSON public API.
class QuoteOfTheDayCard extends ConsumerWidget {
  const QuoteOfTheDayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quote = ref.watch(quoteOfTheDayProvider);

    return Semantics(
      label: 'Quote of the day',
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.smallCard),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const AppIcon(AppIcons.sparkle, size: 15, strokeWidth: 2.2, color: AppColors.accentInk),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text('Quote of the day', style: AppText.custom(13, FontWeight.w700))),
                if (quote.hasValue)
                  Text('#${quote.value!.id}', style: AppText.tabular(AppText.tiny)),
              ],
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: switch (quote) {
                AsyncData(:final value) => _QuoteBody(key: ValueKey(value.id), quote: value),
                AsyncError() => _Error(onRetry: () => ref.invalidate(quoteOfTheDayProvider)),
                _ => const _Loading(),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _QuoteBody extends StatelessWidget {
  const _QuoteBody({super.key, required this.quote});

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '“${quote.text}”',
          style: AppText.custom(16, FontWeight.w600, height: 1.4, ls: -0.16),
        ),
        const SizedBox(height: 8),
        Text('— ${quote.author}', style: AppText.captionStrong),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    Widget bar(double widthFactor) => FractionallySizedBox(
          widthFactor: widthFactor,
          child: Container(
            height: 14,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(color: AppColors.lineSoft, borderRadius: BorderRadius.circular(7)),
          ),
        );
    return Semantics(
      label: 'Loading quote',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [bar(1), bar(0.8), bar(0.35)],
      ),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text("Couldn't load today's quote. Check your connection.",
              style: AppText.custom(13, FontWeight.w500, color: AppColors.muted, height: 1.4)),
        ),
        const SizedBox(width: 8),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    );
  }
}
