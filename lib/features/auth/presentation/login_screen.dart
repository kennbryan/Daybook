import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/notice_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../providers/auth_providers.dart';

/// Combined Sign in & Create account screen (PAB P14).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _isRegister = false;
  bool _obscurePassword = true;
  bool _submitting = false;
  Map<String, String> _serverErrors = const {};

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _toggleMode() {
    setState(() {
      _isRegister = !_isRegister;
      _serverErrors = const {};
    });
  }

  Future<void> _submit() async {
    setState(() => _serverErrors = const {});
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    final messenger = ScaffoldMessenger.of(context);
    final ctrl = ref.read(authProvider.notifier);

    try {
      if (_isRegister) {
        await ctrl.register(
          displayName: _nameCtrl.text.trim(),
          username: _usernameCtrl.text.trim().toLowerCase(),
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
      } else {
        await ctrl.login(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
      }
      if (!mounted) return;
      final user = ref.read(authProvider).user;
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go(Routes.today);
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _isRegister
                ? 'Account created. Welcome, ${user?.firstName ?? 'there'}!'
                : 'Welcome back, ${user?.firstName ?? 'there'}',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _serverErrors = e.fieldErrors);
      _formKey.currentState!.validate();
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final canPop = context.canPop();

    return Scaffold(
      body: ScreenScroll(
        children: [
          if (canPop)
            BackHeader(
              title: _isRegister ? 'Create account' : 'Sign in',
              fallbackRoute: Routes.profile,
            )
          else
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const AppIcon(AppIcons.sun, size: 22, color: AppColors.accentInk),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(header: true, child: Text('Daybook', style: AppText.titleSm)),
                      Text(
                        _isRegister ? 'Create your account' : 'Sign in to sync your habits',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          if (auth.sessionExpired)
            const NoticeCard(
              colors: StatusColors.noticeWarning,
              icon: AppIcons.lock,
              text: 'Your session expired. Please sign in again.',
            ),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteractionIfError,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isRegister) ...[
                    Text('Display name', style: AppText.label),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      style: AppText.bodyMedium,
                      decoration: const InputDecoration(hintText: 'e.g. Ghilman Faza'),
                      validator: (v) {
                        final text = (v ?? '').trim();
                        if (text.length < 2) return 'Enter at least 2 characters.';
                        return _serverErrors['displayName'] ?? _serverErrors['name'];
                      },
                    ),
                    const SizedBox(height: 12),
                    Text('Username', style: AppText.label),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _usernameCtrl,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.newUsername],
                      style: AppText.bodyMedium,
                      decoration: const InputDecoration(hintText: 'e.g. ghilman', prefixText: '@'),
                      validator: (v) {
                        final text = (v ?? '').trim().toLowerCase();
                        if (text.length < 3) return 'Username must be at least 3 characters.';
                        if (!RegExp(r'^[a-z0-9_]+$').hasMatch(text)) {
                          return 'Use letters, numbers, or underscores only.';
                        }
                        return _serverErrors['username'];
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text('Email', style: AppText.label),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    style: AppText.bodyMedium,
                    decoration: const InputDecoration(hintText: 'you@example.com'),
                    validator: (v) {
                      final text = (v ?? '').trim();
                      if (text.isEmpty || !text.contains('@') || !text.contains('.')) {
                        return 'Enter a valid email address.';
                      }
                      return _serverErrors['email'];
                    },
                  ),
                  const SizedBox(height: 12),
                  Text('Password', style: AppText.label),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _passwordCtrl,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: _isRegister
                        ? const [AutofillHints.newPassword]
                        : const [AutofillHints.password],
                    onFieldSubmitted: (_) => _submitting ? null : _submit(),
                    style: AppText.bodyMedium,
                    decoration: InputDecoration(
                      hintText: 'At least 8 characters',
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        icon: AppIcon(
                          _obscurePassword ? AppIcons.eye : AppIcons.eyeOff,
                          size: 19,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                    validator: (v) {
                      final text = v ?? '';
                      if (text.length < 8) return 'Password must be at least 8 characters.';
                      return _serverErrors['password'];
                    },
                  ),
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: _isRegister ? 'Create account' : 'Sign in',
                    loading: _submitting,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
          Center(
            child: TextButton(
              onPressed: _submitting ? null : _toggleMode,
              child: Text(
                _isRegister ? 'Already have an account? Sign in' : "Don't have an account? Create one",
                style: AppText.body,
              ),
            ),
          ),
          Center(
            child: Text(
              'Server: $baseUrl',
              style: AppText.tiny,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
