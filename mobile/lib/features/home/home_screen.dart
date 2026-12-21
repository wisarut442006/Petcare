import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/vaccine_plan.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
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
    ref.invalidate(portalProvider);
    ref.invalidate(outsideVaccinationsProvider);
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

              const _VaccinesDue(),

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
              GroupAvatar(group, radius: 16),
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

/// The chosen pet, big: kind, name, age, where its records are. With the
/// owner's photo it fills the card (design H3); without one, the pastel card
/// with a paw. No photo button here: photos are set on the pet's page.
class _PetHero extends ConsumerWidget {
  const _PetHero({required this.group});
  final PetGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    final pills = [
      ?age,
      if (clinics > 0) t.clinicsCount(clinics),
      if (group.hasHomeRecord) t.atHome,
      if (main.isDeceased) t.deceased,
    ];

    final url = group.photoUrl;
    final photo = url == null ? null : ref.watch(authBytesProvider(url));
    // a photo that cannot be loaded falls back to the plain card
    final usePhoto = photo != null && !photo.hasError;
    final bytes = photo?.value;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Material(
        key: Key(usePhoto ? 'pet-hero-photo' : 'pet-hero'),
        color: usePhoto ? AppColors.sageDeco : bg,
        borderRadius: BorderRadius.circular(usePhoto ? 24 : 28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/pet/${group.key}'),
          child: usePhoto
              ? _photoBody(t, kind, pills, bytes)
              : _plainBody(t, kind, pills, fg),
        ),
      ),
    );
  }

  Widget _photoBody(
    AppLocalizations t,
    String kind,
    List<String> pills,
    Uint8List? bytes,
  ) {
    return SizedBox(
      height: 210,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (bytes != null && bytes.isNotEmpty)
            Image.memory(
              bytes,
              fit: BoxFit.cover,
              // faces sit a little above the middle in most pet photos
              alignment: const Alignment(0, -0.3),
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Color(0xD11B2433),
                    Color(0x8C1B2433),
                    Color(0x001B2433),
                  ],
                  stops: [0, 0.6, 1],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 32, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kind,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFE6EEFD),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      group.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [for (final p in pills) _GlassPill(p)],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          t.historyShort,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _plainBody(
    AppLocalizations t,
    String kind,
    List<String> pills,
    Color fg,
  ) {
    return Stack(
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
                children: [for (final p in pills) _WhitePill(p)],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.seeHistory,
                    style: TextStyle(color: fg, fontWeight: FontWeight.w500),
                  ),
                  Icon(Icons.chevron_right_rounded, color: fg, size: 20),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A see-through pill on the photo card.
class _GlassPill extends StatelessWidget {
  const _GlassPill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12, color: Colors.white),
    ),
  );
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

/// One animal's next vaccine, when it is due within two weeks or overdue.
class _Due {
  const _Due({
    required this.name,
    required this.date,
    this.petKey,
    this.clinicId,
    this.petId,
    this.place,
  });
  final String name;
  final DateTime date;
  final String? petKey;
  final int? clinicId; // set for a clinic in the system: can be booked
  final int? petId;
  final String? place;
}

/// "Vaccines due soon": clinic records (next_vaccine_due) and vaccines the
/// owner recorded from outside clinics, one line per animal, soonest first.
/// Hidden when nothing is due.
class _VaccinesDue extends ConsumerWidget {
  const _VaccinesDue();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final portal = ref.watch(portalProvider).value;
    final outside = ref.watch(outsideVaccinationsProvider).value ?? const [];
    final groups = ref.watch(ownerPetsProvider).value?.groups ?? const [];
    final appts =
        ref.watch(appointmentsProvider).value?.items ?? const <Appointment>[];
    final now = today();
    final horizon = now.add(const Duration(days: 14));

    PetGroup? groupOf(bool Function(PetRef) test) =>
        groups.where((g) => g.members.any(test)).firstOrNull;

    final due = <String, _Due>{}; // per animal: the soonest
    void add(String id, _Due d) {
      final old = due[id];
      if (old == null || d.date.isBefore(old.date)) due[id] = d;
    }

