import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/auth/google_auth.dart';
import '../../core/format.dart';
import '../../core/portal_api.dart';
import '../../core/push.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/auth_widgets.dart';
import '../pets/pet_avatar.dart';

/// Account, notification settings, referrals, privacy, sign-out.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final me = ref.watch(meProvider);
    final settings = ref.watch(settingsProvider);
    final unread = ref.watch(notificationsProvider).value?.unread ?? 0;
    final pushAllowed = ref.watch(pushPermissionProvider).value;
    final api = ref.read(portalApiProvider);

    Future<void> setPref(String key, Object value) async {
      final ok = await runAction(
        context,
        () => api.updateSettings({
          'prefs': {key: value},
        }),
      );
      if (ok) ref.invalidate(settingsProvider);
    }

    /// Turning phone notifications on also asks the phone for permission
    /// (if it was refused before, Android only allows it from its settings).
    Future<void> setPush(bool on) async {
      await setPref('push', on);
      if (!on || pushAllowed != false) return;
      final push = ref.read(pushMessagingProvider);
      if (await push.requestPermission()) {
        await ref.read(pushRegistrarProvider).register().catchError((_) {});
      } else if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.pushBlocked)));
      }
      ref.invalidate(pushPermissionProvider);
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: Text(
          t.navMore,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          TileGroup(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                leading: PetAvatar(me.fullName, radius: 24),
                title: Text(me.fullName),
                subtitle: Text(
                  [me.email, if (me.phone != null) me.phone!].join(' · '),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: t.editProfile,
                  onPressed: () => _editProfile(context, ref),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TileGroup(
            children: [
              ListTile(
                leading: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: const Icon(Icons.notifications_outlined),
                ),
                title: Text(t.notificationsTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/notifications'),
              ),
              ListTile(
                leading: const Icon(Icons.qr_code_2),
                title: Text(t.referralsTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/referrals'),
              ),
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(t.billsTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/bills'),
              ),
            ],
          ),

          SectionHeader(t.linkedClinicsTitle),
          TileGroup(
            children: [
              if (me.clinics.isEmpty)
                ListTile(
                  leading: const Icon(Icons.link_off),
                  title: Text(t.noLinkedClinics),
                  subtitle: Text(t.homeNoClinic),
                )
              else
                for (final c in me.clinics)
                  ListTile(
                    leading: const Icon(Icons.local_hospital_outlined),
                    title: Text(c.name),
                    subtitle: Text(
                      [
                        if (c.province != null) c.province!,
                        if (c.hn != null) t.hnAt(c.hn!),
                      ].join(' · '),
                    ),
                  ),
            ],
          ),

          SectionHeader(t.notifySection),
          AsyncView(
            value: settings,
            onRetry: () => ref.invalidate(settingsProvider),
            data: (s) => TileGroup(
              children: [
                SwitchListTile(
                  key: const ValueKey('pref-push'),
                  title: Text(t.prefPush),
                  subtitle: pushAllowed == false && s.prefs.flag('push')
                      ? Text(t.pushBlocked)
                      : null,
                  value: s.prefs.flag('push'),
                  onChanged: setPush,
                ),
                SwitchListTile(
                  title: Text(t.prefAppointmentUpdates),
                  value: s.prefs.flag('appointment_updates'),
                  onChanged: (v) => setPref('appointment_updates', v),
                ),
                SwitchListTile(
                  title: Text(t.prefAppointmentReminder),
                  value: s.prefs.flag('appointment_reminder'),
                  onChanged: (v) => setPref('appointment_reminder', v),
                ),
                if (s.prefs.flag('appointment_reminder'))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(t.prefReminderHours),
                        const SizedBox(height: 10),
                        SegmentedButton<int>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: 3,
                              label: Text(t.hoursBefore(3)),
                            ),
                            ButtonSegment(
                              value: 24,
                              label: Text(t.hoursBefore(24)),
                            ),
                          ],
                          selected: {s.prefs.reminderHours},
                          onSelectionChanged: (v) =>
                              setPref('reminder_hours', v.first),
                        ),
                      ],
                    ),
                  ),
                SwitchListTile(
                  title: Text(t.prefVaccineReminder),
                  value: s.prefs.flag('vaccine_reminder'),
                  onChanged: (v) => setPref('vaccine_reminder', v),
                ),
                SwitchListTile(
                  title: Text(t.prefEmail),
                  value: s.prefs.flag('email'),
                  onChanged: (v) => setPref('email', v),
                ),
              ],
            ),
          ),

          SectionHeader(t.privacySection),
          TileGroup(
            children: [
              SwitchListTile(
                title: Text(t.aiScanSetting),
                subtitle: Text(t.aiScanSettingSub),
                value: me.aiScanConsent,
                onChanged: (v) => runAction(
                  context,
                  () => ref.read(authProvider.notifier).setAiScanConsent(v),
                  done: t.saved,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(t.privacyNotice),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: openPrivacyNotice,
              ),
            ],
          ),

          SectionHeader(t.securitySection),
          TileGroup(
            children: [
              Builder(
                builder: (context) {
                  final hasPassword =
                      settings.value?.profile['has_password'] != false;
                  return ListTile(
                    leading: const Icon(Icons.lock_outline),
                    title: Text(hasPassword ? t.changePassword : t.setPassword),
                    subtitle: hasPassword ? null : Text(t.noPasswordYet),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/password', extra: hasPassword),
                  );
                },
              ),
              if (settings.value != null)
                _GoogleTile(
                  linked: settings.value!.profile['google_linked'] == true,
                  email: me.email,
                ),
            ],
          ),

          SectionHeader(t.aboutSection),
          TileGroup(
            children: [
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: Text(t.settingsTitle),
                subtitle: Text(t.settingsLanguage),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/settings'),
              ),
              ListTile(
                leading: Icon(
                  Icons.logout,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  t.logout,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                onTap: () async {
                  if (await confirm(
                    context,
                    t.logoutConfirm,
                    ok: t.logout,
                    danger: true,
                  )) {
                    await ref.read(authProvider.notifier).logout();
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _editProfile(BuildContext context, WidgetRef ref) async {
  final t = Fmt(context).t;
  final me = ref.read(meProvider);
  final name = TextEditingController(text: me.fullName);
  final phone = TextEditingController(text: me.phone ?? '');
  final form = GlobalKey<FormState>();
  final save = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(t.editProfile),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: name,
              decoration: InputDecoration(labelText: t.fullName),
              validator: (v) => (v ?? '').trim().isEmpty ? t.required : null,
            ),
            TextFormField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: t.phone),
              validator: (v) => validatePhone(t, v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(t.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) Navigator.pop(c, true);
          },
          child: Text(t.save),
        ),
      ],
    ),
  );
  if (save != true || !context.mounted) return;
  await runAction(context, () async {
    await ref.read(portalApiProvider).updateSettings({
      'full_name': name.text.trim(),
      'phone': phone.text.trim(),
    });
    await ref.read(authProvider.notifier).reloadMe();
  }, done: t.saved);
}

/// Google sign-in for this account: linked, or tap to link a Google account
/// with the same e-mail as the account.
class _GoogleTile extends ConsumerStatefulWidget {
  const _GoogleTile({required this.linked, required this.email});
  final bool linked;
  final String email;

  @override
  ConsumerState<_GoogleTile> createState() => _GoogleTileState();
}

class _GoogleTileState extends ConsumerState<_GoogleTile> {
  bool _busy = false;

  Future<void> _link() async {
    final t = Fmt(context).t;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).linkGoogle();
      ref.invalidate(settingsProvider);
      messenger.showSnackBar(SnackBar(content: Text(t.googleLinkDone)));
    } on GoogleCancelled {
      // closed the account picker
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(errorMessage(context, e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Fmt(context).t;
    return ListTile(
      key: const Key('google-status'),
      leading: const SizedBox.square(
        dimension: 24,
        child: Center(child: GoogleLogo()),
      ),
      title: Text(t.googleAccount),
      subtitle: widget.linked ? null : Text(t.googleLinkHint(widget.email)),
      trailing: _busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : widget.linked
          ? Tag(t.googleLinked)
          : Tag(t.googleNotLinked, color: AppColors.muted),
      onTap: widget.linked || _busy ? null : _link,
    );
  }
}
