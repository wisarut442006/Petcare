import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/history_list.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/vaccine_plan.dart';
import '../../core/widgets.dart';
import '../appointments/appointment_tile.dart';
import 'pet_avatar.dart';
import 'outside_vaccine_sheet.dart';
import 'pets_screen.dart';
import 'shared_files.dart';
import 'weight_chart.dart';

/// One animal, from every record linked to it: visits, vaccines,
/// appointments and weights, each tagged with where it comes from.
class PetDetailScreen extends ConsumerWidget {
  const PetDetailScreen({super.key, required this.petKey});
  final String petKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final overview = ref.watch(petOverviewProvider(petKey));
    final o = overview.value;
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          actions: [if (o != null) _PetMenu(overview: o, petKey: petKey)],
        ),
        body: AsyncView(
          value: overview,
          onRetry: () => ref.invalidate(petOverviewProvider(petKey)),
          data: (o) => NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverToBoxAdapter(
                child: _Header(overview: o, petKey: petKey),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabsHeader(
                  TabBar(
                    indicator: BoxDecoration(
                      color: AppColors.sageTint,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    splashBorderRadius: BorderRadius.circular(14),
                    labelColor: AppColors.sageDark,
                    unselectedLabelColor: AppColors.muted,
                    labelPadding: EdgeInsets.zero,
                    tabs: [
                      _tab(Icons.medical_services_outlined, t.tabVisits),
                      _tab(Icons.vaccines_outlined, t.tabVaccines),
                      _tab(Icons.event_outlined, t.tabAppointments),
                      _tab(Icons.show_chart_rounded, t.tabWeights),
                      _tab(Icons.image_outlined, t.tabResults),
                    ],
                  ),
                ),
              ),
            ],
            body: TabBarView(
              children: [
                _VisitsTab(o),
                _VaccinesTab(o),
                _AppointmentsTab(o),
                _WeightsTab(o),
                SharedFilesTab(o),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _tab(IconData icon, String text) => Tab(
  height: 60,
  child: Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, size: 22),
      const SizedBox(height: 2),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ),
      ),
    ],
  ),
);

/// Keeps the tabs on screen while the header scrolls away.
class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader(this.tabs);
  final TabBar tabs;

  @override
  double get minExtent => 88;
  @override
  double get maxExtent => 88;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      Container(
        color: AppColors.bg,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        child: Material(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(18),
          child: Padding(padding: const EdgeInsets.all(4), child: tabs),
        ),
      );

  @override
  bool shouldRebuild(_TabsHeader old) => old.tabs != tabs;
}

class _Header extends ConsumerWidget {
  const _Header({required this.overview, required this.petKey});
  final PetOverview overview;
  final String petKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final g = overview.group;
    final main = g.members.first;
    final pets = OwnerPets(
      refs: overview.refs,
      groups: [g],
      suggestions: overview.suggestions,
    );
    final facts = [
      f.species(g.species),
      if (main.breed != null) main.breed!,
      f.sex(main.sex),
      if (main.neutered) t.neutered,
    ];
    final age = f.age(main.birthDate);
    final latest = overview.weights.lastOrNull;
    final summary = ref.watch(portalProvider).value;
    // what each clinic recorded; the same text from two clinics is shown once
    final allergies = <String, List<String>>{};
    if (summary != null) {
      for (final m in g.members) {
        final cp = clinicPetOf(summary, m);
        if (cp?.allergies != null) {
          allergies.putIfAbsent(cp!.allergies!, () => []).add(cp.clinicName);
        }
      }
    }

    final body = [
      ?age,
      if (latest != null) f.kg(latest.kg),
      if (main.isDeceased) t.deceased,
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              Row(
                children: [
                  _PhotoButton(
                    onTap: () => editPetPhoto(context, ref, g),
                    child: GroupAvatar(g, radius: 36),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                        ),
                        for (final line in [facts, body])
                          if (line.isNotEmpty)
                            Text(
                              line.join(' · '),
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.muted,
                              ),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
              if (allergies.isNotEmpty) ...[
                const SizedBox(height: 14),
                _AllergyBox(allergies, showClinics: allergies.length > 1),
              ],
            ],
          ),
        ),
        for (final s in overview.suggestions)
          SuggestionCard(suggestion: s, pets: pets),
      ],
    );
  }
}

