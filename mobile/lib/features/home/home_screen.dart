import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../appointments/appointment_tile.dart';
import '../pets/pet_avatar.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final me = ref.watch(meProvider);
    final appts = ref.watch(appointmentsProvider);
    final pets = ref.watch(ownerPetsProvider);
    final unread = ref.watch(notificationsProvider).value?.unread ?? 0;
    final theme = Theme.of(context);

    Future<void> refresh() async {
      ref.invalidate(appointmentsProvider);
      ref.invalidate(ownerPetsProvider);
      ref.invalidate(notificationsProvider);
      await ref.read(authProvider.notifier).reloadMe().catchError((_) {});
    }

    final upcoming =
        appts.value?.items.where((a) => a.isUpcoming).take(3).toList() ??
        const <Appointment>[];
    final awaiting =
        appts.value?.items.where((a) => a.awaitingOutcome).length ?? 0;
    final suggestions = pets.value?.suggestions.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.homeGreeting(me.fullName.split(' ').first)),
        actions: [
          IconButton(
            tooltip: t.notificationsTitle,
            onPressed: () => context.push('/notifications'),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (me.clinics.isEmpty)
              _Banner(
                icon: Icons.link_off,
                text: t.homeNoClinic,
                color: theme.colorScheme.tertiaryContainer,
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text(
                  t.homeLinkedClinics(me.clinics.map((c) => c.name).join(', ')),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (awaiting > 0)
              _Banner(
                icon: Icons.help_outline,
                text: t.homeOutcomePending(awaiting),
                color: theme.colorScheme.secondaryContainer,
                onTap: () => context.go('/appointments'),
              ),
            if (suggestions > 0)
              _Banner(
                icon: Icons.merge_type,
                text: t.homeSuggestions(suggestions),
                color: theme.colorScheme.secondaryContainer,
                onTap: () => context.go('/pets'),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Row(
                children: [
                  _Quick(
                    icon: Icons.event_available,
                    label: t.quickBook,
                    onTap: () => context.push('/book'),
                  ),
                  _Quick(
                    icon: Icons.document_scanner_outlined,
                    label: t.quickScan,
                    onTap: () => context.push('/scan'),
                  ),
                  _Quick(
                    icon: Icons.add_circle_outline,
                    label: t.quickAddPet,
                    onTap: () => context.push('/pet/new'),
                  ),
                ],
              ),
            ),
            SectionHeader(
              t.homeUpcoming,
              trailing: TextButton(
                onPressed: () => context.go('/appointments'),
                child: Text(t.seeAll),
              ),
            ),
            AsyncView(
              value: appts,
              onRetry: () => ref.invalidate(appointmentsProvider),
              data: (_) => upcoming.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(t.homeNoUpcoming),
                    )
                  : Column(
                      children: [for (final a in upcoming) AppointmentTile(a)],
                    ),
            ),
            SectionHeader(
              t.homeMyPets,
              trailing: TextButton(
                onPressed: () => context.go('/pets'),
                child: Text(t.seeAll),
              ),
            ),
            AsyncView(
              value: pets,
              onRetry: () => ref.invalidate(ownerPetsProvider),
              data: (p) => p.groups.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(t.petsEmpty),
                    )
                  : SizedBox(
                      height: 104,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final g in p.groups)
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => context.push('/pet/${g.key}'),
                              child: SizedBox(
                                width: 84,
                                child: Column(
                                  children: [
                                    const SizedBox(height: 8),
                                    PetAvatar(g.species, radius: 28),
                                    const SizedBox(height: 6),
                                    Text(
                                      g.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.text,
    required this.color,
    this.onTap,
  });
  final IconData icon;
  final String text;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      color: color,
      child: ListTile(
        leading: Icon(icon),
        title: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _Quick extends StatelessWidget {
  const _Quick({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                children: [
                  Icon(icon, color: cs.primary, size: 28),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
