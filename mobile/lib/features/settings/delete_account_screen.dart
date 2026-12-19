import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';

/// Step 1 of deleting the account: what goes, what the clinics keep, and a
/// checkbox before the owner may go on. Step 2 is a sheet where they type a
/// word; then the app signs out and shows [AccountDeletedScreen].
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  bool _understood = false;
  bool _busy = false;

  Future<void> _continue() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      builder: (_) => const _ConfirmSheet(),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    // on success the account is signed out and the router opens the goodbye page
    final done = await runAction(
      context,
      () => ref.read(authProvider.notifier).deleteAccount(),
    );
    if (!done && mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Fmt(context).t;

    Widget point(IconData icon, Color color, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 10),
            child: Icon(icon, size: 18, color: color),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, height: 1.45),
            ),
          ),
        ],
      ),
    );

    Widget card(String title, Color color, List<Widget> points) => AppCard(
      margin: const EdgeInsets.fromLTRB(20, 6, 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          ...points,
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(t.deleteAccount)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 10),
            child: Row(
              children: [
                const IconBadge(
                  Icons.warning_amber_rounded,
                  size: 56,
                  bg: AppColors.errorTint,
                  fg: AppColors.error,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    t.deleteWarn,
                    style: const TextStyle(
                      color: AppColors.muted,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
          card(t.deleteGoneTitle, AppColors.error, [
            for (final s in [
              t.deleteGone1,
              t.deleteGone2,
              t.deleteGone3,
              t.deleteGone4,
            ])
              point(Icons.close_rounded, AppColors.error, s),
          ]),
          card(t.deleteKeptTitle, AppColors.sageDark, [
            point(
              Icons.description_outlined,
              AppColors.sageDark,
              t.deleteKept1,
            ),
          ]),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Material(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
                child: CheckboxListTile(
                  key: const ValueKey('delete-understood'),
                  value: _understood,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _understood = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.error,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  title: Text(
                    t.deleteUnderstand,
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('delete-continue'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _understood && !_busy ? _continue : null,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : Text(t.continueAction),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _busy ? null : () => context.pop(),
                child: Text(t.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Step 2: type the word to confirm. Pops true when confirmed.
class _ConfirmSheet extends StatefulWidget {
  const _ConfirmSheet();

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final word = t.deleteWord;
    final ok = _text.text.trim().toLowerCase() == word.toLowerCase();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.deleteFinalTitle,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: const TextStyle(color: AppColors.muted, height: 1.5),
              children: [
                for (final (i, part)
                    in t.deleteTypeHint('\u0000').split('\u0000').indexed) ...[
                  if (i > 0)
                    TextSpan(
                      text: word,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  TextSpan(text: part),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('delete-word'),
            controller: _text,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: t.deleteConfirmLabel),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const ValueKey('delete-forever'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: ok ? () => Navigator.pop(context, true) : null,
            icon: const Icon(Icons.delete_outline),
            label: Text(t.deleteAccountForever),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.cancel),
          ),
        ],
      ),
    );
  }
}

/// Shown once the account is gone (the app is already signed out).
class AccountDeletedScreen extends StatelessWidget {
  const AccountDeletedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  color: AppColors.sageTint,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 44,
                  color: AppColors.sageDark,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                t.deletedTitle,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                t.deletedBody,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, height: 1.5),
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () => context.go('/login'),
                child: Text(t.backToLogin),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
