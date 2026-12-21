import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'appointment_tile.dart';

/// Every appointment in one list: linked clinics' and outside clinics' ones.
class AppointmentsScreen extends ConsumerWidget {
  const AppointmentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final data = ref.watch(appointmentsProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 68,
          title: Text(
            t.navAppointments,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(60),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: _PeriodSwitch(
                upcoming:
                    data.value?.items.where((a) => a.isUpcoming).length ?? 0,
              ),
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => showNewAppointmentSheet(
            context,
            scanAvailable: data.value?.scanAvailable ?? false,
          ),
          icon: const Icon(Icons.add),
          label: Text(t.newAppointment),
        ),
        body: AsyncView(
          value: data,
          onRetry: () => ref.invalidate(appointmentsProvider),
          data: (d) {
            final upcoming = d.items.where((a) => a.isUpcoming).toList();
            // past: newest first; outside appointments waiting for an answer come first
            final before = d.items
                .where((a) => !a.isUpcoming)
                .toList()
                .reversed;
            final past = [
              ...before.where((a) => a.awaitingOutcome),
              ...before.where((a) => !a.awaitingOutcome),
            ];
            return TabBarView(
              children: [
                upcoming.isEmpty
                    ? EmptyView(
                        icon: Icons.event_available,
                        text: t.apptEmptyUpcoming,
                      )
                    : RefreshList(
                        provider: appointmentsProvider,
                        children: [
                          for (final a in upcoming) AppointmentTile(a),
                        ],
                      ),
                past.isEmpty
                    ? EmptyView(icon: Icons.history, text: t.apptEmptyPast)
                    : RefreshList(
                        provider: appointmentsProvider,
                        children: [for (final a in past) AppointmentTile(a)],
                      ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Upcoming | past as one full-width switch: both halves read as buttons.
class _PeriodSwitch extends StatelessWidget {
  const _PeriodSwitch({required this.upcoming});
  final int upcoming;

  @override
  Widget build(BuildContext context) {
    final t = Fmt(context).t;
    return Container(
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: const ShapeDecoration(
        color: AppColors.switchTrack,
        shape: StadiumBorder(),
      ),
      child: TabBar(
        labelColor: AppColors.sageDark,
        unselectedLabelColor: AppColors.muted,
        labelPadding: const EdgeInsets.symmetric(horizontal: 8),
        indicator: const ShapeDecoration(
          color: AppColors.card,
          shape: StadiumBorder(),
          shadows: [
            BoxShadow(
              color: Color(0x241B2433),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
        tabs: [
          _tab(Icons.calendar_today_outlined, t.upcoming, count: upcoming),
          _tab(Icons.history, t.past),
        ],
      ),
    );
  }

  Widget _tab(IconData icon, String label, {int count = 0}) => Tab(
    height: 44,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Text(label),
          if (count > 0) ...[
            const SizedBox(width: 8),
            Container(
              constraints: const BoxConstraints(minWidth: 22),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: const ShapeDecoration(
                color: AppColors.sage,
                shape: StadiumBorder(),
              ),
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// The ways to add an appointment. "Scan a slip" is offered only while the
/// server has AI reading switched on ([scanAvailable]).
Future<void> showNewAppointmentSheet(
  BuildContext context, {
  required bool scanAvailable,
}) {
  final t = Fmt(context).t;
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.event_available),
            title: Text(t.bookClinic),
            subtitle: Text(t.bookClinicSub),
            onTap: () {
              Navigator.pop(c);
              context.push('/book');
            },
          ),
          if (scanAvailable)
            ListTile(
              key: const Key('new-scan'),
              leading: const Icon(Icons.document_scanner_outlined),
              title: Text(t.scanSlip),
              subtitle: Text(t.scanSlipSub),
              onTap: () {
                Navigator.pop(c);
                context.push('/scan');
              },
            ),
          ListTile(
            leading: const Icon(Icons.edit_calendar_outlined),
            title: Text(t.addExternal),
            subtitle: Text(t.addExternalSub),
            onTap: () {
              Navigator.pop(c);
              context.push('/external');
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
