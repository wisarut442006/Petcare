import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/format.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';
import '../auth/auth_widgets.dart';

/// Account, notification settings, referrals, privacy, sign-out.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final me = ref.watch(meProvider);
    final settings = ref.watch(settingsProvider);
    final unread = ref.watch(notificationsProvider).value?.unread ?? 0;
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

    return Scaffold(
      appBar: AppBar(title: Text(t.navMore)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          ListTile(
            leading: CircleAvatar(
              child: Text(
                me.fullName.isEmpty ? '?' : me.fullName.characters.first,
              ),
            ),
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
          const Divider(),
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

          SectionHeader(t.linkedClinicsTitle),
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

          SectionHeader(t.notifySection),
          AsyncView(
            value: settings,
            onRetry: () => ref.invalidate(settingsProvider),
            data: (s) => Column(
              children: [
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
                  ListTile(
                    title: Text(t.prefReminderHours),
                    trailing: SegmentedButton<int>(
                      segments: [
                        ButtonSegment(value: 3, label: Text(t.hoursBefore(3))),
                        ButtonSegment(
                          value: 24,
                          label: Text(t.hoursBefore(24)),
                        ),
                      ],
                      selected: {s.prefs.reminderHours},
                      onSelectionChanged: (v) =>
                          setPref('reminder_hours', v.first),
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

          SectionHeader(t.aboutSection),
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