    for (final p in portal?.pets ?? const <ClinicPet>[]) {
      final d = p.nextVaccineDue;
      if (p.isDeceased || d == null || d.isAfter(horizon)) continue;
      final g = groupOf((m) => m.clinicId == p.clinicId && m.petId == p.petId);
      add(
        g?.key ?? 'c${p.clinicId}-${p.petId}',
        _Due(
          name: g?.name ?? p.name,
          date: d,
          petKey: g?.key,
          clinicId: p.clinicId,
          petId: p.petId,
          place: p.clinicName,
        ),
      );
    }
    // outside clinics: only the latest dose of each vaccine counts
    final latest = <String, OutsideVaccination>{};
    for (final v in outside) {
      final k = '${v.petKey ?? v.petName}|${v.vaccine}';
      final old = latest[k];
      if (old == null ||
          (v.givenOn ?? DateTime(0)).isAfter(old.givenOn ?? DateTime(0))) {
        latest[k] = v;
      }
    }
    for (final v in latest.values) {
      final d = v.nextDue;
      if (d == null || d.isAfter(horizon)) continue;
      final g = v.petKey == null ? null : groupOf((m) => m.key == v.petKey);
      if (g != null && g.members.any((m) => m.isDeceased)) continue;
      add(
        g?.key ?? 'x${v.petName}',
        _Due(
          name: g?.name ?? v.petName,
          date: d,
          petKey: g?.key,
          place: v.vaccine,
        ),
      );
    }
    if (due.isEmpty) return const SizedBox.shrink();

    // appointments at a clinic in this list carry the animal's name, not id
    ({VaccineBooking state, Appointment? appt}) bookingOf(_Due d) {
      final g = groups.where((g) => g.key == d.petKey).firstOrNull;
      return vaccineBooking(
        appts.where((a) {
          if (a.external) return g != null && g.keys.contains(a.petKey);
          if (g == null) return a.clinicId == d.clinicId && a.petName == d.name;
          return g.members.any(
            (m) => m.clinicId == a.clinicId && m.name == a.petName,
          );
        }),
        // The last dose's day is not in this data. Doses are at least two
        // weeks apart, so an appointment that long before the due date was
        // for the dose before, not a missed one.
        givenOn: d.date.subtract(const Duration(days: 14)),
      );
    }

    final items = due.values.toList()..sort((a, b) => a.date.compareTo(b.date));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(t.homeVaccinesDue),
        for (final (d, b) in items.map((d) => (d, bookingOf(d))))
          AppCard(
            onTap: d.petKey == null
                ? null
                : () => context.push('/pet/${d.petKey}'),
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              children: [
                d.date.isBefore(now)
                    ? const IconBadge(
                        Icons.vaccines_outlined,
                        bg: AppColors.errorTint,
                        fg: AppColors.error,
                      )
                    : const IconBadge(
                        Icons.vaccines_outlined,
                        bg: AppColors.butter,
                        fg: AppColors.butterInk,
                      ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        d.date.isBefore(now)
                            ? t.vaccineOverdue(f.date(d.date))
                            : t.vaccineDueOn(f.date(d.date)),
                        style: TextStyle(
                          fontSize: 13,
                          color: d.date.isBefore(now)
                              ? AppColors.error
                              : AppColors.muted,
                        ),
                      ),
                      if (b.state == VaccineBooking.booked ||
                          b.state == VaccineBooking.waiting)
                        Text(
                          '${b.state == VaccineBooking.booked ? t.vaccineBooked : t.vaccineWaiting} · ${f.date(b.appt!.at)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.sageDark,
                          ),
                        )
                      else if (d.place != null)
                        Text(
                          d.place!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                // already booked or asked for: no second booking
                if (d.clinicId != null &&
                    d.petId != null &&
                    (b.state == VaccineBooking.none ||
                        b.state == VaccineBooking.again))
                  TextButton(
                    onPressed: () => context.push(
                      '/book?clinic=${d.clinicId}&pet=${d.petId}&type=vaccine',
                    ),
                    child: Text(
                      b.state == VaccineBooking.again
                          ? t.bookAgain
                          : t.bookVaccine,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
