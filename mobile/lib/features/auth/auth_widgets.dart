import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/config.dart';
import '../../l10n/app_localizations.dart';

/// Page frame for the sign-in screens: logo on top, a narrow form below.
class AuthFrame extends StatelessWidget {
  const AuthFrame({
    super.key,
    required this.title,
    required this.children,
    this.showBack = false,
  });
  final String title;
  final List<Widget> children;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: showBack ? AppBar(title: Text(title)) : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!showBack) ...[
                    Icon(
                      Icons.pets,
                      size: 64,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context).appTitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 24),
                  ],
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Error text under a form, in the error colour.
class FormError extends StatelessWidget {
  const FormError(this.error, {super.key});
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final e = error;
    if (e == null) return const SizedBox.shrink();
    final t = AppLocalizations.of(context);
    final text = e is StaffAccountException
        ? t.staffAccount
        : errorMessage(context, e);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        text,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }
}

class BusyButton extends StatelessWidget {
  const BusyButton({
    super.key,
    required this.busy,
    required this.onPressed,
    required this.label,
  });
  final bool busy;
  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      child: busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    );
  }
}

String? validateEmail(AppLocalizations t, String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return t.required;
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return t.invalidEmail;
  return null;
}

/// Same rule as the server: 8–72 characters with letters and digits.
String? validatePassword(AppLocalizations t, String? v) {
  final s = v ?? '';
  if (s.length < 8 ||
      s.length > 72 ||
      !RegExp(r'[A-Za-z]').hasMatch(s) ||
      !RegExp(r'\d').hasMatch(s)) {
    return t.passwordRule;
  }
  return null;
}

String? validatePhone(AppLocalizations t, String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return t.required;
  if (!RegExp(r'^[0-9+\-\s]{9,15}$').hasMatch(s)) return t.invalidPhone;
  return null;
}

class OtpField extends StatelessWidget {
  const OtpField({super.key, required this.controller});
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 24, letterSpacing: 8),
      decoration: InputDecoration(
        labelText: t.otpLabel,
        border: const OutlineInputBorder(),
      ),
      validator: (v) => (v ?? '').length == 6 ? null : t.otpInvalid,
    );
  }
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.newPassword = false,
  });
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final bool newPassword;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      autofillHints: [
        widget.newPassword ? AutofillHints.newPassword : AutofillHints.password,
      ],
      decoration: InputDecoration(
        labelText: widget.label,
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          icon: Icon(
            _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
      validator: widget.validator,
    );
  }
}

/// Opens the privacy notice (the web page /privacy) in the browser.
Future<void> openPrivacyNotice() => launchUrl(
  Uri.parse('${AppConfig.apiBaseUrl}/privacy'),
  mode: LaunchMode.externalApplication,
);

/// "Code sent" note; development servers without e-mail also show the code.
class OtpSentNote extends StatelessWidget {
  const OtpSentNote({super.key, required this.email, this.devOtp});
  final String email;
  final String? devOtp;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.otpSent(email)),
        if (devOtp != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              t.devOtp(devOtp!),
              style: TextStyle(color: Theme.of(context).colorScheme.tertiary),
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}
