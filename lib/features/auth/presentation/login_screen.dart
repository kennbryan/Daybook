import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/cloud_account.dart';
import '../../../core/data/daybook_store.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/password.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/daybook_mark.dart';
import '../../../core/widgets/hero_card.dart';
import '../../../core/widgets/notice_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../providers/auth_providers.dart';
import 'finish_sign_in.dart';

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
  void initState() {
    super.initState();
    ref.read(cloudAccountProvider)?.prepare();
  }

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

  Future<void> _forgotPassword() async {
    final signedIn = await context.push<bool>(Routes.resetPassword, extra: _emailCtrl.text.trim());
    if (signedIn != true || !mounted) return;
    context.canPop() ? context.pop(true) : context.go(Routes.today);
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
      final name = user?.firstName ?? 'there';
      setState(() => _submitting = false);
      await finishSignIn(context, ref, _isRegister ? 'Account created. Welcome, $name!' : 'Welcome back, $name');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _serverErrors = e.fieldErrors);
      _formKey.currentState!.validate();
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      // For example a web page instead of JSON from a wrong server address.
      messenger.showSnackBar(const SnackBar(content: Text('Something went wrong. Try again later.')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final baseUrl = ref.watch(apiBaseUrlProvider);
    final canPop = context.canPop();
    final available = ref.watch(accountsAvailableProvider);
    final hasLocalHabits = ref.watch(daybookStoreProvider)?.habits.isNotEmpty ?? false;

    return Scaffold(
      body: ScreenScroll(
        children: [
          if (canPop)
            BackHeader(
              title: _isRegister ? 'Create account' : 'Sign in',
              fallbackRoute: Routes.profile,
            )
          else
            HeroCard(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const DaybookMark(size: 60),
                  const SizedBox(height: 10),
                  Semantics(
                    header: true,
                    child: Text('Daybook', style: AppText.custom(30, FontWeight.w800, color: AppColors.textOnInk, ls: -0.8)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isRegister ? 'Create your account' : 'Sign in to sync your habits',
                    style: AppText.custom(14, FontWeight.w500, color: AppColors.mutedOnInk),
                  ),
                ],
              ),
            ),
          if (auth.sessionExpired)
            const NoticeCard(
              colors: StatusColors.noticeWarning,
              icon: AppIcons.lock,
              text: 'Your session expired. Please sign in again.',
            ),
          if (!available)
            const NoticeCard(
              colors: StatusColors.noticeWarning,
              icon: AppIcons.lock,
              text: "Accounts aren't available in this version. Your habits are saved on this phone.",
            )
          else if (hasLocalHabits)
            const NoticeCard(
              colors: StatusColors.noticeGood,
              text: 'After signing in, you can add the habits on this phone to your account.',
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
                        if (text.length > 50) return 'Use at most 50 characters.';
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
                      decoration: const InputDecoration(
                        hintText: 'e.g. ghilman',
                        prefixText: '@',
                        helperText: "Choose well: you can't change it later.",
                      ),
                      validator: (v) {
                        final text = (v ?? '').trim().toLowerCase();
                        if (text.length < 3) return 'Username must be at least 3 characters.';
                        if (text.length > 30) return 'Use at most 30 characters.';
                        if (!RegExp(r'^[a-z0-9_]+$').hasMatch(text)) {
                          return 'Use letters, numbers, or underscores only.';
                        }
                        return _serverErrors['username'];
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  // The identifiers let Firebase Test Lab sign in.
                  Text('Email', style: AppText.label),
                  const SizedBox(height: 6),
                  Semantics(
                    identifier: 'email',
                    child: TextFormField(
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
                  ),
                  const SizedBox(height: 12),
                  Text('Password', style: AppText.label),
                  const SizedBox(height: 6),
                  Semantics(
                    identifier: 'password',
                    child: TextFormField(
                      controller: _passwordCtrl,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: _isRegister
                          ? const [AutofillHints.newPassword]
                          : const [AutofillHints.password],
                      onFieldSubmitted: (_) => _submitting || !available ? null : _submit(),
                      style: AppText.bodyMedium,
                      decoration: InputDecoration(
                        hintText: 'At least 8 characters',
                        helperText: _isRegister ? passwordRules : null,
                        helperMaxLines: 3,
                        errorMaxLines: 3,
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
                        // Older passwords may be simpler, so signing in only checks the length.
                        final problem = _isRegister
                            ? passwordProblem(text)
                            : text.length < 8
                                ? 'Password must be at least 8 characters.'
                                : null;
                        if (problem != null) return problem;
                        return _serverErrors['password'];
                      },
                    ),
                  ),
                  if (!_isRegister && available)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _submitting ? null : _forgotPassword,
                        child: Text('Forgot password?', style: AppText.label),
                      ),
                    )
                  else
                    const SizedBox(height: 18),
                  Semantics(
                    identifier: 'sign_in',
                    child: PrimaryButton(
                      label: _isRegister ? 'Create account' : 'Sign in',
                      loading: _submitting,
                      onPressed: available ? _submit : null,
                    ),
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
            child: TextButton(
              onPressed: () => context.push(Routes.privacy),
              child: Text('Privacy policy', style: AppText.label),
            ),
          ),
          // Only useful while developing.
          if (!kReleaseMode && ref.watch(cloudAccountProvider) == null)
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
