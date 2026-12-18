import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_widgets.dart';

/// Change the password, or set one on an account made with Google.
/// Every other device is signed out; this one gets a fresh session.
class PasswordScreen extends ConsumerStatefulWidget {
  const PasswordScreen({super.key, required this.hasPassword});
  final bool hasPassword;

  @override
  ConsumerState<PasswordScreen> createState() => _PasswordScreenState();
}

class _PasswordScreenState extends ConsumerState<PasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    for (final c in [_current, _next, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final t = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .changePassword(
            currentPassword: widget.hasPassword ? _current.text : null,
            newPassword: _next.text,
          );
      ref.invalidate(settingsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.passwordChanged)));
      context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.hasPassword ? t.changePassword : t.setPassword),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.hasPassword) ...[
                  PasswordField(
                    controller: _current,
                    label: t.currentPassword,
                    validator: (v) =>
                        (v == null || v.isEmpty) ? t.required : null,
                  ),
                  const SizedBox(height: 12),
                ],
                PasswordField(
                  controller: _next,
                  label: t.newPassword,
                  newPassword: true,
                  validator: (v) => validatePassword(t, v),
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _confirm,
                  label: t.confirmPassword,
                  newPassword: true,
                  validator: (v) => v == _next.text ? null : t.passwordMismatch,
                ),
                const SizedBox(height: 8),
                Text(
                  '${t.passwordRule} · ${t.resetSignsOutOthers}',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
                const SizedBox(height: 20),
                BusyButton(
                  busy: _busy,
                  label: widget.hasPassword ? t.changePassword : t.setPassword,
                  onPressed: _save,
                ),
              ],
            ),
          ),
          FormError(_error),
        ],
      ),
    );
  }
}
