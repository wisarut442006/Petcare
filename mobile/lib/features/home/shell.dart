import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import 'push_listener.dart';

/// Bottom tabs: Home, Pets, Appointments, More — a floating dark pill.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final unread = ref.watch(notificationsProvider).value?.unread ?? 0;
    final tabs = [
      (Icons.home_rounded, t.navHome, 0),
      (Icons.pets_rounded, t.navPets, 0),
      (Icons.event_rounded, t.navAppointments, 0),
      (Icons.grid_view_rounded, t.navMore, unread),
    ];
    return Scaffold(
      body: PushListener(child: shell),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Container(
            height: 64,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A1B2433),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, (icon, label, badge)) in tabs.indexed)
                  Expanded(
                    flex: i == shell.currentIndex ? 3 : 2,
                    child: _Tab(
                      key: ValueKey('nav-$i'),
                      icon: icon,
                      label: label,
                      badge: badge,
                      selected: i == shell.currentIndex,
                      onTap: () => shell.goBranch(
                        i,
                        initialLocation: i == shell.currentIndex,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.icon,
    required this.label,
    required this.badge,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final int badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget i = Icon(
      icon,
      size: 22,
      color: selected ? AppColors.sageDark : AppColors.sage,
    );
    if (badge > 0) {
      i = Badge(label: Text('$badge'), child: i);
    }
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: selected ? AppColors.sageTint : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onTap,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  i,
                  if (selected) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: const TextStyle(
                          color: AppColors.sageDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
