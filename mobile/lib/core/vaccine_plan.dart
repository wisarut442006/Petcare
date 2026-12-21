import 'format.dart';
import 'models.dart';

/// Whether a due vaccine still needs an appointment.
enum VaccineBooking {
  /// The clinic made or confirmed an appointment: nothing left to book.
  booked,

  /// The owner asked for one and the clinic has not answered yet.
  waiting,

  /// No appointment.
  none,

  /// The last one passed without a recorded dose, or was cancelled.
  again,
}

/// Looks at one animal's vaccine appointments. [givenOn] is the day of the
/// latest dose, when known: appointments up to that day are settled.
({VaccineBooking state, Appointment? appt}) vaccineBooking(
  Iterable<Appointment> appointments, {
  DateTime? givenOn,
}) {
  final now = today();
  final list = [
    for (final a in appointments)
      if (a.type == 'vaccine' && a.at != null) a,
  ]..sort((a, b) => a.at!.compareTo(b.at!));

  // an appointment counts for its whole day: the owner may be at the clinic
  final open = list.where(
    (a) =>
        const {
          'pending',
          'confirmed',
          'checked_in',
          'scheduled',
        }.contains(a.status) &&
        !a.at!.isBefore(now),
  );
  final sure = open.where((a) => a.status != 'pending').firstOrNull;
  if (sure != null) return (state: VaccineBooking.booked, appt: sure);
  if (open.isNotEmpty) {
    return (state: VaccineBooking.waiting, appt: open.first);
  }

  final recent = now.subtract(const Duration(days: 60));
  final lapsed = list.where(
    (a) =>
        !const {'completed', 'done'}.contains(a.status) &&
        a.at!.isAfter(recent) &&
        (givenOn == null ||
            !a.at!.isBefore(
              DateTime(givenOn.year, givenOn.month, givenOn.day + 1),
            )),
  );
  return lapsed.isEmpty
      ? (state: VaccineBooking.none, appt: null)
      : (state: VaccineBooking.again, appt: lapsed.last);
}

/// What the vaccines tab shows on top: the vaccine to get next and whether
/// it is booked. Null when there is nothing to do.
class VaccinePlan {
  const VaccinePlan({required this.state, this.vaccine, this.appt});
  final VaccineBooking state;

  /// The due vaccine; null when only the appointment is known.
  final Vaccination? vaccine;
  final Appointment? appt;

  static VaccinePlan? of(PetOverview o) {
    // only the latest dose of each vaccine says when the next one is due
    final latest = <String, Vaccination>{};
    DateTime? lastDose;
    for (final v in o.vaccinations) {
      final given = v.givenOn ?? DateTime(0);
      if (lastDose == null || given.isAfter(lastDose)) lastDose = given;
      final k = v.name.trim().toLowerCase();
      final old = latest[k];
      if (old == null || given.isAfter(old.givenOn ?? DateTime(0))) {
        latest[k] = v;
      }
    }
    final horizon = today().add(const Duration(days: 14));
    final due = [
      for (final v in latest.values)
        if (v.nextDue != null && !v.nextDue!.isAfter(horizon)) v,
    ]..sort((a, b) => a.nextDue!.compareTo(b.nextDue!));
    final vaccine = due.firstOrNull;

    final b = vaccineBooking(
      o.appointments,
      givenOn: vaccine?.givenOn ?? lastDose,
    );
    // nothing is due: show an appointment or one that was missed, but do not
    // push an owner who cancelled
    if (vaccine == null &&
        (b.state == VaccineBooking.none || b.appt?.status == 'cancelled')) {
      return null;
    }
    return VaccinePlan(state: b.state, vaccine: vaccine, appt: b.appt);
  }
}
