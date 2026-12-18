import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../l10n/app_localizations.dart';
import 'auth_widgets.dart';

enum _Step { email, otp, password }

/// Forgotten password: e-mail → 6-digit code → new password (then signed in).
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _password = TextEditingController();
  final _password2 = TextEditingController();
  _Step _step = _Step.email;
  String? _devOtp;
  String? _ticket;
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    for (final c in [_email, _otp, _password, _password2]) {
      c.dispose();
    }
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

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AuthFrame(
      title: t.forgotTitle,
      showBack: true,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: switch (_step) {
              _Step.email => [
                Text(t.forgotIntro),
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
                BusyButton(
                  busy: _busy,
                  label: t.sendOtp,
                  onPressed: () => _run(() async {
                    final dev = await _auth.sendResetOtp(_email.text);
                    setState(() {
                      _devOtp = dev;
                      _otp.clear();
                      _step = _Step.otp;
                    });
                  }),
                ),
              ],
              _Step.otp => [
                OtpSentNote(email: _email.text.trim(), devOtp: _devOtp),
                Text(
                  t.forgotOtpNote,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                OtpField(controller: _otp),
                const SizedBox(height: 16),
                BusyButton(
                  busy: _busy,
                  label: t.verifyOtp,
                  onPressed: () => _run(() async {
                    final ticket = await _auth.verifyResetOtp(
                      _email.text,
                      _otp.text,
                    );
                    setState(() {
                      _ticket = ticket;
                      _step = _Step.password;
                    });
                  }),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() => _step = _Step.email),
                  child: Text(t.changeEmailOrResend),
                ),
              ],
              _Step.password => [
                PasswordField(
                  controller: _password,
                  label: t.newPassword,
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
                Text(
                  t.resetSignsOutOthers,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                BusyButton(
                  busy: _busy,
                  label: t.saveNewPassword,
                  onPressed: () =>
                      _run(() => _auth.resetPassword(_ticket!, _password.text)),
                ),
              ],
            },
          ),
        ),
        FormError(_error),
      ],
    );
  }
}