/// The avatar, with a small camera badge: tap to change the photo.
class _PhotoButton extends StatelessWidget {
  const _PhotoButton({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: Fmt(context).t.petPhotoChange,
      child: GestureDetector(
        key: const Key('pet-photo'),
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            child,
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.sage,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.bg, width: 2),
                ),
                child: const Icon(
                  Icons.photo_camera_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Drug allergies / cautions the clinics recorded, in red like the web.
class _AllergyBox extends StatelessWidget {
  const _AllergyBox(this.items, {required this.showClinics});

  /// text → clinics that recorded it
  final Map<String, List<String>> items;
  final bool showClinics;

  @override
  Widget build(BuildContext context) {
    final t = Fmt(context).t;
    return Container(
      key: const Key('pet-allergies'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.errorTint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.error,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // most clinics write "แพ้ …" themselves; otherwise say it
                if (!items.keys.every(
                  (x) =>
                      x.contains('แพ้') || x.toLowerCase().contains('allerg'),
                ))
                  Text(
                    t.allergiesTitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.error,
                    ),
                  ),
                for (final e in items.entries)
                  Text(
                    showClinics ? '${e.key} (${e.value.join(', ')})' : e.key,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.error,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The ⋮ menu holds only safe, everyday actions. Unlinking, deleting and
/// referrals live in the sources sheet, one card per place, so a long
/// clinic name can never put a destructive item next to a harmless one.
class _PetMenu extends ConsumerWidget {
  const _PetMenu({required this.overview, required this.petKey});
  final PetOverview overview;
  final String petKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final g = overview.group;
    final home = g.homeRecord;
    Widget item(IconData icon, String text, [String? sub]) => Row(
      children: [
        Icon(icon, color: AppColors.sage, size: 22),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text),
              if (sub != null)
                Text(
                  sub,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
            ],
          ),
        ),
      ],
    );

    return PopupMenuButton<String>(
      onSelected: (v) async {
        switch (v) {
          case 'edit':
            context.push('/pet/${home!.key}/edit');
          case 'link':
            await _pickSameAnimal(context, ref, overview);
          case 'sources':
            await _showSources(context, ref, overview, petKey);
        }
      },
      itemBuilder: (_) => [
        if (home != null)
          PopupMenuItem(
            value: 'edit',
            child: item(Icons.edit_outlined, t.editPet),
          ),
        PopupMenuItem(
          value: 'link',
          child: item(Icons.link_rounded, t.linkSameAs),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'sources',
          child: item(
            Icons.layers_outlined,
            t.sourcesMenu(g.members.length),
            t.sourcesMenuSub,
          ),
        ),
      ],
    );
  }
}

/// Every record this animal is made of, one card per place, with what can
/// be done to each. Primary actions are full-width; the red ones are small,
/// below a divider, and each asks again with its consequences spelled out.
Future<void> _showSources(
  BuildContext context,
  WidgetRef ref,
  PetOverview o,
  String petKey,
) async {
  final f = Fmt(context);
  final t = f.t;
  final g = o.group;
  final canUnlink = g.members.length > 1;

  final picked = await showModalBottomSheet<(String, PetRef)>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) {
      Widget danger(IconData icon, String text, String action, PetRef m) =>
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.error,
              visualDensity: VisualDensity.compact,
              textStyle: const TextStyle(fontSize: 13),
            ),
            onPressed: () => Navigator.pop(c, (action, m)),
            icon: Icon(icon, size: 18),
            label: Text(text),
          );

      Widget card(PetRef m) {
        final visits = o.visits.where((v) => v.clinicId == m.clinicId).toList();
        final meta = m.isHome
            ? t.sourceHomeSub
            : visits.isEmpty
            ? t.sourceNoVisits
            : t.sourceVisits(visits.length, f.date(visits.first.date));
        final dangers = [
          if (canUnlink)
            danger(
              Icons.link_off_rounded,
              m.isHome ? t.unlinkShort : t.unlink,
              'unlink',
              m,
            ),
          if (m.isHome)
            danger(Icons.delete_outline_rounded, t.delete, 'delete', m),
        ];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconBadge(
                    m.isHome
                        ? Icons.home_outlined
                        : Icons.local_hospital_outlined,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.isHome ? t.sourceHome : m.clinicName ?? '',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          meta,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (m.isHome)
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(c, ('edit', m)),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(t.editPet),
                )
              else if (m.clinicId != null && m.petId != null)
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(c, ('refer', m)),
                  icon: const Icon(Icons.send_outlined, size: 18),
                  label: Text(t.sourceRefer),
                ),
              if (dangers.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Divider(height: 1),
                Wrap(alignment: WrapAlignment.end, children: dangers),
              ] else
                const SizedBox(height: 10),
            ],
          ),
        );
      }

      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * 0.85,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            children: [
              Text(
                t.sourcesTitle(g.name),
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                t.sourcesSub(g.members.length),
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              for (final m in g.members) card(m),
            ],
          ),
        ),
      );
    },
  );
  if (picked == null || !context.mounted) return;
  final (action, m) = picked;
  final api = ref.read(portalApiProvider);
  void changed() {
    ref.invalidate(ownerPetsProvider);
    ref.invalidate(petOverviewProvider);
  }

  switch (action) {
    case 'edit':
      context.push('/pet/${m.key}/edit');
    case 'refer':
      await _issueReferral(context, ref, m, g.name);
    case 'unlink':
      final place = m.isHome ? t.atHome : m.clinicName ?? '';
      if (!await confirmDanger(
        context,
        icon: Icons.link_off_rounded,
        title: t.unlinkTitle(place, g.name),
        points: [
          (PointKind.info, t.unlinkPointSeparate),
          (PointKind.safe, t.unlinkPointKept),
          (PointKind.safe, t.unlinkPointRelink(t.linkSameAs)),
        ],
        ok: t.unlinkShort,
      )) {
        return;
      }
      if (!context.mounted) return;
      if (await runAction(context, () => api.unlinkPet(m.key))) {
        changed();
        // this page was opened through the record that left: show the rest of the group
        if (m.key == petKey && context.mounted) context.pop();
      }
    case 'delete':
      if (!await confirmDanger(
        context,
        icon: Icons.delete_outline_rounded,
        title: t.deleteHomeTitle(g.name),
        points: [
          (PointKind.loss, t.deleteHomePointGone),
          if (g.clinicRecords.isNotEmpty)
            (PointKind.safe, t.deleteHomePointKept),
        ],
        ok: t.deleteForever,
      )) {
        return;
      }
      if (!context.mounted) return;
      if (await runAction(
        context,
        () => api.deleteHomePet(m.key),
        done: t.deleted,
      )) {
        changed();
        if (context.mounted) context.pop();
      }
  }
}

