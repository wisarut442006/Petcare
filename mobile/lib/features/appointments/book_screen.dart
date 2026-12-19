import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';

/// Request an appointment at a linked clinic. It starts as "pending" until
/// the clinic confirms. Times are the clinic's local (Bangkok) time.
class BookScreen extends ConsumerStatefulWidget {
  const BookScreen({super.key, this.clinicId, this.petId, this.type});

  /// Pre-filled choices (e.g. "book a vaccine for this pet" from home).
  final int? clinicId;
  final int? petId;
  final String? type;

  @override
  ConsumerState<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends ConsumerState<BookScreen> {
  final _reason = TextEditingController();
  int? _clinicId;
  int? _petId;
  int? _doctorId;
  String _type = 'checkup';
  DateTime? _date;
  TimeOfDay? _time;
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _clinicId = widget.clinicId;
    _petId = widget.petId;
    if (apptTypeKeys.contains(widget.type)) _type = widget.type!;
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final t = Fmt(context).t;
    if (_clinicId == null || _petId == null || _date == null || _time == null) {
      setState(() => _problem = t.required);
      return;
    }
    final at = DateTime(
      _date!.year,
      _date!.month,
      _date!.day,
      _time!.hour,
      _time!.minute,
    );
    if (!at.isAfter(DateTime.now())) {
      setState(() => _problem = t.timeInPast);
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final ok = await runAction(
      context,
      () => ref
          .read(portalApiProvider)
          .bookAppointment(
            clinicId: _clinicId!,
            petId: _petId!,
            at: at,
            type: _type,
            doctorId: _doctorId,
            reason: _reason.text,
          ),
      done: t.bookSent,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      ref.invalidate(appointmentsProvider);
      ref.invalidate(petOverviewProvider);
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    final me = ref.watch(meProvider);
    final pets = ref.watch(ownerPetsProvider);

    if (me.clinics.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(t.bookClinic)),
        body: EmptyView(icon: Icons.link_off, text: t.bookNeedsClinic),
      );
    }
    _clinicId ??= me.clinics.length == 1 ? me.clinics.first.clinicId : null;

    final clinicPets = (pets.value?.refs ?? const <PetRef>[])
        .where((r) => !r.isHome && r.clinicId == _clinicId && !r.isDeceased)
        .toList();
    if (clinicPets.length == 1) _petId ??= clinicPets.first.petId;
    final doctors = _clinicId == null
        ? null
        : ref.watch(doctorsProvider(_clinicId!));

    return Scaffold(
      appBar: AppBar(title: Text(t.bookClinic)),
      body: AsyncView(
        value: pets,
        onRetry: () => ref.invalidate(ownerPetsProvider),
        data: (_) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<int>(
              initialValue: _clinicId,
              decoration: InputDecoration(
                labelText: t.clinic,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final c in me.clinics)
                  DropdownMenuItem(value: c.clinicId, child: Text(c.name)),
              ],
              onChanged: (v) => setState(() {
                _clinicId = v;
                _petId = null;
                _doctorId = null;
              }),
            ),
            const SizedBox(height: 16),
            if (_clinicId != null) ...[
              Text(t.pet, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              if (clinicPets.isEmpty)
                Text(t.noPetsAtClinic)
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in clinicPets)
                      ChoiceChip(
                        label: Text(p.name),
                        selected: _petId == p.petId,
                        onSelected: (_) => setState(() => _petId = p.petId),
                      ),
                  ],
                ),
              const SizedBox(height: 16),
            ],
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: InputDecoration(
                labelText: t.apptType,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final k in apptTypeKeys)
                  DropdownMenuItem(value: k, child: Text(f.apptType(k))),
              ],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(_date == null ? t.pickDate : f.date(_date)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date ?? today(),
                        firstDate: today(),
                        lastDate: today().add(const Duration(days: 365)),
                      );
                      if (d != null) setState(() => _date = d);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.schedule),
                    label: Text(_time == null ? t.pickTime : Fmt.clock(_time!)),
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
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (doctors != null)
              DropdownButtonFormField<int?>(
                initialValue: _doctorId,
                decoration: InputDecoration(
                  labelText: t.doctor,
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem<int?>(value: null, child: Text(t.anyDoctor)),
                  for (final d in doctors.value ?? const <Json>[])
                    DropdownMenuItem<int?>(
                      value: (d['user_id'] as num).toInt(),
                      child: Text('${d['full_name']}'),
                    ),
                ],
                onChanged: (v) => setState(() => _doctorId = v),
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _reason,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: '${t.reason} (${t.optional})',
                border: const OutlineInputBorder(),
              ),
            ),
            if (_problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _problem!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(t.bookClinic),
            ),
          ],
        ),
      ),
    );
  }
}
