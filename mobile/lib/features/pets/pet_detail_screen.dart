import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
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
          backgroundColor: AppColors.card,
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
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      Tab(height: 40, text: t.tabVisits),
                      Tab(height: 40, text: t.tabVaccines),
                      Tab(height: 40, text: t.tabAppointments),
                      Tab(height: 40, text: t.tabWeights),
                      Tab(height: 40, text: t.tabFiles),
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
                _WeightsTab(o, petKey: petKey),
                SharedFilesTab(o),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps the tab pills on screen while the header scrolls away.
class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader(this.tabs);
  final TabBar tabs;

  @override
  double get minExtent => 64;
  @override
  double get maxExtent => 64;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      Container(
        color: AppColors.bg,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: tabs,
      );

  @override
  bool shouldRebuild(_TabsHeader old) => old.tabs != tabs;
}

/// A tag that opens the sources sheet: "3 sources ›".
class _SourcesTag extends StatelessWidget {
  const _SourcesTag({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.sageDark.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 3, 4, 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                style: const TextStyle(
                  color: AppColors.sageDark,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: AppColors.sageDark,
              ),
            ],
          ),
        ),
      ),
    );
  }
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

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(32),
            ),
          ),
          child: Column(
            children: [
              _PhotoButton(
                onTap: () => editPetPhoto(context, ref, g),
                child: GroupAvatar(g, radius: 40),
              ),
              const SizedBox(height: 8),
              Text(
                g.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              Text(
                facts.join(' · '),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: AppColors.muted),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (age != null) Tag(age),
                  if (latest != null) Tag(f.kg(latest.kg)),
                  _SourcesTag(
                    text: t.sourcesCount(g.members.length),
                    onTap: () => _showSources(context, ref, overview, petKey),
                  ),
                  if (main.isDeceased) Tag(t.deceased, color: AppColors.muted),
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
                  border: Border.all(color: AppColors.card, width: 2),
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
                Text(
                  t.allergiesTitle,
                  style: const TextStyle(fontSize: 13, color: AppColors.error),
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
    final visits = o.visits;
    if (visits.isEmpty) {
      return EmptyView(
        icon: Icons.medical_information_outlined,
        text: f.t.noVisits,
      );
    }
    return RefreshList(
      provider: petOverviewProvider,
      children: [
        for (final (i, v) in visits.indexed)
          _TimelineItem(
            first: i == 0,
            last: i == visits.length - 1,
            dot: AppColors.sage,
            label: f.date(v.date),
            title: v.diagnosis ?? v.complaint ?? f.t.visitTitle,
            subtitle: [
              v.clinicName ?? '',
              if (v.doctorName != null) v.doctorName!,
            ].join(' · '),
            onTap: v.clinicId == null
                ? null
                : () => context.push('/visit/${v.clinicId}/${v.visitId}'),
          ),
      ],
    );
  }
}

/// One entry of a vertical history line: dot, date, card.
class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.first,
    required this.last,
    required this.dot,
    required this.label,
    required this.title,
    required this.subtitle,
    this.onTap,
  });
  final bool first;
  final bool last;
  final Color dot;
  final String label;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const line = AppColors.navInactive;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 44,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  top: first ? 24 : 0,
                  bottom: last ? null : 0,
                  height: last ? 24 : null,
                  child: Container(width: 2, color: line),
                ),
                Positioned(
                  top: 18,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: dot,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.bg, width: 3),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: AppCard(
              onTap: onTap,
              margin: const EdgeInsets.fromLTRB(0, 5, 20, 5),
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            color: dot,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (onTap != null)
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.muted,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VaccinesTab extends ConsumerWidget {
  const _VaccinesTab(this.o);
  final PetOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final list = o.vaccinations;
    final now = today();
    return RefreshList(
      provider: petOverviewProvider,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: OutlinedButton.icon(
            onPressed: () => addOutsideVaccine(context, ref, o.group),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: Text(t.addOutsideVaccine),
          ),
        ),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              t.noVaccines,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
        for (final v in list)
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const IconBadge(Icons.vaccines_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        v.name +
                            (v.doseNo != null
                                ? ' · ${t.doseNo(v.doseNo!)}'
                                : ''),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        f.date(v.givenOn),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                      Text(
                        '${v.clinicName ?? ''}${v.external ? ' (${t.recordedByMe})' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                      if (v.nextDue != null) ...[
                        const SizedBox(height: 6),
                        v.nextDue!.isBefore(now)
                            ? Tag(
                                t.nextDue(f.date(v.nextDue)),
                                color: AppColors.error,
                                bg: AppColors.errorTint,
                              )
                            : Tag(
                                t.nextDue(f.date(v.nextDue)),
                                color: AppColors.butterInk,
                                bg: AppColors.butter,
                              ),
                      ],
                    ],
                  ),
                ),
                if (v.external && v.extVaccId != null)
                  IconButton(
                    tooltip: t.delete,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.muted,
                      size: 20,
                    ),
                    onPressed: () => deleteOutsideVaccine(context, ref, v),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _AppointmentsTab extends StatelessWidget {
  const _AppointmentsTab(this.o);
  final PetOverview o;

  @override
  Widget build(BuildContext context) {
    final list = o.appointments.reversed.toList(); // newest first
    if (list.isEmpty) {
      return EmptyView(
        icon: Icons.event_outlined,
        text: Fmt(context).t.noAppointments,
      );
    }
    return RefreshList(
      provider: petOverviewProvider,
      children: [for (final a in list) AppointmentTile(a, showPet: false)],
    );
  }
}

class _WeightsTab extends ConsumerWidget {
  const _WeightsTab(this.o, {required this.petKey});
  final PetOverview o;
  final String petKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final weights = o.weights;
    return Stack(
      children: [
        RefreshList(
          provider: petOverviewProvider,
          children: [
            if (weights.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(child: Text(t.noWeights)),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text(
                  t.latestWeight(f.kg(weights.last.kg)),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              AppCard(
                margin: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: WeightChart(weights: weights),
              ),
              TileGroup(
                children: [
                  for (final w in weights.reversed)
                    ListTile(
                      dense: true,
                      title: Text(f.kg(w.kg)),
                      subtitle: Text(
                        [
                          f.date(w.date),
                          w.place,
                          if (w.note != null) w.note!,
                        ].join(' · '),
                      ),
                      trailing: w.mine && w.weightId != null
                          ? IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: t.delete,
                              onPressed: () async {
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
                                  () => ref
                                      .read(portalApiProvider)
                                      .deleteWeight(w.petKey, w.weightId!),
                                );
                                if (ok) ref.invalidate(petOverviewProvider);
                              },
                            )
                          : null,
                    ),
                ],
              ),
            ],
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            heroTag: 'weight',
            onPressed: () => _addWeight(context, ref, o),
            icon: const Icon(Icons.monitor_weight_outlined),
            label: Text(t.addWeight),
          ),
        ),
      ],
    );
  }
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
