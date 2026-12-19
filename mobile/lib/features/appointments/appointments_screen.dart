import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/portal_api.dart';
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
            preferredSize: const Size.fromHeight(52),
            child: Container(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  Tab(height: 40, text: t.upcoming),
                  Tab(height: 40, text: t.past),
                ],
              ),
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => showNewAppointmentSheet(context),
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

/// The three ways to add an appointment.
Future<void> showNewAppointmentSheet(BuildContext context) {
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
          ListTile(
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
