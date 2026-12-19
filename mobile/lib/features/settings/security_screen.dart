import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/auth/google_auth.dart';
import '../../core/format.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Password (change, or set one for a Google-only account) and Google sign-in.
class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final me = ref.watch(meProvider);
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t.signInSecurity)),
      body: AsyncView(
        value: settings,
        onRetry: () => ref.invalidate(settingsProvider),
        data: (s) {
          final hasPassword = s.profile['has_password'] != false;
          return ListView(
            padding: const EdgeInsets.only(top: 4, bottom: 32),
            children: [
              TileGroup(
                children: [
                  ListTile(
                    leading: const IconBadge(Icons.lock_outline, size: 40),
                    title: Text(hasPassword ? t.changePassword : t.setPassword),
                    subtitle: hasPassword ? null : Text(t.noPasswordYet),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/password', extra: hasPassword),
                  ),
                  _GoogleTile(
                    linked: s.profile['google_linked'] == true,
                    email: me.email,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Google sign-in for this account: linked, or tap to link a Google account
/// with the same e-mail as the account.
class _GoogleTile extends ConsumerStatefulWidget {
  const _GoogleTile({required this.linked, required this.email});
  final bool linked;
  final String email;

  @override
  ConsumerState<_GoogleTile> createState() => _GoogleTileState();
}

class _GoogleTileState extends ConsumerState<_GoogleTile> {
  bool _busy = false;

  Future<void> _link() async {
    final t = Fmt(context).t;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).linkGoogle();
      ref.invalidate(settingsProvider);
      messenger.showSnackBar(SnackBar(content: Text(t.googleLinkDone)));
    } on GoogleCancelled {
      // closed the account picker
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(errorMessage(context, e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Fmt(context).t;
    return ListTile(
      key: const Key('google-status'),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.grey,
          borderRadius: BorderRadius.circular(13),
        ),
        child: const Center(child: GoogleLogo()),
      ),
      title: Text(t.googleAccount),
      subtitle: widget.linked ? null : Text(t.googleLinkHint(widget.email)),
      trailing: _busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : widget.linked
          ? Tag(t.googleLinked, color: AppColors.mintInk, bg: AppColors.mint)
          : Tag(t.googleNotLinked, color: AppColors.muted),
      onTap: widget.linked || _busy ? null : _link,
    );
  }
}
