import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/auth/google_auth.dart';
import '../../core/locale.dart';
import '../../l10n/app_localizations.dart';
import '../settings/language_screen.dart';
import 'auth_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _googleBusy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    // first launch: ask for the app language once (it stays changeable in More)
    if (!ref.read(localeProvider.notifier).chosen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showLanguageSheet(context);
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).login(_email.text, _password.text);
      // the router moves on by itself once signed in
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    setState(() {
      _googleBusy = true;
      _error = null;
    });
    try {
      final signup = await ref.read(authProvider.notifier).signInWithGoogle();
      // signed in: the router moves on; a new Google account finishes sign-up
      if (signup != null && mounted) {
        context.push('/google-signup', extra: signup);
      }
    } on GoogleCancelled {
      // closed the account picker
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final auth = ref.watch(authProvider);
    final expired = auth is SignedOut && auth.expired;

    return AuthFrame(
      title: t.loginTitle,
      children: [
        if (expired)
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(t.sessionExpired),
            ),
          ),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: t.email,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => validateEmail(t, v),
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _password,
                  label: t.password,
                  validator: (v) => (v ?? '').isEmpty ? t.required : null,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.push('/forgot-password'),
                    child: Text(t.forgotPassword),
                  ),
                ),
                BusyButton(
                  busy: _busy,
                  onPressed: _submit,
                  label: t.loginButton,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(t.orDivider),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 16),
                GoogleButton(
                  busy: _googleBusy,
                  onPressed: _busy ? () {} : _google,
                  label: t.continueWithGoogle,
                ),
                FormError(_error),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(t.noAccount),
            TextButton(
              onPressed: () => context.push('/register'),
              child: Text(t.registerLink),
            ),
          ],
        ),
      ],
    );
  }
}
