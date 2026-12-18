import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../l10n/app_localizations.dart';
import 'auth_widgets.dart';

enum _Step { email, otp, details }

/// Sign-up in three steps, like the web: e-mail → 6-digit code → name, phone, password.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  _Step _step = _Step.email;
  String? _devOtp;
  String? _ticket;
  bool _acceptPrivacy = false;
  bool _busy = false;
  Object? _error;
  late final TapGestureRecognizer _privacyTap = TapGestureRecognizer()
    ..onTap = openPrivacyNotice;

  @override
  void dispose() {
    for (final c in [_email, _otp, _name, _phone, _password, _password2]) {
      c.dispose();
    }
    _privacyTap.dispose();
    super.dispose();
  }

  AuthController get _auth => ref.read(authProvider.notifier);

  Future<void> _run(Future<void> Function() action) async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendOtp() => _run(() async {
    final dev = await _auth.sendRegisterOtp(_email.text);
    setState(() {
      _devOtp = dev;
      _otp.clear();
      _step = _Step.otp;
    });
  });

  Future<void> _verify() => _run(() async {
    final ticket = await _auth.verifyRegisterOtp(_email.text, _otp.text);
    setState(() {
      _ticket = ticket;
      _step = _Step.details;
    });
  });

  Future<void> _register() => _run(() async {
    if (!_acceptPrivacy) {
      setState(() => _error = null);
      throw _PrivacyNotAccepted();
    }
    await _auth.register(
      verificationToken: _ticket!,
      fullName: _name.text,
      phone: _phone.text,
      password: _password.text,
    );
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final steps = [t.stepEmail, t.stepOtp, t.stepDetails];

    return AuthFrame(
      title: t.registerTitle,
      showBack: true,
      children: [
        Text(
          t.stepOf(_step.index + 1, steps.length, steps[_step.index]),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(value: (_step.index + 1) / steps.length),
        const SizedBox(height: 20),
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: switch (_step) {
              _Step.email => [
                Text(t.registerIntro),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: t.email,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => validateEmail(t, v),
                ),
                const SizedBox(height: 16),
                BusyButton(busy: _busy, onPressed: _sendOtp, label: t.sendOtp),
              ],
              _Step.otp => [
                OtpSentNote(email: _email.text.trim(), devOtp: _devOtp),
                OtpField(controller: _otp),
                const SizedBox(height: 16),
                BusyButton(busy: _busy, onPressed: _verify, label: t.verifyOtp),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() => _step = _Step.email),
                  child: Text(t.changeEmailOrResend),
                ),
              ],
              _Step.details => [
                Text(t.emailVerified(_email.text.trim())),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _name,
                  autofillHints: const [AutofillHints.name],
                  decoration: InputDecoration(
                    labelText: t.fullName,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? t.required : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: InputDecoration(
                    labelText: t.phone,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => validatePhone(t, v),
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _password,
                  label: t.password,
                  newPassword: true,
                  validator: (v) => validatePassword(t, v),
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _password2,
                  label: t.confirmPassword,
                  newPassword: true,
                  validator: (v) =>
                      v == _password.text ? null : t.passwordMismatch,
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _acceptPrivacy,
                  onChanged: (v) => setState(() => _acceptPrivacy = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: Text.rich(
                    TextSpan(
                      text: t.acceptPrivacyPrefix,
                      children: [
                        TextSpan(
                          text: t.privacyNotice,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            decoration: TextDecoration.underline,
                          ),
                          recognizer: _privacyTap,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                BusyButton(
                  busy: _busy,
                  onPressed: _register,
                  label: t.registerButton,
                ),
              ],
            },
          ),
        ),
        if (_error is _PrivacyNotAccepted)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              t.mustAcceptPrivacy,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          )
        else
          FormError(_error),
      ],
    );
  }
}

class _PrivacyNotAccepted implements Exception {}
