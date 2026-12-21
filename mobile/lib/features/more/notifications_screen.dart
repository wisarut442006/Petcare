import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/push.dart';
import '../../core/theme.dart';
import '../../core/vaccines_due.dart';
import '../../core/widgets.dart';
import '../home/push_banner.dart';
import '../pets/pet_avatar.dart';
import 'notification_text.dart';

enum _Kind {
  all,
  vaccine,
  appointment,
  referral;

  bool has(AppNotification n) => switch (this) {
    all => true,
    vaccine => n.kind.startsWith('vaccine'),
    appointment =>
      n.kind.startsWith('appointment') || n.kind == 'external_followup',
    referral => n.kind.startsWith('referral'),
  };
}

/// Notifications (design NF6b): the animals on top, vaccines still to book on
/// a blue card, then the news by day. Opening the page counts as reading it:
/// the blue dots stay for this visit and are gone the next time.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  String? _pet; // group key; null = all
  _Kind _kind = _Kind.all;

  /// Unread when this visit began (or since): keep their dot.
  final _new = <int>{};

  @override
  void initState() {
    super.initState();
    // the container outlives this page, so the bell is updated even when the
    // owner leaves before the server answers
    final container = ProviderScope.containerOf(context, listen: false);
    ref.listenManual(notificationsProvider, (_, v) {
      final d = v.value;
      if (d == null || v.isLoading) return;
      final ids = [
        for (final n in d.items)
          if (n.unread && !_new.contains(n.id)) n.id,
      ];
      if (ids.isEmpty) return;
      _new.addAll(ids);
      container
          .read(portalApiProvider)
          .markNotificationsRead(d.unread > ids.length ? null : ids)
          .then(
            (_) => container.invalidate(notificationsProvider),
            // offline: they stay unread and are marked on the next visit
            onError: (_) {},
          );
    }, fireImmediately: true);
  }

  Future<void> _refresh() async {
    ref
      ..invalidate(portalProvider)
      ..invalidate(outsideVaccinationsProvider)
      ..invalidate(ownerPetsProvider)
      ..invalidate(appointmentsProvider)
      ..invalidate(notificationsProvider);
    await ref.read(notificationsProvider.future).then((_) {}, onError: (_) {});
  }

  void _open(AppNotification n, PetGroup? pet) {
    if (n.kind.startsWith('vaccine') && pet != null) {
      context.push('/pet/${pet.key}');
      return;
    }
    final r = routeForLink(n.link);
    if (r.path == '/notifications') return; // already here
    r.tab ? context.go(r.path) : context.push(r.path);
  }

  @override
  Widget build(BuildContext context) {
    final t = Fmt(context).t;
    final data = ref.watch(notificationsProvider);
    final groups = ref.watch(ownerPetsProvider).value?.groups ?? const [];
    final toBook = [
      for (final d in ref.watch(vaccinesDueProvider))
        if (d.needsBooking) d,
    ];
    final labels = {
      _Kind.all: t.notifFilterAll,
      _Kind.vaccine: t.notifFilterVaccine,
      _Kind.appointment: t.notifFilterAppointment,
      _Kind.referral: t.notifFilterReferral,
    };
    // the chosen animal may be gone after a refresh
    final pet = groups.any((g) => g.key == _pet) ? _pet : null;

    return Scaffold(
      appBar: AppBar(
        actions: [
          PopupMenuButton<_Kind>(
            key: const Key('notif-filter'),
            tooltip: t.notifFilter,
            initialValue: _kind,
            icon: Badge(
              smallSize: 8,
              backgroundColor: AppColors.sage,
              isLabelVisible: _kind != _Kind.all,
              child: const Icon(Icons.filter_list_rounded),
            ),
            onSelected: (k) => setState(() => _kind = k),
            itemBuilder: (_) => [
              for (final k in _Kind.values)
                CheckedPopupMenuItem(
                  value: k,
                  checked: k == _kind,
                  child: Text(labels[k]!),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: AsyncView(
        value: data,
        onRetry: () => ref.invalidate(notificationsProvider),
        data: (d) {
          final due = [
            if (_kind == _Kind.all || _kind == _Kind.vaccine)
              for (final v in toBook)
                if (pet == null || v.petKey == pet) v,
          ];
          final days = <DateTime, List<(AppNotification, PetGroup?)>>{};
          for (final n in d.items) {
            if (!_kind.has(n) || isOnVaccineCard(n, toBook, groups)) continue;
            final g = petOfNotification(n, groups);
            if (pet != null && g?.key != pet) continue;
            final at = n.createdAt ?? DateTime(0);
            (days[DateTime(at.year, at.month, at.day)] ??= []).add((n, g));
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                  child: Text(
                    t.notificationsTitle,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (groups.length > 1)
                  _Faces(
                    groups: groups,
                    selected: pet,
                    counts: {
                      for (final g in groups)
                        g.key: toBook.where((v) => v.petKey == g.key).length,
                    },
                    onSelect: (k) => setState(() => _pet = k),
                  ),
                if (_kind != _Kind.all)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: InputChip(
                        label: Text(labels[_kind]!),
                        onPressed: () => setState(() => _kind = _Kind.all),
                        onDeleted: () => setState(() => _kind = _Kind.all),
                        deleteButtonTooltipMessage: t.notifFilterAll,
                      ),
                    ),
                  ),
                if (due.isNotEmpty) _VaccineCard(due),
                if (days.isNotEmpty) ...[
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      due.isEmpty ? 4 : 24,
                      24,
                      10,
                    ),
                    child: Text(
                      t.notifLatest,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  for (final e in days.entries)
                    _Day(
                      day: e.key,
                      cards: [
                        for (final (n, g) in e.value)
                          _NewsCard(
                            n,
                            isNew: n.unread || _new.contains(n.id),
                            onTap: () => _open(n, g),
                          ),
                      ],
                    ),
                ] else if (due.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: EmptyView(
                      icon: Icons.notifications_none,
                      text: pet == null && _kind == _Kind.all
                          ? t.notificationsEmpty
                          : t.notifNoneHere,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// "All" and one face per animal; a red number counts its vaccines to book.
class _Faces extends StatelessWidget {
  const _Faces({
    required this.groups,
    required this.selected,
    required this.counts,
    required this.onSelect,
  });
  final List<PetGroup> groups;
  final String? selected;
  final Map<String, int> counts;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _face(
            null,
            Fmt(context).t.notifAllPets,
            const CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.sageTint,
              foregroundColor: AppColors.sageDark,
              child: Icon(Icons.pets_rounded, size: 26),
            ),
            0,
          ),
          for (final g in groups)
            _face(
              g.key,
              g.name,
              GroupAvatar(g, radius: 28),
              counts[g.key] ?? 0,
            ),
        ],
      ),
    );
  }

  Widget _face(String? key, String name, Widget avatar, int count) {
    final on = key == selected;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        key: ValueKey('notif-pet-${key ?? 'all'}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => onSelect(key),
        child: SizedBox(
          width: 86,
          child: Column(
            children: [
              Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                offset: const Offset(-2, 2),
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      width: 2.5,
                      color: on ? AppColors.sage : Colors.transparent,
                    ),
                  ),
                  child: avatar,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                  color: on ? AppColors.ink : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vaccines still to book, soonest first.
class _VaccineCard extends ConsumerWidget {
  const _VaccineCard(this.due);
  final List<VaccineDue> due;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final groups = ref.watch(ownerPetsProvider).value?.groups ?? const [];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 6),
      decoration: BoxDecoration(
        color: AppColors.vaccineCard,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.notifVaccineTime,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          for (final (i, d) in due.indexed) ...[
            if (i > 0) const Divider(height: 1, color: Color(0x38FFFFFF)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  if (groups.where((g) => g.key == d.petKey).firstOrNull
                      case final g?)
                    GroupAvatar(g, radius: 23)
                  else
                    PetAvatar(d.name, radius: 23),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${d.name} ${d.overdue ? t.notifOverdueDays(today().difference(d.date).inDays) : f.countdown(d.date)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (d.vaccine ?? d.clinicName case final s?)
                          Text(
                            s,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFE3ECFD),
                              fontSize: 13.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // recorded from an outside clinic: nothing to book here
                  if (d.canBook || d.petKey != null)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.sageDark,
                        textStyle: const TextStyle(
                          fontFamily: 'Prompt',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => context.push(
                        d.canBook
                            ? '/book?clinic=${d.clinicId}&pet=${d.petId}&type=vaccine'
                            : '/pet/${d.petKey}',
                      ),
                      child: Text(d.canBook ? t.bookShort : t.notifView),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The date on the left, that day's cards on the right.
class _Day extends StatelessWidget {
  const _Day({required this.day, required this.cards});
  final DateTime day;
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 52,
            child: Padding(
              padding: const EdgeInsets.only(top: 10, right: 12),
              child: Column(
                children: [
                  Text(
                    '${day.day}',
                    style: const TextStyle(
                      fontSize: 21,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: AppColors.sageDark,
                    ),
                  ),
                  Text(
                    Fmt(context).monthShort(day),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: cards,
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard(this.n, {required this.isNew, required this.onTap});
  final AppNotification n;
  final bool isNew;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Fmt(context).t;
    final (:title, :detail) = notificationText(n, t);
    final status = pushStatus(n.kind);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      radius: 18,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: status.color,
                foregroundColor: Colors.white,
                child: Icon(status.icon, size: 17),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: isNew ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (isNew)
                Semantics(
                  label: t.notifNew,
                  child: Container(
                    key: ValueKey('notif-new-${n.id}'),
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.only(left: 8),
                    decoration: const BoxDecoration(
                      color: AppColors.sage,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          if (detail != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(detail, style: const TextStyle(fontSize: 13.5)),
            ),
          if (n.clinicName != null)
            Text(
              n.clinicName!,
              style: const TextStyle(fontSize: 13.5, color: AppColors.muted),
            ),
        ],
      ),
    );
  }
}
