import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'pet_avatar.dart';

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
  final _nameField = GlobalKey();
  final _name = TextEditingController();
  final _breed = TextEditingController();
  final _color = TextEditingController();
  final _note = TextEditingController();
  String _species = 'dog';
  String _sex = 'unknown';
  bool _neutered = false;
  bool _deceased = false;
  DateTime? _birth;

  /// Picked for a new pet; uploaded once the pet is saved.
  XFile? _photo;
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
    if (!_form.currentState!.validate()) {
      // the name is the only required field; it may be scrolled out of view
      Scrollable.ensureVisible(
        _nameField.currentContext!,
        alignment: 0.3,
        duration: const Duration(milliseconds: 250),
      );
      return;
    }
    final t = Fmt(context).t;
    final messenger = ScaffoldMessenger.of(context);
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
    });
    final key = (result?['pet'] as Map?)?['key'] as String?;
    // The pet is saved by now: a failed photo must not send the form again.
    var photoOk = true;
    if (ok && _photo != null) {
      try {
        await ref.read(portalApiProvider).uploadPetPhoto(key!, _photo!.path);
      } catch (_) {
        photoOk = false;
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    messenger.showSnackBar(
      SnackBar(content: Text(photoOk ? t.saved : t.petSavedPhotoFailed)),
    );
    ref.invalidate(ownerPetsProvider);
    ref.invalidate(petOverviewProvider);
    if (_editing) {
      context.pop();
    } else {
      // a new pet: open it (same-name records to link show up there)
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

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? t.editPet : t.addPet)),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.bg,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: FilledButton(
            onPressed: _busy ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(t.save),
          ),
        ),
      ),
      body: Form(
        key: _form,
        // not a lazy list: every field must stay mounted to be validated
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_editing) ...[
                _PhotoField(
                  photo: _photo,
                  onChanged: _busy ? null : (p) => setState(() => _photo = p),
                ),
                const SizedBox(height: 16),
              ],
              const _PrivateNote(),
              const SizedBox(height: 16),
              KeyedSubtree(
                key: _nameField,
                child: _field(
                  t.petName,
                  _name,
                  hint: t.petNameHint,
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? t.required : null,
                ),
              ),
              const SizedBox(height: 16),
              _Label(t.species),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in speciesKeys)
                    ChoiceChip(
                      label: Text(f.species(s)),
                      showCheckmark: false,
                      selected: _species == s,
                      onSelected: (_) => setState(() => _species = s),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _field(t.breed, _breed, hint: t.breedHint, optional: true),
              const SizedBox(height: 16),
              _Label(t.sex),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  for (final s in sexKeys)
                    ButtonSegment(value: s, label: Text(f.sex(s))),
                ],
                selected: {_sex},
                onSelectionChanged: (v) => setState(() => _sex = v.first),
              ),
              const SizedBox(height: 8),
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
              _field(t.color, _color, optional: true),
              const SizedBox(height: 16),
              _field(
                t.note,
                _note,
                optional: true,
                maxLength: 1000,
                maxLines: 3,
              ),
              if (_editing)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.deceased),
                  value: _deceased,
                  onChanged: (v) => setState(() => _deceased = v),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// A text field with its name above the box.
  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    bool optional = false,
    int maxLength = 100,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    final name = optional ? '$label (${Fmt(context).t.optional})' : label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: _Label(name)),
        Semantics(
          label: name,
          child: TextFormField(
            controller: controller,
            maxLength: maxLength,
            maxLines: maxLines,
            decoration: InputDecoration(hintText: hint, counterText: ''),
            validator: validator,
            // once shown, the message goes away as soon as it is fixed
            autovalidateMode: AutovalidateMode.onUserInteraction,
          ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );
}

/// What the owner adds stays in their account.
class _PrivateNote extends StatelessWidget {
  const _PrivateNote();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.sageTint.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.lock_outline, size: 18, color: AppColors.sageDark),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            Fmt(context).t.homePetNote,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.ink),
          ),
        ),
      ],
    ),
  );
}

/// The new pet's photo: a round placeholder to tap, then a preview.
class _PhotoField extends ConsumerWidget {
  const _PhotoField({required this.photo, required this.onChanged});
  final XFile? photo;
  final ValueChanged<XFile?>? onChanged;

  static const _size = 120.0;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final t = Fmt(context).t;
    final source = await showModalBottomSheet<ImageSource>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(t.petPhotoTake),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t.petPhotoPick),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null || !context.mounted) return;
    final picked = await pickPetPhoto(context, ref, source);
    if (picked != null && context.mounted) onChanged?.call(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final photo = this.photo;
    final pick = onChanged == null ? null : () => _pick(context, ref);

    return Column(
      children: [
        Semantics(
          button: true,
          label: photo == null ? t.petPhotoAdd : t.petPhotoChange,
          child: Stack(
            children: [
              Material(
                color: AppColors.sageTint,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const Key('new-pet-photo'),
                  onTap: pick,
                  child: SizedBox.square(
                    dimension: _size,
                    child: photo == null
                        ? const Icon(
                            Icons.pets,
                            size: 52,
                            color: AppColors.sage,
                          )
                        : Image.file(
                            File(photo.path),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.image_outlined,
                              size: 40,
                              color: AppColors.sage,
                            ),
                          ),
                  ),
                ),
              ),
              if (photo == null)
                Positioned(
                  right: 0,
                  bottom: 2,
                  child: IgnorePointer(
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.sage,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.bg, width: 3),
                      ),
                      child: const Icon(
                        Icons.photo_camera_outlined,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (photo == null) ...[
          ExcludeSemantics(
            child: Text(
              t.petPhotoAdd,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(color: AppColors.sageDark),
            ),
          ),
          Text(
            t.petPhotoAddSub,
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ] else
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.sageTint,
                  foregroundColor: AppColors.sageDark,
                ),
                onPressed: pick,
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: Text(t.petPhotoChange),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                onPressed: onChanged == null ? null : () => onChanged!(null),
                child: Text(t.petPhotoClear),
              ),
            ],
          ),
      ],
    );
  }
}
