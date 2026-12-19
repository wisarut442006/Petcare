import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/auth/google_auth.dart';
import '../../l10n/app_localizations.dart';
import 'auth_widgets.dart';

/// Finishing a sign-up with Google: the e-mail comes from Google; the app asks
/// for the name (prefilled), phone and the privacy notice, as the web does.
class GoogleSignupScreen extends ConsumerStatefulWidget {
  const GoogleSignupScreen({super.key, required this.signup});
  final GoogleSignup signup;

  @override
  ConsumerState<GoogleSignupScreen> createState() => _GoogleSignupScreenState();
}

class _GoogleSignupScreenState extends ConsumerState<GoogleSignupScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.signup.name);
  final _phone = TextEditingController();
  bool _acceptPrivacy = false;
  bool _mustAccept = false;
  bool _busy = false;
  Object? _error;
  late final TapGestureRecognizer _privacyTap = TapGestureRecognizer()
    ..onTap = openPrivacyNotice;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_acceptPrivacy) {
      setState(() => _mustAccept = true);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _mustAccept = false;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .completeGoogleSignup(
            ticket: widget.signup.ticket,
            fullName: _name.text,
            phone: _phone.text,
          );
      // the router moves on by itself once signed in
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AuthFrame(
      title: t.googleSignupTitle,
      showBack: true,
      children: [
        Row(
          children: [
            const GoogleLogo(size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.signup.email,
                style: theme.textTheme.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(t.googleSignupIntro),
        const SizedBox(height: 16),
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('google-name'),
                controller: _name,
                autofillHints: const [AutofillHints.name],
                decoration: InputDecoration(
                  labelText: t.fullName,
                  border: const OutlineInputBorder(),
                ),
                validator: (v) => (v ?? '').trim().isEmpty ? t.required : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('google-phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: InputDecoration(
                  labelText: t.phone,
                  border: const OutlineInputBorder(),
                ),
                validator: (v) => validatePhone(t, v),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                key: const Key('google-privacy'),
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
                          color: theme.colorScheme.primary,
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
                onPressed: _submit,
                label: t.registerButton,
              ),
            ],
          ),
        ),
        if (_mustAccept)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              t.mustAcceptPrivacy,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          )
        else
          FormError(_error),
      ],
    );
  }
}
