import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'format.dart';
import 'models.dart';
import 'portal_api.dart';
import 'vaccine_plan.dart';

/// One animal's next vaccine, due within two weeks or overdue.
class VaccineDue {
  const VaccineDue({
    required this.name,
    required this.date,
    this.petKey,
    this.clinicId,
    this.petId,
    this.clinicName,
    this.vaccine,
    this.state = VaccineBooking.none,
    this.appt,
  });
  final String name;
  final DateTime date;
  final String? petKey;
  final int? clinicId; // set for a clinic in the system: can be booked
  final int? petId;
  final String? clinicName;
  final String? vaccine;

  /// Whether an appointment already covers it.
  final VaccineBooking state;
  final Appointment? appt;

  bool get overdue => date.isBefore(today());

  /// Nothing is booked or asked for yet: the owner still has to act.
  bool get needsBooking =>
      state == VaccineBooking.none || state == VaccineBooking.again;
  bool get canBook => needsBooking && clinicId != null && petId != null;

  VaccineDue _with(VaccineBooking state, Appointment? appt) => VaccineDue(
    name: name,
    date: date,
    petKey: petKey,
    clinicId: clinicId,
    petId: petId,
    clinicName: clinicName,
    vaccine: vaccine,
    state: state,
    appt: appt,
  );
}

/// Clinic records (next_vaccine_due) and vaccines the owner recorded from
/// outside clinics: one line per animal, soonest first.
final vaccinesDueProvider = Provider.autoDispose<List<VaccineDue>>((ref) {
  final portal = ref.watch(portalProvider).value;
  final outside = ref.watch(outsideVaccinationsProvider).value ?? const [];
  final groups = ref.watch(ownerPetsProvider).value?.groups ?? const [];
  final appts =
      ref.watch(appointmentsProvider).value?.items ?? const <Appointment>[];
  final horizon = today().add(const Duration(days: 14));

  PetGroup? groupOf(bool Function(PetRef) test) =>
      groups.where((g) => g.members.any(test)).firstOrNull;

  final due = <String, VaccineDue>{}; // per animal: the soonest
  void add(String id, VaccineDue d) {
    final old = due[id];
    if (old == null || d.date.isBefore(old.date)) due[id] = d;
  }

  for (final p in portal?.pets ?? const <ClinicPet>[]) {
    final d = p.nextVaccineDue;
    if (p.isDeceased || d == null || d.isAfter(horizon)) continue;
    final g = groupOf((m) => m.clinicId == p.clinicId && m.petId == p.petId);
    add(
      g?.key ?? 'c${p.clinicId}-${p.petId}',
      VaccineDue(
        name: g?.name ?? p.name,
        date: d,
        petKey: g?.key,
        clinicId: p.clinicId,
        petId: p.petId,
        clinicName: p.clinicName,
        vaccine: p.nextVaccineName,
      ),
    );
  }
  // outside clinics: only the latest dose of each vaccine counts
  final latest = <String, OutsideVaccination>{};
  for (final v in outside) {
    final k = '${v.petKey ?? v.petName}|${v.vaccine}';
    final old = latest[k];
    if (old == null ||
        (v.givenOn ?? DateTime(0)).isAfter(old.givenOn ?? DateTime(0))) {
      latest[k] = v;
    }
  }
  for (final v in latest.values) {
    final d = v.nextDue;
    if (d == null || d.isAfter(horizon)) continue;
    final g = v.petKey == null ? null : groupOf((m) => m.key == v.petKey);
    if (g != null && g.members.any((m) => m.isDeceased)) continue;
    add(
      g?.key ?? 'x${v.petName}',
      VaccineDue(
        name: g?.name ?? v.petName,
        date: d,
        petKey: g?.key,
        vaccine: v.vaccine,
      ),
    );
  }

  // appointments at a clinic in this list carry the animal's name, not id
  VaccineDue booked(VaccineDue d) {
    final g = groups.where((g) => g.key == d.petKey).firstOrNull;
    final b = vaccineBooking(
      appts.where((a) {
        if (a.external) return g != null && g.keys.contains(a.petKey);
        if (g == null) return a.clinicId == d.clinicId && a.petName == d.name;
        return g.members.any(
          (m) => m.clinicId == a.clinicId && m.name == a.petName,
        );
      }),
      // The last dose's day is not in this data. Doses are at least two
      // weeks apart, so an appointment that long before the due date was
      // for the dose before, not a missed one.
      givenOn: d.date.subtract(const Duration(days: 14)),
    );
    return d._with(b.state, b.appt);
  }

  return due.values.map(booked).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
});

/// The animal a notification is about, among the owner's own.
PetGroup? petOfNotification(AppNotification n, List<PetGroup> groups) {
  if (n.petKey != null) {
    return groups.where((g) => g.keys.contains(n.petKey)).firstOrNull;
  }
  // an outside-clinic appointment may carry only the name
  final named = groups.where((g) => g.name == n.petName).toList();
  return named.length == 1 ? named.single : null;
}

/// A vaccine reminder whose vaccine is still on the "to book" card: it is
/// shown there once, not again in the list below.
bool isOnVaccineCard(
  AppNotification n,
  List<VaccineDue> toBook,
  List<PetGroup> groups,
) {
  if (n.kind != 'vaccine_due') return false;
  final key = petOfNotification(n, groups)?.key;
  return toBook.any(
    (d) =>
        (key != null ? d.petKey == key : d.name == n.petName) &&
        // not a reminder of an earlier dose
        (n.createdAt?.isAfter(d.date.subtract(const Duration(days: 45))) ??
            false),
  );
}

/// The red number on the bell: vaccines still to book (reading does not clear
/// those) plus unread news.
final attentionCountProvider = Provider.autoDispose<int>((ref) {
  final data = ref.watch(notificationsProvider).value;
  final toBook = [
    for (final d in ref.watch(vaccinesDueProvider))
      if (d.needsBooking) d,
  ];
  final groups = ref.watch(ownerPetsProvider).value?.groups ?? const [];
  if (data == null) return toBook.length;
  final counted = data.items
      .where((n) => n.unread && isOnVaccineCard(n, toBook, groups))
      .length;
  return toBook.length + (data.unread - counted).clamp(0, data.unread);
});
