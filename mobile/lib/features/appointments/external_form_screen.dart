import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';

/// What the outside-appointment form starts from.
class ExternalFormArgs {
  const ExternalFormArgs._({this.editing, this.draft, this.slipId, this.note});

  /// Edit a saved outside appointment.
  factory ExternalFormArgs.edit(Appointment a) =>
      ExternalFormArgs._(editing: a);

  /// A new one filled in from a scanned slip (the owner checks it).
  factory ExternalFormArgs.scanned(SlipDraft d, int slipId) =>
      ExternalFormArgs._(draft: d, slipId: slipId);

  /// A new one with the slip photo attached, to fill in by hand.
  factory ExternalFormArgs.photoOnly(int slipId, String note) =>
      ExternalFormArgs._(slipId: slipId, note: note);

  final Appointment? editing;
  final SlipDraft? draft;
  final int? slipId;

  /// A message shown on top (why the form was not filled in).
  final String? note;
}

/// An appointment at a clinic outside the system, kept in the owner's account only.
class ExternalFormScreen extends ConsumerStatefulWidget {
  const ExternalFormScreen({super.key, this.initial});
  final ExternalFormArgs? initial;

  @override
  ConsumerState<ExternalFormScreen> createState() => _ExternalFormScreenState();
}

class _ExternalFormScreenState extends ConsumerState<ExternalFormScreen> {
  final _form = GlobalKey<FormState>();
  final _clinic = TextEditingController();
  final _phone = TextEditingController();
  final _hn = TextEditingController();
  final _petName = TextEditingController();
  final _vaccines = TextEditingController();
  final _note = TextEditingController();
  final _clinicFocus = FocusNode();
  String? _species;
  String? _petKey;
  String _type = 'checkup';
  DateTime? _date;
  TimeOfDay? _time;
  int? _slipId;
  Set<String> _uncertain = {};
  bool _busy = false;
  bool _dateMissing = false;

