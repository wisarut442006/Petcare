import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Records a vaccine given at a clinic outside the system (e.g. copied from
/// an old vaccine book). It is tied to this animal and kept in the owner's
/// account only.
Future<void> addOutsideVaccine(
  BuildContext context,
  WidgetRef ref,
  PetGroup pet,
) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _OutsideVaccineForm(pet),
  );
  if (saved == true) {
    ref.invalidate(petOverviewProvider);
    ref.invalidate(outsideVaccinationsProvider);
  }
}

class _OutsideVaccineForm extends ConsumerStatefulWidget {
  const _OutsideVaccineForm(this.pet);
  final PetGroup pet;

  @override
  ConsumerState<_OutsideVaccineForm> createState() =>
      _OutsideVaccineFormState();
}

class _OutsideVaccineFormState extends ConsumerState<_OutsideVaccineForm> {
  final _form = GlobalKey<FormState>();
  final _clinic = TextEditingController();
  final _vaccine = TextEditingController();
  final _note = TextEditingController();
  DateTime? _given;
  DateTime? _next;
  String? _problem;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_clinic, _vaccine, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime? initial, {bool future = false}) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(now.year - 30),
      lastDate: future ? DateTime(now.year + 5) : now,
    );
  }

  Future<void> _save() async {
    final t = Fmt(context).t;
    if (!_form.currentState!.validate()) return;
    if (_given == null) {
      setState(() => _problem = t.required);
      return;
    }
    if (_next != null && !_next!.isAfter(_given!)) {
      setState(() => _problem = t.vaccineNextAfterGiven);
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final g = widget.pet;
    final ok = await runAction(
      context,
      () => ref
          .read(portalApiProvider)
          .addOutsideVaccination(
            petKey: g.key,
            petName: g.name,
            species: g.species,
            clinicName: _clinic.text,
            vaccine: _vaccine.text,
            givenOn: _given!,
            nextDue: _next,
            note: _note.text,
          ),
      done: t.saved,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    String? need(String? v) =>
        (v == null || v.trim().isEmpty) ? t.required : null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t.addOutsideVaccine,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.pet.name} · ${t.outsideVaccineIntro}',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _clinic,
                  maxLength: 150,
                  decoration: InputDecoration(labelText: t.clinicName),
                  validator: need,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _vaccine,
                  maxLength: 150,
                  decoration: InputDecoration(labelText: t.vaccineName),
                  validator: need,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await _pick(_given);
                    if (d != null) setState(() => _given = d);
                  },
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(
                    _given == null
                        ? t.vaccineGivenOn
                        : '${t.vaccineGivenOn}: ${f.date(_given)}',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await _pick(
                      _next ?? _given?.add(const Duration(days: 365)),
                      future: true,
                    );
                    if (d != null) setState(() => _next = d);
                  },
                  icon: const Icon(Icons.update_rounded, size: 18),
                  label: Text(
                    _next == null
                        ? t.vaccineNextDueOptional
                        : t.nextDue(f.date(_next)),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _note,
                  maxLength: 1000,
                  maxLines: 2,
                  minLines: 1,
                  decoration: InputDecoration(labelText: t.note),
                ),
                if (_problem != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _problem!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(t.save),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Deletes one outside-clinic vaccine record, after asking.
Future<void> deleteOutsideVaccine(
  BuildContext context,
  WidgetRef ref,
  Vaccination v,
) async {
  final t = Fmt(context).t;
  if (!await confirmDanger(
    context,
    icon: Icons.delete_outline_rounded,
    title: t.deleteOutsideVaccineTitle(v.name),
    points: [(PointKind.loss, t.deleteOutsideVaccinePoint)],
    ok: t.delete,
  )) {
    return;
  }
  if (!context.mounted) return;
  if (await runAction(
    context,
    () => ref.read(portalApiProvider).deleteOutsideVaccination(v.extVaccId!),
    done: t.deleted,
  )) {
    ref.invalidate(petOverviewProvider);
    ref.invalidate(outsideVaccinationsProvider);
  }
}
