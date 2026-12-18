import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../appointments/appointment_tile.dart';
import '../pets/pet_avatar.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String? _petKey; // the pet shown in the big card

  Future<void> _refresh() async {
    ref.invalidate(appointmentsProvider);
    ref.invalidate(ownerPetsProvider);
    ref.invalidate(notificationsProvider);
    await ref.read(authProvider.notifier).reloadMe().catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    final me = ref.watch(meProvider);
    final appts = ref.watch(appointmentsProvider);
    final pets = ref.watch(ownerPetsProvider);
    final unread = ref.watch(notificationsProvider).value?.unread ?? 0;

    final upcoming =
        appts.value?.items.where((a) => a.isUpcoming).take(3).toList() ??
        const <Appointment>[];
    final awaiting =
        appts.value?.items.where((a) => a.awaitingOutcome).length ?? 0;
    final suggestions = pets.value?.suggestions.length ?? 0;
    final groups = pets.value?.groups ?? const <PetGroup>[];
    final shown =
        groups.where((g) => g.key == _petKey).firstOrNull ?? groups.firstOrNull;
    final firstName = me.fullName.split(' ').first;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(top: 16, bottom: 24),
            children: [
              // greeting + notifications
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    PetAvatar(firstName, radius: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.homeGreeting(firstName),
                            style: Theme.of(context).textTheme.titleLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (me.clinics.isNotEmpty)
                            Text(
                              me.clinics.map((c) => c.name).join(' · '),
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    _RoundButton(
                      tooltip: t.notificationsTitle,
                      onTap: () => context.push('/notifications'),
                      child: Badge(
                        isLabelVisible: unread > 0,
                        label: Text('$unread'),
                        child: const Icon(Icons.notifications_none_rounded),
                      ),
                    ),
                  ],
                ),
              ),

              if (me.clinics.isEmpty)
                _Banner(
                  icon: Icons.link_off_rounded,
                  text: t.homeNoClinic,
                  bg: AppColors.butter,
                  fg: AppColors.butterInk,
                ),
              if (awaiting > 0)
                _Banner(
                  icon: Icons.help_outline_rounded,
                  text: t.homeOutcomePending(awaiting),
                  bg: AppColors.butter,
                  fg: AppColors.butterInk,
                  onTap: () => context.go('/appointments'),
                ),
              if (suggestions > 0)
                _Banner(
                  icon: Icons.merge_type_rounded,
                  text: t.homeSuggestions(suggestions),
                  bg: AppColors.sageTint,
                  fg: AppColors.sageDark,
                  onTap: () => context.go('/pets'),
                ),

              // pet switcher + the chosen pet
              const SizedBox(height: 16),
              AsyncView(
                value: pets,
                onRetry: () => ref.invalidate(ownerPetsProvider),
                data: (p) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        children: [
                          for (final g in p.groups)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _PetChip(
                                group: g,
                                selected: g.key == shown?.key,
                                onTap: () => setState(() => _petKey = g.key),
                              ),
                            ),
                          _RoundButton(
                            tooltip: t.quickAddPet,
                            size: 44,
                            onTap: () => context.push('/pet/new'),
                            child: const Icon(Icons.add_rounded, size: 22),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (shown == null)
                      AppCard(
                        color: AppColors.sageTint,
                        onTap: () => context.push('/pet/new'),
                        padding: const EdgeInsets.all(20),
                        child: Text(t.petsEmpty),
                      )
                    else
                      _PetHero(group: shown),
                  ],
                ),
              ),

              // what's coming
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
                    ? AppCard(
                        padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                t.homeNoUpcoming,
                                style: const TextStyle(color: AppColors.muted),
                              ),
                            ),
                            TextButton(
                              onPressed: () => context.push('/book'),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(t.quickBook),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [for (final a in upcoming) UpcomingCard(a)],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PetChip extends StatelessWidget {
  const _PetChip({
    required this.group,
    required this.selected,
    required this.onTap,
  });
  final PetGroup group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.sage : AppColors.card,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PetAvatar(group.name, seed: group.key, radius: 16),
              const SizedBox(width: 8),
              Text(
                group.name,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                  color: selected ? Colors.white : AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The chosen pet, big: kind, name, age, where its records are.
class _PetHero extends StatelessWidget {
  const _PetHero({required this.group});
  final PetGroup group;

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    final main = group.members.first;
    final (bg, fg) = AppColors.pastelFor(group.key);
    final age = f.age(main.birthDate);
    final clinics = group.clinicRecords.length;
    final kind = [
      f.species(group.species),
      if (main.breed != null) main.breed!,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/pet/${group.key}'),
          child: Stack(
            children: [
              Positioned(
                right: -18,
                bottom: -26,
                child: Icon(
                  Icons.pets_rounded,
                  size: 150,
                  color: fg.withValues(alpha: 0.08),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kind,
                      style: TextStyle(
                        fontSize: 13,
                        color: fg,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      group.name,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (age != null) _WhitePill(age),
                        if (clinics > 0) _WhitePill(t.clinicsCount(clinics)),
                        if (group.hasHomeRecord) _WhitePill(t.atHome),
                        if (main.isDeceased) _WhitePill(t.deceased),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          t.seeHistory,
                          style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: fg, size: 20),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WhitePill extends StatelessWidget {
  const _WhitePill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(text, style: const TextStyle(fontSize: 13)),
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
    this.size = 48,
  });
  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.card,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: IconTheme(
                data: const IconThemeData(color: AppColors.sage),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.text,
    required this.bg,
    required this.fg,
    this.onTap,
  });
  final IconData icon;
  final String text;
  final Color bg;
  final Color fg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: bg,
      onTap: onTap,
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: TextStyle(color: fg, fontSize: 14)),
          ),
          if (onTap != null) Icon(Icons.chevron_right_rounded, color: fg),
        ],
      ),
    );
  }
}
