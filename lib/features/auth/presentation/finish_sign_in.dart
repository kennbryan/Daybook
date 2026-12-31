import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/account_sync.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';

/// Leaves the sign-in screens. Offers to add what was entered without an account.
Future<void> finishSignIn(BuildContext context, WidgetRef ref, String message) async {
  final messenger = ScaffoldMessenger.of(context);
  if (ref.read(accountSyncProvider.notifier).phoneData != null) await showMovePhoneData(context);
  if (!context.mounted) return;
  if (context.canPop()) {
    context.pop(true);
  } else {
    context.go(Routes.today);
  }
  messenger.showSnackBar(SnackBar(content: Text(message)));
}

Future<void> showMovePhoneData(BuildContext context) =>
    showDialog<void>(context: context, barrierDismissible: false, builder: (_) => const _MovePhoneDataDialog());

class _MovePhoneDataDialog extends ConsumerStatefulWidget {
  const _MovePhoneDataDialog();

  @override
  ConsumerState<_MovePhoneDataDialog> createState() => _MovePhoneDataDialogState();
}

class _MovePhoneDataDialogState extends ConsumerState<_MovePhoneDataDialog> {
  late final String _what = _describe(ref.read(accountSyncProvider.notifier).phoneData);
  bool _busy = false;
  String? _error;

  static String _describe(({int habits, int checkIns})? data) {
    String count(int n, String one) => '$n $one${n == 1 ? '' : 's'}';
    return [
      if (data != null && data.habits > 0) count(data.habits, 'habit'),
      if (data != null && data.checkIns > 0) count(data.checkIns, 'check-in'),
    ].join(' and ');
  }

  Future<void> _add() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await ref.read(accountSyncProvider.notifier).movePhoneData();
    if (!mounted) return;
    if (error == null) return Navigator.pop(context);
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_busy,
        child: AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
          title: Text('Add your data to this account?', style: AppText.heading),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'You have $_what on this phone. Add them to your account to keep using them here and on other '
                'phones. If you skip this, you can still add them later from Profile.',
                style: AppText.custom(14, FontWeight.w500, color: AppColors.muted, height: 1.4),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: AppText.custom(14, FontWeight.w600, color: AppColors.expenseText, height: 1.4)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: Text('Not now', style: AppText.body),
            ),
            TextButton(
              onPressed: _busy ? null : _add,
              child: Text(_busy ? 'Adding…' : 'Add', style: AppText.custom(15, FontWeight.w700)),
            ),
          ],
        ),
      );
}
