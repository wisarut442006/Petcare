import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';
import '../appointments/appointment_tile.dart';
import 'pet_avatar.dart';
import 'pets_screen.dart';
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

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(overview.value?.group.name ?? ''),
          actions: [
            if (overview.value != null)
              _PetMenu(overview: overview.value!, petKey: petKey),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: t.tabVisits),
              Tab(text: t.tabVaccines),
              Tab(text: t.tabAppointments),
              Tab(text: t.tabWeights),
            ],
          ),
        ),
        body: AsyncView(
          value: overview,
          onRetry: () => ref.invalidate(petOverviewProvider(petKey)),
          data: (o) => Column(
            children: [
              _Header(overview: o),
              Expanded(
                child: TabBarView(
                  children: [
                    _VisitsTab(o),
                    _VaccinesTab(o),
                    _AppointmentsTab(o),
                    _WeightsTab(o, petKey: petKey),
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

class _Header extends ConsumerWidget {
  const _Header({required this.overview});
  final PetOverview overview;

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
      if (main.birthDate != null) '${t.birthDate} ${f.date(main.birthDate)}',
    ];
    return Column(
      children: [
        ListTile(
          leading: PetAvatar(g.species, radius: 26),
          title: Text(facts.join(' · ')),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final m in g.members)
                  Tag(m.isHome ? t.atHome : m.clinicName ?? ''),
                if (main.isDeceased)
                  Tag(t.deceased, color: Theme.of(context).colorScheme.outline),
              ],
            ),
          ),
        ),
        for (final s in overview.suggestions)
          SuggestionCard(suggestion: s, pets: pets),
      ],
    );
  }
}

class _PetMenu extends ConsumerWidget {
  const _PetMenu({required this.overview, required this.petKey});
  final PetOverview overview;
  final String petKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final g = overview.group;
    final home = g.homeRecord;
    final api = ref.read(portalApiProvider);

    void changed() {
      ref.invalidate(ownerPetsProvider);
      ref.invalidate(petOverviewProvider);
    }

    return PopupMenuButton<String>(
      onSelected: (v) async {
        switch (v) {
          case 'edit':
            context.push('/pet/${home!.key}/edit');
          case 'delete':
            if (!await confirm(
              context,
              t.deletePetConfirm(home!.name),
              ok: t.delete,
              danger: true,
            )) {
              return;
            }
            if (!context.mounted) return;
            if (await runAction(
              context,
              () => api.deleteHomePet(home.key),
              done: t.deleted,
            )) {
              changed();
              if (context.mounted) context.pop();
            }
          case 'link':
            await _pickSameAnimal(context, ref, overview);
          case final s when s.startsWith('unlink:'):
            final key = s.substring(7);
            final r = g.members.firstWhere((m) => m.key == key);
            final place = r.isHome ? t.atHome : r.clinicName ?? '';
            if (!await confirm(context, t.unlinkConfirm(place), ok: t.unlink)) {
              return;
            }
            if (!context.mounted) return;
            if (await runAction(context, () => api.unlinkPet(key))) {
              changed();
              // this page was opened through the record that left: show the rest of the group
              if (key == petKey && context.mounted) context.pop();
            }
          case final s when s.startsWith('refer:'):
            final r = g.members.firstWhere((m) => m.key == s.substring(6));
            await _issueReferral(context, ref, r, g.name);
        }
      },
      itemBuilder: (_) => [
        if (home != null) PopupMenuItem(value: 'edit', child: Text(t.editPet)),
        PopupMenuItem(value: 'link', child: Text(t.linkSameAs)),
        if (g.members.length > 1)
          for (final m in g.members)
            PopupMenuItem(
              value: 'unlink:${m.key}',
              child: Text('${t.unlink}: ${m.isHome ? t.atHome : m.clinicName}'),
            ),
        for (final m in g.clinicRecords)
          PopupMenuItem(
            value: 'refer:${m.key}',
            child: Text(t.moveHistoryFrom(m.clinicName ?? '')),
          ),
        if (home != null)
          PopupMenuItem(
            value: 'delete',
            child: Text('${t.delete} (${t.addedByMe})'),
          ),
      ],
    );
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
              leading: PetAvatar(o.group.species),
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
        for (final v in visits)
          ListTile(
            onTap: v.clinicId == null
                ? null
                : () => context.push('/visit/${v.clinicId}/${v.visitId}'),
            leading: const Icon(Icons.medical_information_outlined),
            title: Text(
              v.diagnosis ?? v.complaint ?? f.t.visitTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                f.date(v.date),
                v.clinicName ?? '',
                if (v.doctorName != null) v.doctorName!,
              ].join(' · '),
            ),
            trailing: const Icon(Icons.chevron_right),
          ),
      ],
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
    if (list.isEmpty) {
      return EmptyView(icon: Icons.vaccines_outlined, text: t.noVaccines);
    }
    final now = today();
    return RefreshList(
      provider: petOverviewProvider,
      children: [
        for (final v in list)
          ListTile(
            leading: const Icon(Icons.vaccines_outlined),
            title: Text(
              v.name + (v.doseNo != null ? ' · ${t.doseNo(v.doseNo!)}' : ''),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${f.date(v.givenOn)} · ${v.clinicName ?? ''}${v.external ? ' (${t.recordedByMe})' : ''}',
                ),
                if (v.nextDue != null)
                  Text(
                    t.nextDue(f.date(v.nextDue)),
                    style: TextStyle(
                      color: v.nextDue!.isBefore(now)
                          ? Theme.of(context).colorScheme.error
                          : Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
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
              Padding(
                padding: const EdgeInsets.all(16),
                child: WeightChart(weights: weights),
              ),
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
