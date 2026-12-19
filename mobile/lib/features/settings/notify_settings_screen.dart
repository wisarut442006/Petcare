import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/portal_api.dart';
import '../../core/push.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// What the owner is told about, and how (phone, e-mail).
class NotifySettingsScreen extends ConsumerWidget {
  const NotifySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final settings = ref.watch(settingsProvider);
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

    Widget badge(IconData icon, Color bg, Color fg) =>
        IconBadge(icon, size: 40, bg: bg, fg: fg);

    return Scaffold(
      appBar: AppBar(title: Text(t.notifySettingsTitle)),
      body: AsyncView(
        value: settings,
        onRetry: () => ref.invalidate(settingsProvider),
        data: (s) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
              child: Text(
                t.notifySettingsIntro,
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
            TileGroup(
              children: [
                SwitchListTile(
                  key: const ValueKey('pref-push'),
                  secondary: badge(
                    Icons.smartphone_outlined,
                    AppColors.sky,
                    AppColors.skyInk,
                  ),
                  title: Text(t.prefPush),
                  subtitle: pushAllowed == false && s.prefs.flag('push')
                      ? Text(t.pushBlocked)
                      : null,
                  value: s.prefs.flag('push'),
                  onChanged: setPush,
                ),
                SwitchListTile(
                  secondary: badge(
                    Icons.event_available_outlined,
                    AppColors.mint,
                    AppColors.mintInk,
                  ),
                  title: Text(t.prefAppointmentUpdates),
                  value: s.prefs.flag('appointment_updates'),
                  onChanged: (v) => setPref('appointment_updates', v),
                ),
                Column(
                  children: [
                    SwitchListTile(
                      secondary: badge(
                        Icons.alarm_outlined,
                        AppColors.lavender,
                        AppColors.lavenderInk,
                      ),
                      title: Text(t.prefAppointmentReminder),
                      value: s.prefs.flag('appointment_reminder'),
                      onChanged: (v) => setPref('appointment_reminder', v),
                    ),
                    if (s.prefs.flag('appointment_reminder'))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(72, 0, 16, 14),
                        child: SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<int>(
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
                        ),
                      ),
                  ],
                ),
                SwitchListTile(
                  secondary: badge(
                    Icons.vaccines_outlined,
                    AppColors.butter,
                    AppColors.butterInk,
                  ),
                  title: Text(t.prefVaccineReminder),
                  value: s.prefs.flag('vaccine_reminder'),
                  onChanged: (v) => setPref('vaccine_reminder', v),
                ),
                SwitchListTile(
                  secondary: badge(
                    Icons.mail_outline,
                    AppColors.peach,
                    AppColors.peachInk,
                  ),
                  title: Text(t.prefEmail),
                  value: s.prefs.flag('email'),
                  onChanged: (v) => setPref('email', v),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
