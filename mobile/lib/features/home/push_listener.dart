import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/locale.dart';
import '../../core/portal_api.dart';
import '../../core/push.dart';
import '../../l10n/app_localizations.dart';

/// Pref key: the "get notifications on this phone?" question was answered.
const pushAskedKey = 'push_asked';

/// Lives with the signed-in tabs: asks once for notification permission,
/// registers this phone for push, and opens the page a tapped notification
/// is about. A notification that arrives while the app is open shows as a
/// snack bar instead (the system does not show those).
class PushListener extends ConsumerStatefulWidget {
  const PushListener({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<PushListener> createState() => _PushListenerState();
}

class _PushListenerState extends ConsumerState<PushListener> {
  final _subs = <StreamSubscription<PushMessage>>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _start() async {
    final push = ref.read(pushMessagingProvider);
    if (!await push.start() || !mounted) return;

    _subs
      ..add(push.foreground.listen(_onForeground))
      ..add(push.opened.listen(_open));
    final first = await push.initial();
    if (first != null && mounted) _open(first);

    var allowed = await push.permitted();
    final prefs = ref.read(sharedPreferencesProvider);
    if (!allowed && prefs.getBool(pushAskedKey) != true && mounted) {
      final yes = await _ask();
      await prefs.setBool(pushAskedKey, true);
      if (yes) allowed = await push.requestPermission();
    }
    if (!allowed || !mounted) return;
    try {
      await ref.read(pushRegistrarProvider).register();
    } catch (e) {
      // offline or server error: tried again on the next start
      debugPrint('push register failed: $e');
    }
  }

  Future<bool> _ask() async {
    final t = AppLocalizations.of(context);
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.notifications_active_outlined),
        title: Text(t.pushAskTitle),
        content: Text(t.pushAskBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t.pushLater),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t.pushAllow),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  /// A notification means something changed at a clinic: reload what the
  /// tabs show, or the page it opens would still show the old data.
  void _refresh() {
    ref
      ..invalidate(notificationsProvider)
      ..invalidate(appointmentsProvider)
      ..invalidate(portalProvider)
      ..invalidate(ownerPetsProvider)
      ..invalidate(referralsProvider);
  }

  void _open(PushMessage m) {
    if (!mounted) return;
    _refresh();
    final r = routeForLink(m.link);
    final router = GoRouter.of(context);
    if (r.tab) {
      router.go(r.path);
    } else {
      router.push(r.path);
    }
  }

  void _onForeground(PushMessage m) {
    if (!mounted) return;
    _refresh();
    final t = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            [
              m.title,
              if (m.body != null && m.body!.isNotEmpty) m.body!,
            ].join('\n'),
          ),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(label: t.pushView, onPressed: () => _open(m)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
