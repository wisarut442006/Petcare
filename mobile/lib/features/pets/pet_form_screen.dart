import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';

/// Add a pet the owner keeps at home, or edit one ([editKey] = `h<id>`).
/// Clinic records cannot be edited here: the clinic owns them.
class PetFormScreen extends ConsumerStatefulWidget {
  const PetFormScreen({super.key, this.editKey});
  final String? editKey;

  @override
  ConsumerState<PetFormScreen> createState() => _PetFormScreenState();
}

class _PetFormScreenState extends ConsumerState<PetFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _breed = TextEditingController();
  final _color = TextEditingController();
  final _note = TextEditingController();
  String _species = 'dog';
  String _sex = 'unknown';
  bool _neutered = false;
  bool _deceased = false;
  DateTime? _birth;
  bool _loaded = false;
  bool _busy = false;

  bool get _editing => widget.editKey != null;

  @override
  void dispose() {
    for (final c in [_name, _breed, _color, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(PetRef r) {
    if (_loaded) return;
    _loaded = true;
    _name.text = r.name;
    _breed.text = r.breed ?? '';
    _color.text = r.color ?? '';
    _note.text = r.note ?? '';
    _species = speciesKeys.contains(r.species) ? r.species : 'other';
    _sex = sexKeys.contains(r.sex) ? r.sex : 'unknown';
    _neutered = r.neutered;
    _deceased = r.isDeceased;
    _birth = r.birthDate;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final t = Fmt(context).t;
    setState(() => _busy = true);
    Json? result;
    final ok = await runAction(context, () async {
      result = await ref.read(portalApiProvider).saveHomePet({
        'name': _name.text.trim(),
        'species': _species,
        'breed': _breed.text.trim(),
        'sex': _sex,
        'neutered': _neutered,
        'birth_date': _birth == null ? null : apiDate(_birth!),
        'color': _color.text.trim(),
        'note': _note.text.trim(),
        'is_deceased': _deceased,
      }, key: widget.editKey);
    }, done: t.saved);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    ref.invalidate(ownerPetsProvider);
    ref.invalidate(petOverviewProvider);
    if (_editing) {
      context.pop();
    } else {
      // a new pet: open it (same-name records to link show up there)
      final key = (result?['pet'] as Map?)?['key'] as String?;
      key == null ? context.pop() : context.pushReplacement('/pet/$key');
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;

    if (_editing && !_loaded) {
      final pets = ref.watch(ownerPetsProvider);
      final r = pets.value?.ref(widget.editKey!);
      if (r != null) {
        _fill(r);
      } else {
        return Scaffold(
          appBar: AppBar(title: Text(t.editPet)),
          body: AsyncView(
            value: pets,
            onRetry: () => ref.invalidate(ownerPetsProvider),
            data: (_) => const SizedBox.shrink(),
          ),
        );
      }
    }

    InputDecoration deco(String label, {bool optional = false}) =>
        InputDecoration(
          labelText: optional ? '$label (${t.optional})' : label,
          border: const OutlineInputBorder(),
        );

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? t.editPet : t.addPet)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(t.homePetNote, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              maxLength: 100,
              decoration: deco(t.petName),
              validator: (v) => (v ?? '').trim().isEmpty ? t.required : null,
            ),
            const SizedBox(height: 8),
            Text(t.species, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in speciesKeys)
                  ChoiceChip(
                    label: Text('${speciesEmoji(s)} ${f.species(s)}'),
                    selected: _species == s,
                    onSelected: (_) => setState(() => _species = s),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _breed,
              maxLength: 100,
              decoration: deco(t.breed, optional: true),
            ),
            const SizedBox(height: 8),
            Text(t.sex, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: [
                for (final s in sexKeys)
                  ButtonSegment(value: s, label: Text(f.sex(s))),
              ],
              selected: {_sex},
              onSelectionChanged: (v) => setState(() => _sex = v.first),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.neutered),
              value: _neutered,
              onChanged: (v) => setState(() => _neutered = v),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cake_outlined),
              title: Text('${t.birthDate} (${t.optional})'),
              subtitle: Text(_birth == null ? t.notSet : f.date(_birth)),
              trailing: _birth == null
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _birth = null),
                    ),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _birth ?? today(),
                  firstDate: DateTime(1990),
                  lastDate: today(),
                );
                if (d != null) setState(() => _birth = d);
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _color,
              maxLength: 100,
              decoration: deco(t.color, optional: true),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _note,
              maxLength: 1000,
              maxLines: 3,
              decoration: deco(t.note, optional: true),
            ),
            if (_editing)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t.deceased),
                value: _deceased,
                onChanged: (v) => setState(() => _deceased = v),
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
