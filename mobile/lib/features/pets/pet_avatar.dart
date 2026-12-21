import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_error.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'shared_files.dart';

/// A round avatar: the profile photo when [photoUrl] is given (behind the
/// sign-in token), otherwise — and while it loads — the first letter.
class PetAvatar extends ConsumerWidget {
  const PetAvatar(
    this.name, {
    super.key,
    this.seed,
    this.radius = 22,
    this.ring = false,
    this.photoUrl,
  });
  final String name;

  /// What picks the colour; defaults to the name.
  final String? seed;
  final double radius;

  /// White disc, for avatars that sit on their own pastel (a pet's header).
  final bool ring;

  final String? photoUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (bg, fg) = AppColors.pastelFor(seed ?? name);
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first;
    final bytes = photoUrl == null
        ? null
        : ref.watch(authBytesProvider(photoUrl!)).value;
    return Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: ring ? Colors.white : bg,
        shape: BoxShape.circle,
        border: ring ? Border.all(color: bg, width: 3) : null,
      ),
      child: bytes != null && bytes.isNotEmpty
          ? Image.memory(
              bytes,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => _letter(letter, fg),
            )
          : _letter(letter, fg),
    );
  }

  Widget _letter(String letter, Color fg) => Text(
    letter,
    style: TextStyle(
      color: fg,
      fontSize: radius * 0.85,
      fontWeight: FontWeight.w600,
      height: 1.1,
    ),
  );
}

/// An animal's avatar: the owner's own photo of it, if they set one.
/// (A clinic's photo of the patient is never shown here.)
class GroupAvatar extends StatelessWidget {
  const GroupAvatar(
    this.group, {
    super.key,
    this.radius = 22,
    this.ring = false,
  });
  final PetGroup group;
  final double radius;
  final bool ring;

  @override
  Widget build(BuildContext context) => PetAvatar(
    group.name,
    seed: group.key,
    radius: radius,
    ring: ring,
    photoUrl: group.photoUrl,
  );
}

/// The clinic's details (allergies…) behind a clinic record.
ClinicPet? clinicPetOf(PortalSummary s, PetRef m) => m.petId == null
    ? null
    : s.pets.where((p) => p.petId == m.petId).firstOrNull;

/// Opens the camera or the gallery; tests replace it.
final photoPickerProvider = Provider<Future<XFile?> Function(ImageSource)>(
  (_) =>
      (source) => ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 88,
      ),
);

/// Takes or picks a photo; null when the person closed it or it failed
/// (the reason is shown).
Future<XFile?> pickPetPhoto(
  BuildContext context,
  WidgetRef ref,
  ImageSource source,
) async {
  try {
    return await ref.read(photoPickerProvider)(source);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorMessage(context, e))));
    }
    return null;
  }
}

/// Change, view or remove the animal's photo. It is the owner's own: kept
/// with their account only, on the record that holds it (or the main one),
/// and no clinic sees it.
Future<void> editPetPhoto(
  BuildContext context,
  WidgetRef ref,
  PetGroup group,
) async {
  final t = Fmt(context).t;
  final key = group.photoKey ?? group.key;
  final photoUrl = group.photoUrl;
  final hasPhoto = photoUrl != null;

  final action = await showModalBottomSheet<String>(
    useRootNavigator: true,
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                t.petPhotoTitle(group.name),
                style: Theme.of(c).textTheme.titleMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                t.petPhotoWhere,
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.zoom_in_rounded),
                title: Text(t.petPhotoView),
                onTap: () => Navigator.pop(c, 'view'),
              ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(t.petPhotoTake),
              onTap: () => Navigator.pop(c, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t.petPhotoPick),
              onTap: () => Navigator.pop(c, 'gallery'),
            ),
            if (hasPhoto) ...[
              const Divider(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                    textStyle: const TextStyle(fontSize: 13),
                  ),
                  onPressed: () => Navigator.pop(c, 'delete'),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(t.petPhotoDelete),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
  if (action == null || !context.mounted) return;

  final api = ref.read(portalApiProvider);
  switch (action) {
    case 'view':
      openImageViewer(context, url: photoUrl!, title: group.name);
    case 'camera' || 'gallery':
      final photo = await pickPetPhoto(
        context,
        ref,
        action == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      if (photo == null || !context.mounted) return;
      await runAction(context, () async {
        await api.uploadPetPhoto(key, photo.path);
        _refresh(ref);
      }, done: t.petPhotoSaved);
    case 'delete':
      final ok = await confirmDanger(
        context,
        icon: Icons.delete_outline,
        title: t.petPhotoDeleteTitle(group.name),
        points: [
          (PointKind.loss, t.petPhotoDeleteLoss),
          (PointKind.safe, t.petPhotoDeleteSafe),
        ],
        ok: t.petPhotoDelete,
      );
      if (!ok || !context.mounted) return;
      await runAction(context, () async {
        await api.deletePetPhoto(key);
        _refresh(ref);
      }, done: t.petPhotoDeleted);
  }
}

void _refresh(WidgetRef ref) {
  ref.invalidate(ownerPetsProvider);
  ref.invalidate(petOverviewProvider);
}
