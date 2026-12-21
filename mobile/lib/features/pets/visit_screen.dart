import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/history_list.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'shared_files.dart';

/// One visit: what the clinic shares with the owner (no billing, no internal notes).
class VisitScreen extends ConsumerWidget {
  const VisitScreen({super.key, required this.clinicId, required this.visitId});
  final int clinicId;
  final int visitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final records = ref.watch(recordsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t.visitTitle)),
      body: AsyncView(
        value: records,
        onRetry: () => ref.invalidate(recordsProvider),
        data: (clinics) {
          VisitDetail? v;
          for (final c in clinics.where((c) => c.clinicId == clinicId)) {
            v ??= c.visit(visitId);
          }
          if (v == null) {
            return EmptyView(icon: Icons.search_off, text: t.visitNotFound);
          }
          final visit = v;
          final files = [
            for (final c in clinics.where((c) => c.clinicId == clinicId))
              ...c.filesOf(visitId),
          ];

          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              _VisitCards(visit),
              if (files.isNotEmpty) ...[
                SectionHeader(t.tabFiles),
                SizedBox(
                  height: 190,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: files.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) =>
                        SizedBox(width: 150, child: SharedFileCard(files[i])),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The visit as cards: what to do at home first (plan, medicines), then the
/// vitals and the examination notes. Empty parts are left out.
class _VisitCards extends StatelessWidget {
  const _VisitCards(this.visit);
  final VisitDetail visit;

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    const muted = TextStyle(fontSize: 13, color: AppColors.muted);
    const heading = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    const margin = EdgeInsets.fromLTRB(20, 12, 20, 0);
    final diagnosis = visit.field('diagnosis');
    final complaint = visit.field('chief_complaint');
    final todo = [?visit.field('plan'), ?visit.field('advice')];
    final notes = [
      // without a diagnosis the complaint is already the title
      if (diagnosis != null) (t.chiefComplaint, complaint),
      (t.symptoms, visit.field('symptoms')),
      (t.examination, visit.field('examination')),
      (t.procedures, visit.field('procedures')),
    ].where((n) => n.$2 != null).toList();
    String? round(String k) => visit.number(k)?.round().toString();
    final kg = visit.number('weight_kg');
    final temp = visit.number('temperature_c');
    final vitals = [
      (kg == null ? null : f.kg(kg), t.tabWeights),
      (temp == null ? null : '$temp °C', t.vitalTemp),
      (round('heart_rate'), t.vitalPulse),
      (round('respiratory_rate'), t.vitalBreath),
    ].where((v) => v.$1 != null).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
          child: Row(
            children: [
              DateBlock(visit.date, strong: true),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      diagnosis ?? complaint ?? t.visitTitle,
                      style: const TextStyle(
                        fontSize: 20,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${visit.petName} · ${f.date(visit.date)}',
                      style: muted,
                    ),
                    Text(
                      [visit.clinicName, ?visit.doctorName].join(' · '),
                      style: muted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (todo.isNotEmpty)
          AppCard(
            margin: margin,
            color: AppColors.sageTint,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t.plan,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.sageDark,
                  ),
                ),
                for (final x in todo)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: SelectableText(
                      x,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
              ],
            ),
          ),
        if (visit.prescriptions.isNotEmpty)
          AppCard(
            margin: margin,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t.prescriptions, style: heading),
                for (final p in visit.prescriptions)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        const IconBadge(
                          Icons.medication_outlined,
                          bg: AppColors.grey,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${p['name']}',
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (p['dosage'] != null)
                                Text('${p['dosage']}', style: muted),
                            ],
                          ),
                        ),
                        if (p['quantity'] != null) ...[
                          const SizedBox(width: 10),
                          Text('${p['quantity']} ${p['unit'] ?? ''}'.trim()),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (vitals.isNotEmpty)
          Padding(
            padding: margin,
            child: LayoutBuilder(
              builder: (_, box) => Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final (value, name) in vitals)
                    SizedBox(
                      width: vitals.length == 1
                          ? box.maxWidth
                          : (box.maxWidth - 10) / 2,
                      child: AppCard(
                        margin: EdgeInsets.zero,
                        radius: 16,
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              value!,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(name, style: muted),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (notes.isNotEmpty)
          AppCard(
            margin: margin,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t.examRecord, style: heading),
                for (final (name, text) in notes) ...[
                  const SizedBox(height: 12),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.sageDark,
                    ),
                  ),
                  SelectableText(text!, style: const TextStyle(fontSize: 15.5)),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// What a visit's record says, as plain text inside a referral: complaint, vitals, findings, plan and
/// prescriptions. Empty parts are left out.
class VisitDetails extends StatelessWidget {
  const VisitDetails(this.visit, {super.key});
  final VisitDetail visit;

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    Widget section(String title, String? text) => text == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(height: 2),
                SelectableText(text),
              ],
            ),
          );

    final vitals = [
      if (visit.number('weight_kg') != null) f.kg(visit.number('weight_kg')!),
      if (visit.number('temperature_c') != null)
        t.temperature('${visit.number('temperature_c')}'),
      if (visit.number('heart_rate') != null)
        t.heartRate('${visit.number('heart_rate')!.round()}'),
      if (visit.number('respiratory_rate') != null)
        t.respRate('${visit.number('respiratory_rate')!.round()}'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section(t.chiefComplaint, visit.field('chief_complaint')),
        if (vitals.isNotEmpty) section(t.vitals, vitals.join(' · ')),
        section(t.symptoms, visit.field('symptoms')),
        section(t.examination, visit.field('examination')),
        section(t.diagnosis, visit.field('diagnosis')),
        section(t.procedures, visit.field('procedures')),
        section(t.plan, visit.field('plan')),
        section(t.advice, visit.field('advice')),
        if (visit.prescriptions.isNotEmpty) ...[
          SectionHeader(t.prescriptions),
          for (final p in visit.prescriptions)
            ListTile(
              dense: true,
              leading: const Icon(Icons.medication_outlined),
              title: Text('${p['name']}'),
              subtitle: Text(
                [
                  if (p['quantity'] != null)
                    '${p['quantity']} ${p['unit'] ?? ''}'.trim(),
                  if (p['dosage'] != null) '${p['dosage']}',
                ].join(' · '),
              ),
            ),
        ],
      ],
    );
  }
}
