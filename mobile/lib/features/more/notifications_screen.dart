import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _icon(String kind) => switch (kind) {
    final k when k.startsWith('appointment') => Icons.event_outlined,
    final k when k.startsWith('vaccine') => Icons.vaccines_outlined,
    final k when k.startsWith('referral') => Icons.qr_code_2,
    _ => Icons.notifications_outlined,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final data = ref.watch(notificationsProvider);
    final api = ref.read(portalApiProvider);

    Future<void> markRead([List<int>? ids]) async {
      if (await runAction(context, () => api.markNotificationsRead(ids))) {
        ref.invalidate(notificationsProvider);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(t.notificationsTitle),
        actions: [
          if ((data.value?.unread ?? 0) > 0)
            TextButton(onPressed: markRead, child: Text(t.markAllRead)),
        ],
      ),
      body: AsyncView(
        value: data,
        onRetry: () => ref.invalidate(notificationsProvider),
        data: (d) => d.items.isEmpty
            ? EmptyView(
                icon: Icons.notifications_none,
                text: t.notificationsEmpty,
              )
            : RefreshList(
                provider: notificationsProvider,
                children: [
                  for (final n in d.items)
                    ListTile(
                      onTap: n.unread ? () => markRead([n.id]) : null,
                      tileColor: n.unread
                          ? Theme.of(context).colorScheme.primaryContainer
                                .withValues(alpha: 0.35)
                          : null,
                      leading: Icon(_icon(n.kind)),
                      title: Text(
                        n.title,
                        style: n.unread
                            ? const TextStyle(fontWeight: FontWeight.bold)
                            : null,
                      ),
                      subtitle: Text(
                        [
                          if (n.body != null) n.body!,
                          f.dateTime(n.createdAt),
                        ].join('\n'),
                      ),
                      isThreeLine: n.body != null,
                    ),
                ],
              ),
      ),
    );
  }
}
