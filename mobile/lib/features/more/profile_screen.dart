import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/format.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/auth_widgets.dart';
import '../pets/pet_avatar.dart';
import '../pets/shared_files.dart';

/// The account's round photo: the owner's own (only they see it), else the
/// first letter of their name.
class UserAvatar extends ConsumerWidget {
  const UserAvatar({super.key, this.radius = 24});
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return PetAvatar(
      me.fullName,
      seed: 'user',
      radius: radius,
      photoUrl: me.avatarUrl,
    );
  }
}

/// Light-sky pill, as in the mockups (the theme's tonal button is peach).
final _pill = FilledButton.styleFrom(
  backgroundColor: AppColors.sageTint,
  foregroundColor: AppColors.sageDark,
  minimumSize: const Size(0, 40),
  padding: const EdgeInsets.symmetric(horizontal: 16),
  textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
);

/// A round photo with a small camera button on its corner.
class _AvatarWithCamera extends StatelessWidget {
  const _AvatarWithCamera({required this.radius, required this.onCamera});
  final double radius;
  final VoidCallback onCamera;

  @override
  Widget build(BuildContext context) {
    final t = Fmt(context).t;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: UserAvatar(radius: radius),
        ),
        Positioned(
          right: -4,
          bottom: 0,
          child: Material(
            color: AppColors.sage,
            shape: const CircleBorder(
              side: BorderSide(color: AppColors.bg, width: 3),
            ),
            child: IconButton(
              key: const ValueKey('avatar-camera'),
              tooltip: t.avatarChange,
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              icon: const Icon(
                Icons.photo_camera_outlined,
                color: Colors.white,
                size: 20,
              ),
              onPressed: onCamera,
            ),
          ),
        ),
      ],
    );
  }
}

/// The owner's profile: photo, name, a few counts and the account details.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final me = ref.watch(meProvider);
    final pets = ref.watch(ownerPetsProvider).value?.groups.length;
    final upcoming = ref
        .watch(appointmentsProvider)
        .value
        ?.items
        .where((a) => a.isUpcoming)
        .length;
    final google = ref.watch(settingsProvider).value?.profile['google_linked'];

    return Scaffold(
      appBar: AppBar(
        title: Text(t.profileTitle),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              key: const ValueKey('profile-edit'),
              style: _pill,
              onPressed: () => context.push('/profile/edit'),
              child: Text(t.edit),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Center(
            child: _AvatarWithCamera(
              radius: 52,
              onCamera: () => editAvatar(context, ref),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            me.fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          ),
          if (me.createdAt != null)
            Text(
              t.profileSince(f.monthYear(me.createdAt!)),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, color: AppColors.muted),
            ),
          const SizedBox(height: 8),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 14,
                    color: AppColors.sageDark,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      t.profilePhotoPrivate,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _Stat(pets, t.profileStatPets),
              const SizedBox(width: 10),
              _Stat(me.clinics.length, t.profileStatClinics),
              const SizedBox(width: 10),
              _Stat(upcoming, t.profileStatUpcoming),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _InfoRow(
                  icon: Icons.person_outline,
                  label: t.fullName,
                  value: me.fullName,
                ),
                const _Line(),
                _InfoRow(
                  icon: Icons.phone_outlined,
                  label: t.phone,
                  value: me.phone ?? t.profileNoPhone,
                ),
                const _Line(),
                _InfoRow(
                  icon: Icons.mail_outline,
                  label: t.profileEmailLogin,
                  value: me.email,
                  trailing: Tooltip(
                    message: t.profileEmailLockedShort,
                    child: const Icon(
                      Icons.lock_outline,
                      size: 18,
                      color: AppColors.muted,
                    ),
                  ),
                ),
                if (google != null) ...[
                  const _Line(),
                  _InfoRow(
                    icon: Icons.g_mobiledata_rounded,
                    label: t.googleAccount,
                    value: google == true
                        ? t.profileGoogleOn
                        : t.profileGoogleOff,
                    trailing: google == true
                        ? Tag(
                            t.googleLinked,
                            bg: AppColors.mint,
                            color: AppColors.mintInk,
                          )
                        : null,
                    onTap: google == true
                        ? null
                        : () => context.push('/settings/security'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final int? value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            value?.toString() ?? '–',
            style: const TextStyle(
              fontSize: 22,
              height: 1.25,
              fontWeight: FontWeight.w600,
              color: AppColors.sageDark,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
        ],
      ),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 62),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.grey,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: AppColors.sageDark),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.muted,
                    ),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) => const Divider(
    height: 1,
    indent: 16,
    endIndent: 16,
    color: AppColors.line,
  );
}