Future<void> _pickSameAnimal(
  BuildContext context,
  WidgetRef ref,
  PetOverview o,
) async {
  final t = Fmt(context).t;
  final others = o.others;
  final picked = await showModalBottomSheet<String>(
    useRootNavigator: true,
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(t.linkPickTitle, style: Theme.of(c).textTheme.titleMedium),
          if (others.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(t.linkNoOthers),
            ),
          for (final other in others)
            ListTile(
              leading: PetAvatar('${other['name']}'),
              title: Text('${other['name']}'),
              subtitle: Text(
                ((other['places'] as List?) ?? const []).join(', '),
              ),
              onTap: () => Navigator.pop(c, other['key'] as String),
            ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  final ok = await runAction(
    context,
    () => ref.read(portalApiProvider).linkPets([o.group.key, picked]),
    done: t.linkedDone,
  );
  if (ok) {
    ref.invalidate(ownerPetsProvider);
    ref.invalidate(petOverviewProvider);
  }
}

Future<void> _issueReferral(
  BuildContext context,
  WidgetRef ref,
  PetRef record,
  String petName,
) async {
  final t = Fmt(context).t;
  final clinic = record.clinicName ?? '';
  final go = await confirm(
    context,
    t.moveHistoryFrom(clinic),
    body: t.moveHistoryBody(petName, clinic),
    ok: t.moveHistoryIssue,
  );
  if (!go || !context.mounted) return;
  Json? issued;
  final ok = await runAction(context, () async {
    issued = await ref
        .read(portalApiProvider)
        .issueReferral(clinicId: record.clinicId!, petId: record.petId!);
  });
  if (!ok || !context.mounted) return;
  ref.invalidate(referralsProvider);
  context.push(
    '/referral',
    extra: Referral({
      ...issued!,
      'pet_name': petName,
      'species': record.species,
      'source_clinic_name': clinic,
      'status': 'pending',
      'issued_via': 'owner',
    }),
  );
}

// ---------------------------------------------------------------- tabs

class _VisitsTab extends StatelessWidget {
  const _VisitsTab(this.o);
  final PetOverview o;

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final visits = o.visits; // newest first
    if (visits.isEmpty) {
      return EmptyView(
        icon: Icons.medical_information_outlined,
        text: f.t.noVisits,
      );
    }
    var newest = true;
    final groups = <Widget>[];
    for (final (month, list) in groupRuns(
      visits,
      (v) => v.date == null ? '-' : f.monthYear(v.date!),
    )) {
      // one clinic all month: its name goes in the heading, not on every row
      final clinics = {for (final v in list) v.clinicName ?? ''};
      final same = clinics.length == 1;
      final rows = <Widget>[];
      for (final v in list) {
        rows.add(
          HistoryRow(
            date: v.date,
            strong: newest,
            title: v.diagnosis ?? v.complaint ?? f.t.visitTitle,
            subtitle: [?v.doctorName, if (!same) ?v.clinicName].join(' · '),
            onTap: v.clinicId == null
                ? null
                : () => context.push('/visit/${v.clinicId}/${v.visitId}'),
          ),
        );
        newest = false;
      }
      groups.add(
        HistoryGroup(
          title: month,
          note: same ? clinics.first : null,
          rows: rows,
        ),
      );
    }
    return RefreshList(provider: petOverviewProvider, children: groups);
  }
}

/// A list with one main action floating at the bottom right.
class _WithAction extends StatelessWidget {
  const _WithAction({
    required this.tag,
    required this.label,
    required this.onPressed,
    required this.child,
  });
  final String tag;
  final String label;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          right: 20,
          bottom: 20,
          child: FloatingActionButton.extended(
            key: ValueKey('fab-$tag'),
            heroTag: tag,
            onPressed: onPressed,
            icon: const Icon(Icons.add_rounded),
            label: Text(label),
          ),
        ),
      ],
    );
  }
}

