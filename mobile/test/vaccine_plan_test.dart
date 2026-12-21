import 'package:flutter_test/flutter_test.dart';
import 'package:petcare_owner/core/models.dart';
import 'package:petcare_owner/core/vaccine_plan.dart';

/// yyyy-mm-dd, [d] days from today.
String day(int d) {
  final n = DateTime.now();
  final x = DateTime(n.year, n.month, n.day + d);
  return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
}

Json appt(int d, String status, {String type = 'vaccine'}) => {
  'appointment_id': d + 1000,
  'appointment_at': '${day(d)}T12:00:00',
  'type': type,
  'status': status,
  'clinic_id': 1,
  'clinic_name': 'Happy Vet',
};

Json dose(int given, {int? due, String name = 'FVRCP'}) => {
  'vaccine_name': name,
  'vaccinated_at': day(given),
  'next_due_date': due == null ? null : day(due),
};

VaccinePlan? plan(List<Json> doses, List<Json> appts) =>
    VaccinePlan.of(PetOverview({'vaccinations': doses, 'appointments': appts}));

void main() {
  final overdue = dose(-370, due: -5);

  test('due with no appointment → book', () {
    expect(plan([overdue], [])!.state, VaccineBooking.none);
    expect(plan([dose(-300, due: 60)], []), isNull); // not due yet
  });

  test('the clinic made or confirmed one → nothing to book', () {
    final p = plan([overdue], [appt(8, 'confirmed')])!;
    expect(p.state, VaccineBooking.booked);
    expect(p.appt!.id, 1008);
    // still settled all through the day itself, and while at the clinic
    expect(
      plan([overdue], [appt(0, 'confirmed')])!.state,
      VaccineBooking.booked,
    );
    expect(
      plan([overdue], [appt(0, 'checked_in')])!.state,
      VaccineBooking.booked,
    );
  });

  test('asked for one, not answered → waiting; confirmed wins', () {
    expect(
      plan([overdue], [appt(3, 'pending')])!.state,
      VaccineBooking.waiting,
    );
    expect(
      plan([overdue], [appt(3, 'pending'), appt(8, 'confirmed')])!.state,
      VaccineBooking.booked,
    );
  });

  test('the day passed with no dose, or cancelled → book again', () {
    for (final s in ['confirmed', 'pending', 'no_show', 'cancelled']) {
      expect(plan([overdue], [appt(-2, s)])!.state, VaccineBooking.again);
    }
    // missed although no due date is known; a cancelled one is left alone
    expect(
      plan([dose(-300)], [appt(-2, 'confirmed')])!.state,
      VaccineBooking.again,
    );
    expect(plan([dose(-300)], [appt(-2, 'cancelled')]), isNull);
  });

  test('a dose given on the day settles the appointment', () {
    expect(plan([dose(-2, due: 363)], [appt(-2, 'confirmed')]), isNull);
  });

  test('only the latest dose of a vaccine counts; other visits do not', () {
    expect(plan([overdue, dose(-3, due: 360)], []), isNull);
    expect(
      plan([overdue], [appt(8, 'confirmed', type: 'checkup')])!.state,
      VaccineBooking.none,
    );
  });
}
