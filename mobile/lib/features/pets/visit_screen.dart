import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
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
              ListTile(
                title: Text(
                  '${visit.petName} · ${f.date(visit.date)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text(
                  [
                    visit.clinicName,
                    if (visit.doctorName != null)
                      '${t.doctor} ${visit.doctorName}',
                  ].join(' · '),
                ),
              ),
              VisitDetails(visit),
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

/// What a visit's record says: complaint, vitals, findings, plan and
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