/// Edit name and phone (the e-mail is the sign-in and stays), and the photo.
class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditState();
}

class _ProfileEditState extends ConsumerState<ProfileEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: ref.read(meProvider).fullName);
  late final _phone = TextEditingController(
    text: ref.read(meProvider).phone ?? '',
  );
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final t = Fmt(context).t;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(portalApiProvider).updateSettings({
        'full_name': _name.text.trim(),
        'phone': _phone.text.trim(),
      });
      // close first: re-reading the profile rebuilds the router's pages
      final auth = ref.read(authProvider.notifier);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.saved)));
      context.pop();
      await auth.reloadMe();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Fmt(context).t;
    final me = ref.watch(meProvider);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: t.close,
          onPressed: () => context.pop(),
        ),
        title: Text(t.editProfile),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            const Center(child: UserAvatar(radius: 52)),
            const SizedBox(height: 10),
            Center(
              child: FilledButton.icon(
                key: const ValueKey('avatar-change'),
                style: _pill,
                onPressed: () => editAvatar(context, ref),
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: Text(t.avatarChange),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              key: const ValueKey('profile-name'),
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: t.fullName),
              validator: (v) => (v ?? '').trim().isEmpty ? t.required : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const ValueKey('profile-phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: t.phone),
              validator: (v) => validatePhone(t, v),
            ),
            const SizedBox(height: 14),
            TextFormField(
              initialValue: me.email,
              enabled: false,
              decoration: InputDecoration(
                labelText: t.email,
                suffixIcon: const Icon(Icons.lock_outline, size: 20),
                helperText: t.profileEmailLocked,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: AppColors.butter,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 20,
                    color: AppColors.butterInk,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t.profileClinicNote,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: Color(0xFF5C3A0A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            FormError(_error),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: BusyButton(
            key: const ValueKey('profile-save'),
            busy: _busy,
            label: t.save,
            onPressed: _save,
          ),
        ),
      ),
    );
  }
}

/// Take, choose, view or remove the account's profile photo. It is kept with
/// the account only; no clinic sees it.
Future<void> editAvatar(BuildContext context, WidgetRef ref) async {
  final t = Fmt(context).t;
  final me = ref.read(meProvider);
  final photoUrl = me.avatarUrl;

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
                t.avatarTitle,
                style: Theme.of(c).textTheme.titleMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 14,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      t.profilePhotoPrivate,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (photoUrl != null)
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
            if (photoUrl != null) ...[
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
                  label: Text(t.avatarDelete),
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
  final auth = ref.read(authProvider.notifier);
  switch (action) {
    case 'view':
      openImageViewer(context, url: photoUrl!, title: me.fullName);
    case 'camera' || 'gallery':
      final XFile? photo;
      try {
        photo = await ImagePicker().pickImage(
          source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
          preferredCameraDevice: CameraDevice.front,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 88,
        );
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(errorMessage(context, e))));
        }
        return;
      }
      if (photo == null || !context.mounted) return;
      await runAction(context, () async {
        await api.uploadAvatar(photo!.path);
        await auth.reloadMe();
      }, done: t.petPhotoSaved);
    case 'delete':
      final ok = await confirmDanger(
        context,
        icon: Icons.delete_outline,
        title: t.avatarDeleteTitle,
        points: [
          (PointKind.loss, t.avatarDeleteLoss),
          (PointKind.safe, t.avatarDeleteSafe),
        ],
        ok: t.avatarDelete,
      );
      if (!ok || !context.mounted) return;
      await runAction(context, () async {
        await api.deleteAvatar();
        await auth.reloadMe();
      }, done: t.petPhotoDeleted);
  }
}