/// Opens the booking form for this animal; with no clinic record, the form
/// for an appointment at a clinic outside the system.
void _book(BuildContext context, PetOverview o, {int? clinicId, String? type}) {
  final records = [
    for (final m in o.group.clinicRecords)
      if (m.clinicId != null && m.petId != null && !m.isDeceased) m,
  ];
  if (records.isEmpty) {
    context.push('/external');
    return;
  }
  final m =
      records.where((m) => m.clinicId == clinicId).firstOrNull ?? records.first;
  context.push(
    '/book?clinic=${m.clinicId}&pet=${m.petId}'
    '${type == null ? '' : '&type=$type'}',
  );
}

class _VaccinesTab extends ConsumerWidget {
  const _VaccinesTab(this.o);
  final PetOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final list = o.vaccinations.toList()
      ..sort(
        (a, b) =>
            (b.givenOn ?? DateTime(0)).compareTo(a.givenOn ?? DateTime(0)),
      );
    final dead = o.group.members.any((m) => m.isDeceased);
    final plan = dead ? null : VaccinePlan.of(o);
    return _WithAction(
      tag: 'vaccine',
      label: t.addVaccineShort,
      onPressed: () => addOutsideVaccine(context, ref, o.group),
      child: RefreshList(
        provider: petOverviewProvider,
        children: [
          if (plan != null) _VaccinePlanCard(o, plan),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                t.noVaccines,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
          for (final (year, doses) in groupRuns(
            list,
            (v) =>
                v.givenOn == null ? '-' : t.vaccinesInYear(f.year(v.givenOn!)),
          ))
            HistoryGroup(
              title: year,
              rows: [
                for (final v in doses)
                  HistoryRow(
                    date: v.givenOn,
                    title: [
                      v.name,
                      if (v.doseNo != null) t.doseNo(v.doseNo!),
                    ].join(' · '),
                    subtitle: [
                      ?v.clinicName,
                      if (v.external) t.recordedByMe,
                    ].join(' · '),
                    // a date that has passed is the plan card's business
                    extra: v.nextDue == null || v.nextDue!.isBefore(today())
                        ? null
                        : Tag(
                            t.nextDue(f.date(v.nextDue)),
                            color: AppColors.ink,
                            bg: AppColors.grey,
                          ),
                    trailing: v.external && v.extVaccId != null
                        ? IconButton(
                            tooltip: t.delete,
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.muted,
                              size: 20,
                            ),
                            onPressed: () =>
                                deleteOutsideVaccine(context, ref, v),
                          )
                        : null,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The next vaccination: booked, waiting for the clinic, or to be booked.
/// The booking button shows only when there is no appointment.
class _VaccinePlanCard extends ConsumerWidget {
  const _VaccinePlanCard(this.o, this.plan);
  final PetOverview o;
  final VaccinePlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final v = plan.vaccine;
    final a = plan.appt;
    final settled =
        plan.state == VaccineBooking.booked ||
        plan.state == VaccineBooking.waiting;
    final (bg, fg) = plan.state == VaccineBooking.booked
        ? (AppColors.sageTint, AppColors.sageDark)
        : (AppColors.butter, AppColors.butterInk);

    final String title;
    final List<String> lines;
    if (settled) {
      title = plan.state == VaccineBooking.booked
          ? t.vaccineBooked
          : t.vaccineWaiting;
      lines = [
        [
          f.dayDate(a!.at),
          if (a.hasTime) f.time(a.at),
          ?f.countdown(a.at),
        ].join(' · '),
        a.clinicName,
      ];
    } else {
      final due = v?.nextDue;
      title = due == null
          ? t.vaccineBookAgain
          : due.isAfter(today())
          ? t.vaccineSoonFor(v!.name)
          : t.vaccineTimeFor(v!.name);
      lines = [
        if (due != null)
          due.isBefore(today())
              ? t.vaccineOverdue(f.date(due))
              : t.vaccineDueOn(f.date(due)),
        if (a != null)
          a.status == 'cancelled'
              ? t.vaccineApptCancelled(f.date(a.at))
              : t.vaccineApptPassed(f.date(a.at)),
      ];
    }

    return AppCard(
      key: ValueKey('vaccine-${plan.state.name}'),
      color: bg,
      margin: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      onTap: settled ? () => showAppointmentActions(context, ref, a!) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(
                settled
                    ? Icons.event_available_outlined
                    : Icons.vaccines_outlined,
                bg: AppColors.card,
                fg: fg,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                    for (final l in lines)
                      Text(l, style: TextStyle(fontSize: 13.5, color: fg)),
                  ],
                ),
              ),
              if (settled) Icon(Icons.chevron_right_rounded, color: fg),
            ],
          ),
          if (!settled) ...[
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('book-vaccine'),
              onPressed: () => _book(
                context,
                o,
                clinicId: a?.clinicId ?? v?.clinicId,
                type: 'vaccine',
              ),
              child: Text(
                plan.state == VaccineBooking.again
                    ? t.bookAgain
                    : t.bookVaccineFull,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AppointmentsTab extends ConsumerWidget {
  const _AppointmentsTab(this.o);
  final PetOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    int byTime(Appointment a, Appointment b) =>
        (a.at ?? DateTime(0)).compareTo(b.at ?? DateTime(0));
    final all = o.appointments;
    final next = all.where((a) => a.isUpcoming).toList()..sort(byTime);
    final past = all.where((a) => !a.isUpcoming).toList()
      ..sort((a, b) => byTime(b, a));

    HistoryRow row(Appointment a) => HistoryRow(
      date: a.at,
      title: f.apptType(a.type),
      subtitle: [
        if (a.hasTime && a.at != null) f.time(a.at),
        a.clinicName,
      ].join(' · '),
      extra: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          StatusTag(f.apptStatus(a.status), a.status),
          if (a.external)
            Tag(
              a.outsideSystem ? t.outsideClinic : t.recordedByMe,
              color: AppColors.muted,
              bg: AppColors.grey,
            ),
          if (a.awaitingOutcome)
            Tag(t.outcomeAsk, color: AppColors.butterInk, bg: AppColors.butter),
        ],
      ),
      onTap: () => showAppointmentActions(context, ref, a),
    );

    final list = all.isEmpty
        ? EmptyView(icon: Icons.event_outlined, text: t.noAppointments)
        : RefreshList(
            provider: petOverviewProvider,
            children: [
              if (next.isNotEmpty) ...[
                HistoryHeading(t.upcoming),
                _NextAppointment(next.first),
                if (next.length > 1) ...[
                  const SizedBox(height: 10),
                  HistoryGroup(rows: [for (final a in next.skip(1)) row(a)]),
                ],
              ],
              if (past.isNotEmpty)
                HistoryGroup(
                  title: t.past,
                  rows: [for (final a in past) row(a)],
                ),
            ],
          );
    if (o.group.members.any((m) => m.isDeceased)) return list;
    return _WithAction(
      tag: 'book',
      label: t.bookShort,
      onPressed: () => _book(context, o),
      child: list,
    );
  }
}

/// The nearest appointment, larger than the rest.
class _NextAppointment extends ConsumerWidget {
  const _NextAppointment(this.a);
  final Appointment a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      onTap: () => showAppointmentActions(context, ref, a),
      child: Column(
        children: [
          Row(
            children: [
              DateBlock(a.at, strong: true),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.apptType(a.type),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      [
                        f.dayDate(a.at),
                        if (a.hasTime) f.time(a.at),
                      ].join(' · '),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 25),
          Row(
            children: [
              Expanded(
                child: Text(
                  [a.clinicName, ?f.countdown(a.at)].join(' · '),
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ),
              const SizedBox(width: 8),
              StatusTag(f.apptStatus(a.status), a.status),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeightsTab extends ConsumerWidget {
  const _WeightsTab(this.o);
  final PetOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final weights = o.weights; // oldest first
    return _WithAction(
      tag: 'weight',
      label: t.addWeight,
      onPressed: () => _addWeight(context, ref, o),
      child: RefreshList(
        provider: petOverviewProvider,
        children: [
          if (weights.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(child: Text(t.noWeights)),
            )
          else ...[
            _WeightCard(weights),
            for (final (month, list) in groupRuns(
              weights.reversed,
              (w) => w.date == null ? '-' : f.monthYear(w.date!),
            ))
              HistoryGroup(
                title: month,
                rows: [
                  for (final w in list)
                    HistoryRow(
                      date: w.date,
                      title: f.kg(w.kg),
                      subtitle: [w.place, ?w.note].join(' · '),
                      trailing: w.mine && w.weightId != null
                          ? IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.muted,
                                size: 20,
                              ),
                              tooltip: t.delete,
                              onPressed: () => _deleteWeight(context, ref, w),
                            )
                          : null,
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

/// The latest weight, how it changed, and the chart.
class _WeightCard extends StatelessWidget {
  const _WeightCard(this.weights);
  final List<Weight> weights;

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    final first = weights.first, last = weights.last;
    final diff = last.kg - first.kg;
    return AppCard(
      margin: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.latestOn(f.date(last.date)),
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          Text(
            f.kg(last.kg),
            style: const TextStyle(
              fontSize: 30,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
          // smaller than what the app shows: no change
          if (diff.abs() >= 0.01)
            Text(
              diff > 0
                  ? t.weightUpSince(f.kg(diff), f.date(first.date))
                  : t.weightDownSince(f.kg(-diff), f.date(first.date)),
              style: const TextStyle(fontSize: 13.5),
            ),
          if (weights.length > 1) ...[
            const SizedBox(height: 14),
            WeightChart(weights: weights),
          ],
        ],
      ),
    );
  }
}

Future<void> _deleteWeight(
  BuildContext context,
  WidgetRef ref,
  Weight w,
) async {
  final t = Fmt(context).t;
  if (!await confirm(
    context,
    t.deleteWeightConfirm,
    ok: t.delete,
    danger: true,
  )) {
    return;
  }
  if (!context.mounted) return;
  final ok = await runAction(
    context,
    () => ref.read(portalApiProvider).deleteWeight(w.petKey, w.weightId!),
  );
  if (ok) ref.invalidate(petOverviewProvider);
}

Future<void> _addWeight(
  BuildContext context,
  WidgetRef ref,
  PetOverview o,
) async {
  final saved = await showModalBottomSheet<bool>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _WeightForm(overview: o),
  );
  if (saved == true) ref.invalidate(petOverviewProvider);
}

class _WeightForm extends ConsumerStatefulWidget {
  const _WeightForm({required this.overview});
  final PetOverview overview;

  @override
  ConsumerState<_WeightForm> createState() => _WeightFormState();
}

class _WeightFormState extends ConsumerState<_WeightForm> {
  final _form = GlobalKey<FormState>();
  final _kg = TextEditingController();
  final _note = TextEditingController();
  DateTime _on = today();
  late String _key =
      (widget.overview.group.homeRecord ?? widget.overview.group.members.first)
          .key;
  bool _busy = false;

  @override
  void dispose() {
    _kg.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    final members = widget.overview.group.members;
    final target = members.firstWhere((m) => m.key == _key);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.addWeight, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextFormField(
              controller: _kg,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: InputDecoration(
                labelText: t.weightKg,
                border: const OutlineInputBorder(),
              ),
              validator: (v) {
                final n = double.tryParse(v ?? '');
                return (n == null || n <= 0 || n > 500)
                    ? t.invalidNumber
                    : null;
              },
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: Text(t.measuredOn),
              subtitle: Text(f.date(_on)),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _on,
                  firstDate: DateTime(2000),
                  lastDate: today(),
                );
                if (d != null) setState(() => _on = d);
              },
            ),
            if (members.length > 1) ...[
              DropdownButtonFormField<String>(
                initialValue: _key,
                decoration: InputDecoration(
                  labelText: t.weightRecord,
                  border: const OutlineInputBorder(),
                ),
                items: [
                  for (final m in members)
                    DropdownMenuItem(
                      value: m.key,
                      child: Text(m.isHome ? t.atHome : m.clinicName ?? ''),
                    ),
                ],
                onChanged: (v) => setState(() => _key = v ?? _key),
              ),
              if (!target.isHome)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    t.weightAtClinicNote,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 12),
            ] else if (!target.isHome) ...[
              Text(
                t.weightAtClinicNote,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _note,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: '${t.note} (${t.optional})',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () async {
                      if (!_form.currentState!.validate()) return;
                      setState(() => _busy = true);
                      final ok = await runAction(
                        context,
                        () => ref
                            .read(portalApiProvider)
                            .addWeight(
                              _key,
                              kg: double.parse(_kg.text),
                              on: _on,
                              note: _note.text,
                            ),
                        done: t.saved,
                      );
                      if (!mounted) return;
                      setState(() => _busy = false);
                      if (ok && context.mounted) Navigator.pop(context, true);
                    },
              child: Text(t.save),
            ),
          ],
        ),
      ),
    );
  }
}
