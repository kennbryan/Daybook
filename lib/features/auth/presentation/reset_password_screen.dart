import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/password.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/screen_scroll.dart';
import '../data/auth_repository.dart';
import '../providers/auth_providers.dart';
import 'finish_sign_in.dart';

/// Chooses a new password with a code sent by email.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, this.email = ''});

  final String email;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();

  bool _sent = false;
  bool get _byLink => ref.read(authRepositoryProvider).resetsByLink;

  /// The email holds a code to enter here.
  bool get _codeSent => _sent && !_byLink;
  bool _busy = false;
  bool _obscure = true;
  Map<String, String> _serverErrors = const {};

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sent && _byLink) return context.canPop() ? context.pop() : context.go(Routes.login);
    setState(() => _serverErrors = const {});
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (_codeSent) {
        await ref.read(authProvider.notifier).resetPassword(
              email: _email.text.trim(),
              code: _code.text.trim(),
              password: _password.text,
            );
        if (!mounted) return;
        setState(() => _busy = false);
        await finishSignIn(context, ref, 'Password changed. You are signed in.');
      } else {
        await ref.read(authRepositoryProvider).requestPasswordReset(_email.text.trim());
        if (mounted) setState(() => _sent = true);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _serverErrors = e.fieldErrors);
      _formKey.currentState!.validate();
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Something went wrong. Try again later.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ScreenScroll(
          children: [
            const BackHeader(title: 'Reset password', fallbackRoute: Routes.login),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _sent && _byLink
                          ? 'If ${_email.text.trim()} has an account, an email with a link is on its way. Open the link, '
                              'choose a new password, then sign in here. Check your spam folder too.'
                          : _codeSent
                          ? 'If ${_email.text.trim()} has an account, a code is on its way. It works for 15 minutes. '
                              'Check your spam folder too.'
                          : 'Enter the email of your account. We send you ${_byLink ? 'a link' : 'a code'} to choose '
                              'a new password.',
                      style: AppText.custom(14, FontWeight.w500, color: AppColors.muted, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    if (!_sent) ...[
                      Text('Email', style: AppText.label),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: const ValueKey('email'),
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.send,
                        autofillHints: const [AutofillHints.email],
                        onFieldSubmitted: (_) => _busy ? null : _submit(),
                        style: AppText.bodyMedium,
                        decoration: const InputDecoration(hintText: 'you@example.com'),
                        validator: (v) {
                          final text = (v ?? '').trim();
                          return text.contains('@') && text.contains('.') ? null : 'Enter a valid email address.';
                        },
                      ),
                    ] else if (_codeSent) ...[
                      Text('Code', style: AppText.label),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: const ValueKey('code'),
                        controller: _code,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(8),
                        ],
                        style: AppText.bodyMedium,
                        decoration: const InputDecoration(hintText: '8 digits'),
                        validator: (v) =>
                            (v ?? '').length == 8 ? _serverErrors['code'] : 'Enter the 8 digits from the email.',
                      ),
                      const SizedBox(height: 12),
                      Text('New password', style: AppText.label),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: const ValueKey('password'),
                        controller: _password,
                        obscureText: _obscure,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        onFieldSubmitted: (_) => _busy ? null : _submit(),
                        style: AppText.bodyMedium,
                        decoration: InputDecoration(
                          hintText: 'At least 8 characters',
                          helperText: passwordRules,
                          helperMaxLines: 3,
                          errorMaxLines: 3,
                          suffixIcon: IconButton(
                            tooltip: _obscure ? 'Show password' : 'Hide password',
                            onPressed: () => setState(() => _obscure = !_obscure),
                            icon: AppIcon(_obscure ? AppIcons.eye : AppIcons.eyeOff, size: 19, color: AppColors.muted),
                          ),
                        ),
                        validator: (v) => passwordProblem(v ?? '') ?? _serverErrors['password'],
                      ),
                    ],
                    const SizedBox(height: 18),
                    PrimaryButton(
                      label: _codeSent
                          ? 'Save new password'
                          : _sent
                              ? 'Back to sign in'
                              : _byLink
                                  ? 'Send link'
                                  : 'Send code',
                      loading: _busy,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
            ),
            if (_sent)
              Center(
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _sent = false;
                            _code.clear();
                            _serverErrors = const {};
                          }),
                  child: Text(_byLink ? 'Send another email' : 'Send another code', style: AppText.body),
                ),
              ),
          ],
        ),
      );
}
