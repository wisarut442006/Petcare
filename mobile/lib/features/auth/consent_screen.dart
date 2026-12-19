import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../l10n/app_localizations.dart';
import 'auth_widgets.dart';

/// Shown instead of the app until the current privacy notice is accepted
/// (new accounts accept it at sign-up; this catches accounts made before it
/// existed and every later change of the notice).
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _busy = false;
  Object? _error;

  Future<void> _accept() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).acceptPrivacy();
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
      title: t.consentTitle,
      children: [
        Text(t.consentBody),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: openPrivacyNotice,
          icon: const Icon(Icons.open_in_new),
          label: Text(t.readPrivacyNotice),
        ),
        const SizedBox(height: 24),
        BusyButton(busy: _busy, onPressed: _accept, label: t.acceptPrivacy),
        FormError(_error),
        const SizedBox(height: 8),
        Text(t.consentDecline, style: Theme.of(context).textTheme.bodySmall),
        TextButton(
          onPressed: _busy
              ? null
              : () => ref.read(authProvider.notifier).logout(),
          child: Text(t.logout),
        ),
      ],
    );
  }
}
