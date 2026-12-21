import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../l10n/app_localizations.dart';
import 'external_form_screen.dart';

/// One appointment in a list. Tapping it opens what can be done with it.
class AppointmentTile extends ConsumerWidget {
  const AppointmentTile(this.a, {super.key, this.showPet = true});
  final Appointment a;
  final bool showPet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final at = a.at;
    final (tint, ink) = (AppColors.sageTint, AppColors.sageDark);
    final line1 = [
      if (showPet && a.petName.isNotEmpty) a.petName,
      if (a.hasTime) f.time(at),
      if (a.doctorName != null) a.doctorName!,
    ].join(' · ');

    return AppCard(
      onTap: () => showAppointmentActions(context, ref, a),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: a.isUpcoming ? tint : AppColors.grey,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  at == null ? '-' : '${at.day}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: a.isUpcoming ? ink : AppColors.muted,
                  ),
                ),
                Text(
                  at == null ? '' : f.monthShort(at),
                  style: TextStyle(
                    fontSize: 12,
                    color: a.isUpcoming ? ink : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        f.apptType(a.type),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusTag(f.apptStatus(a.status), a.status),
                  ],
                ),
                if (line1.isNotEmpty)
                  Text(
                    line1,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                Text(
                  a.clinicName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
                if (a.external || a.awaitingOutcome) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (a.external)
                        Tag(
                          a.outsideSystem ? t.outsideClinic : t.recordedByMe,
                          color: AppColors.muted,
                          bg: AppColors.grey,
                        ),
                      if (a.awaitingOutcome)
                        Tag(
                          t.outcomeAsk,
                          color: AppColors.butterInk,
                          bg: AppColors.butter,
                        ),
                    ],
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

/// A coming appointment on the home screen: what, when, and how long until.
class UpcomingCard extends ConsumerWidget {
  const UpcomingCard(this.a, {super.key});
  final Appointment a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final left = f.countdown(a.at);
    final (bg, fg) = (AppColors.sageTint, AppColors.sageDark);
    final title = [
      f.apptType(a.type),
      if (a.petName.isNotEmpty) a.petName,
    ].join(' · ');
    final when = [f.dayDate(a.at), if (a.hasTime) f.time(a.at)].join(' · ');

    return AppCard(
      onTap: () => showAppointmentActions(context, ref, a),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBadge(
            a.type == 'vaccine'
                ? Icons.vaccines_outlined
                : Icons.event_available_rounded,
            bg: bg,
            fg: fg,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  when,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
                if (a.clinicName.isNotEmpty)
                  Text(
                    a.clinicName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                if (a.status != 'confirmed' && a.status != 'scheduled') ...[
                  const SizedBox(height: 4),
                  StatusTag(f.apptStatus(a.status), a.status),
                ],
              ],
            ),
          ),
          if (left != null) ...[
            const SizedBox(width: 8),
            Tag(left, color: AppColors.butterInk, bg: AppColors.butter),
          ],
        ],
      ),
    );
  }
}

/// Details and actions of one appointment, in a bottom sheet.
Future<void> showAppointmentActions(
  BuildContext context,
  WidgetRef ref,
  Appointment a,
) {
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => _AppointmentSheet(a: a, parentRef: ref),
  );
}

class _AppointmentSheet extends StatelessWidget {
  const _AppointmentSheet({required this.a, required this.parentRef});
  final Appointment a;
  final WidgetRef parentRef;

  void _changed() {
    parentRef.invalidate(appointmentsProvider);
    parentRef.invalidate(petOverviewProvider);
  }

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    final api = parentRef.read(portalApiProvider);
    final theme = Theme.of(context);

    Widget row(IconData icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.outline),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(f.apptType(a.type), style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: StatusTag(f.apptStatus(a.status), a.status),
            ),
            const SizedBox(height: 12),
            row(
              Icons.event,
              f.dayDate(a.at) + (a.hasTime ? ' · ${f.time(a.at)}' : ''),
            ),
            row(
              Icons.local_hospital_outlined,
              a.outsideSystem
                  ? '${a.clinicName} (${t.outsideClinic})'
                  : a.clinicName,
            ),
            if (a.clinicPhone != null)
              row(Icons.phone_outlined, a.clinicPhone!),
            if (a.petName.isNotEmpty) row(Icons.pets, a.petName),
            if (a.doctorName != null)
              row(Icons.medical_services_outlined, a.doctorName!),
            if (a.vaccines.isNotEmpty)
              row(Icons.vaccines_outlined, a.vaccines.join(', ')),
            if (a.detail != null && a.detail!.isNotEmpty)
              row(Icons.notes, a.detail!),
            const SizedBox(height: 16),

            if (a.awaitingOutcome) ...[
              Text(t.outcomeAsk, style: theme.textTheme.titleMedium),
              if (a.vaccines.isNotEmpty)
                Text(t.outcomeVaccinesNote, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () async {
                        final ok = await runAction(
                          context,
                          () => api.recordOutcome(
                            a.id,
                            attended: true,
                            vaccines: a.vaccines,
                          ),
                          done: t.saved,
                        );
                        if (ok && context.mounted) {
                          _changed();
                          Navigator.pop(context);
                        }
                      },
                      child: Text(t.outcomeYes),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final ok = await runAction(
                          context,
                          () => api.recordOutcome(a.id, attended: false),
                          done: t.saved,
                        );
                        if (ok && context.mounted) {
                          _changed();
                          Navigator.pop(context);
                        }
                      },
                      child: Text(t.outcomeNo),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],

            if (a.cancellable)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                icon: const Icon(Icons.event_busy),
                label: Text(t.cancelAppt),
                onPressed: () async {
                  final reason = await _askCancelReason(context);
                  if (reason == null || !context.mounted) return;
                  final ok = await runAction(
                    context,
                    () => api.cancelAppointment(
                      clinicId: a.clinicId!,
                      id: a.id,
                      reason: reason,
                    ),
                    done: t.apptCancelled,
                  );
                  if (ok && context.mounted) {
                    _changed();
                    Navigator.pop(context);
                  }
                },
              ),

            if (a.external) ...[
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined),
                label: Text(t.editAppointment),
                onPressed: () {
                  Navigator.pop(context);
                  context.push('/external', extra: ExternalFormArgs.edit(a));
                },
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                icon: const Icon(Icons.delete_outline),
                label: Text(t.delete),
                onPressed: () async {
                  if (!await confirm(
                    context,
                    t.deleteApptConfirm,
                    ok: t.delete,
                    danger: true,
                  )) {
                    return;
                  }
                  if (!context.mounted) return;
                  final ok = await runAction(
                    context,
                    () => api.deleteExternalAppointment(a.id),
                    done: t.deleted,
                  );
                  if (ok && context.mounted) {
                    _changed();
                    Navigator.pop(context);
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Asks to confirm a cancellation; returns the reason ('' for none) or null when kept.
Future<String?> _askCancelReason(BuildContext context) {
  final t = AppLocalizations.of(context);
  final reason = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(t.cancelAppt),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(t.cancelApptConfirm),
          const SizedBox(height: 12),
          TextField(
            controller: reason,
            maxLength: 300,
            decoration: InputDecoration(labelText: t.cancelReason),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(t.keepAppt)),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(c).colorScheme.error,
          ),
          onPressed: () => Navigator.pop(c, reason.text),
          child: Text(t.cancelAppt),
        ),
      ],
    ),
  ); // the controller is left to the GC: disposing it here would race the closing animation
}