  Appointment? get _editing => widget.initial?.editing;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    final a = i?.editing;
    final d = i?.draft;
    _slipId = i?.slipId ?? a?.slipId;
    if (a != null) {
      _clinic.text = a.clinicName;
      _phone.text = a.clinicPhone ?? '';
      _hn.text = a.clinicHn ?? '';
      _petName.text = a.petName;
      _petKey = a.petKey;
      _species = a.species;
      _type = a.type;
      _date = a.date ?? a.at;
      _time = a.hasTime && a.at != null ? TimeOfDay.fromDateTime(a.at!) : null;
      _vaccines.text = a.vaccines.join(', ');
      _note.text = a.detail ?? '';
    } else if (d != null) {
      _clinic.text = d.clinicName ?? '';
      _phone.text = d.clinicPhone ?? '';
      _hn.text = d.clinicHn ?? '';
      _petName.text = d.petName ?? '';
      _species = speciesKeys.contains(d.species) ? d.species : null;
      _type = apptTypeKeys.contains(d.type) ? d.type! : 'checkup';
      _date = d.date;
      final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(d.time ?? '');
      _time = m == null
          ? null
          : TimeOfDay(hour: int.parse(m[1]!), minute: int.parse(m[2]!));
      _vaccines.text = d.vaccines.join(', ');
      _note.text = d.note ?? '';
      _uncertain = d.uncertain.toSet();
    }
  }

  @override
  void dispose() {
    for (final c in [_clinic, _phone, _hn, _petName, _vaccines, _note]) {
      c.dispose();
    }
    _clinicFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = Fmt(context).t;
    final valid = _form.currentState!.validate();
    setState(() => _dateMissing = _date == null);
    if (!valid || _date == null) return;
    setState(() => _busy = true);
    String two(int n) => n.toString().padLeft(2, '0');
    final body = <String, dynamic>{
      'clinic_name': _clinic.text.trim(),
      'clinic_phone': _phone.text.trim(),
      'clinic_hn': _hn.text.trim(),
      'pet_name': _petName.text.trim(),
      'pet_key': _petKey,
      'species': _species,
      'appointment_date': apiDate(_date!),
      'appointment_time': _time == null
          ? null
          : '${two(_time!.hour)}:${two(_time!.minute)}',
      'type': _type,
      'vaccines': _type == 'vaccine'
          ? _vaccines.text
                .split(RegExp(r'[,\n]'))
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList()
          : <String>[],
      'note': _note.text.trim(),
      'slip_id': _slipId,
      if (_editing != null) 'status': _editing!.status,
    };
    final ok = await runAction(
      context,
      () => ref
          .read(portalApiProvider)
          .saveExternalAppointment(body, id: _editing?.id),
      done: t.externalSaved,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      ref.invalidate(appointmentsProvider);
      ref.invalidate(petOverviewProvider);
      context.pop();
    }
  }

  InputDecoration _deco(String label, String field, {bool optional = false}) {
    final t = Fmt(context).t;
    final unsure = _uncertain.contains(field);
    return InputDecoration(
      labelText: optional ? '$label (${t.optional})' : label,
      border: const OutlineInputBorder(),
      helperText: unsure ? t.scanUncertain : null,
      helperStyle: unsure ? TextStyle(color: Colors.orange.shade800) : null,
      enabledBorder: unsure
          ? OutlineInputBorder(
              borderSide: BorderSide(color: Colors.orange.shade700, width: 2),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    final pets = ref.watch(ownerPetsProvider).value;
    final suggestClinics =
        ref.watch(appointmentsProvider).value?.suggestClinics ?? const <Json>[];
    final i = widget.initial;

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing != null ? t.editAppointment : t.addExternal),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (i?.note != null || i?.draft != null)
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(i?.note ?? t.scanFilled),
                ),
              ),
            Text(t.externalNote, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            Autocomplete<String>(
              textEditingController: _clinic,
              focusNode: _clinicFocus,
              optionsBuilder: (v) {
                final q = v.text.trim().toLowerCase();
                return suggestClinics
                    .map((c) => '${c['clinic_name']}')
                    .where((n) => q.isEmpty || n.toLowerCase().contains(q));
              },
              onSelected: (name) {
                _clinic.text = name;
                final phone = suggestClinics.firstWhere(
                  (c) => c['clinic_name'] == name,
                  orElse: () => const {},
                )['clinic_phone'];
                if (phone != null && _phone.text.isEmpty) {
                  _phone.text = '$phone';
                }
              },
              fieldViewBuilder: (context, controller, focus, onSubmit) =>
                  TextFormField(
                    controller: controller,
                    focusNode: focus,
                    maxLength: 150,
                    decoration: _deco(t.clinicName, 'clinic_name'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? t.required : null,
                  ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: _deco(
                      t.clinicPhone,
                      'clinic_phone',
                      optional: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _hn,
                    decoration: _deco(t.clinicHn, 'clinic_hn', optional: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (pets != null && pets.groups.isNotEmpty) ...[
              DropdownButtonFormField<String?>(
                initialValue: pets.groups.any((g) => g.keys.contains(_petKey))
                    ? pets.groups
                          .firstWhere((g) => g.keys.contains(_petKey))
                          .key
                    : null,
                decoration: InputDecoration(
                  labelText: t.linkToPet,
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(t.noPetLink),
                  ),
                  for (final g in pets.groups)
                    DropdownMenuItem<String?>(
                      value: g.key,
                      child: Text('${speciesEmoji(g.species)} ${g.name}'),
                    ),
                ],
                onChanged: (key) => setState(() {
                  _petKey = key;
                  final g = pets.groups.where((g) => g.key == key).firstOrNull;
                  if (g != null) {
                    _petName.text = g.name;
                    _species = g.species;
                  }
                }),
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _petName,
              maxLength: 100,
              decoration: _deco(t.petName, 'pet_name'),
              validator: (v) => (v ?? '').trim().isEmpty ? t.required : null,
            ),
            DropdownButtonFormField<String?>(
              initialValue: _species,
              decoration: _deco(t.species, 'species', optional: true),
              items: [
                DropdownMenuItem<String?>(value: null, child: Text(t.notSet)),
                for (final s in speciesKeys)
                  DropdownMenuItem<String?>(
                    value: s,
                    child: Text('${speciesEmoji(s)} ${f.species(s)}'),
                  ),
              ],
              onChanged: (v) => setState(() => _species = v),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style:
                        _uncertain.contains('appointment_date') || _dateMissing
                        ? OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: Colors.orange.shade700,
                              width: 2,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(_date == null ? t.pickDate : f.date(_date)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date ?? today(),
                        firstDate: DateTime(today().year - 5),
                        lastDate: DateTime(today().year + 3),
                      );
                      if (d != null) setState(() => _date = d);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: _uncertain.contains('appointment_time')
                        ? OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: Colors.orange.shade700,
                              width: 2,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.schedule),
                    label: Text(
                      _time == null ? t.timeOptional : Fmt.clock(_time!),
                    ),
                    onPressed: () async {
                      final tm = await showTimePicker(
                        context: context,
                        initialTime:
                            _time ?? const TimeOfDay(hour: 10, minute: 0),
                        builder: (c, child) => MediaQuery(
                          data: MediaQuery.of(c)
                              .copyWith(alwaysUse24HourFormat: true),
                          child: child!,
                        ),
                      );
                      if (tm != null) setState(() => _time = tm);
                    },
                    onLongPress: () => setState(() => _time = null),
                  ),
                ),
              ],
            ),
            if (_dateMissing)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  t.pickDate,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: _deco(t.apptType, 'type'),
              items: [
                for (final k in apptTypeKeys)
                  DropdownMenuItem(value: k, child: Text(f.apptType(k))),
              ],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            if (_type == 'vaccine') ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _vaccines,
                decoration: _deco(t.vaccinesList, 'vaccines', optional: true),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              maxLength: 1000,
              maxLines: 3,
              decoration: _deco(t.note, 'note', optional: true),
            ),
            if (_slipId != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.image_outlined),
                title: Text(t.slipPhoto),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _slipId = null),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(t.save),
            ),
          ],
        ),
      ),
    );
  }
}
