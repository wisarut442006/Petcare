import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:petcare_owner/core/auth/token_store.dart';

import 'fake_server.dart';
import 'widget_test.dart' show pumpApp;

String day(int n) {
  final d = DateTime.now().add(Duration(days: n));
  return '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
}

Map<String, dynamic> pet(int id, String name) => {
  'key': 'p$id',
  'keys': ['p$id'],
  'name': name,
  'species': 'dog',
  'members': [
    {
      'key': 'p$id',
      'kind': 'clinic',
      'pet_id': id,
      'clinic_id': 1,
      'clinic_name': 'Happy Vet',
      'name': name,
      'species': 'dog',
    },
  ],
};

/// Two animals: ข้าวปั้น is overdue with nothing booked, โมจิ is due but
/// booked. The server remembers what was read.
Future<FakeServer> openApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 3000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final unread = {1, 2};
  Map<String, dynamic> item(
    int id,
    String kind,
    int petId,
    String name,
    String title,
    String body,
    String ref,
    String link,
  ) => {
    'notification_id': id,
    'kind': kind,
    'title': title,
    'body': body,
    'link': link,
    'ref_type': ref,
    'ref_id': id,
    'created_at': '${day(-id)}T05:00:00Z',
    'read_at': unread.contains(id) ? null : '${day(0)}T00:00:00Z',
    'pet_key': 'p$petId',
    'pet_name': name,
    'clinic_name': 'Happy Vet',
  };
  final (server, _) = await pumpApp(
    tester,
    saved: const Tokens(access: 'A1', refresh: 'R1'),
    routes: {
      'GET /api/auth/me': (_, _) => (
        200,
        me(
          clinics: [
            {'clinic_id': 1, 'clinic_name': 'Happy Vet', 'hn': 'HN1'},
          ],
        ),
      ),
      'GET /api/portal/pets': (_, _) => (
        200,
        {
          'refs': [],
          'groups': [pet(1, 'ข้าวปั้น'), pet(2, 'โมจิ')],
          'suggestions': [],
        },
      ),
      'GET /api/portal': (_, _) => (
        200,
        {
          'clinics': [],
          'pets': [
            for (final (id, name, due) in [(1, 'ข้าวปั้น', -7), (2, 'โมจิ', 3)])
              {
                'pet_id': id,
                'clinic_id': 1,
                'clinic_name': 'Happy Vet',
                'name': name,
                'next_vaccine_due': day(due),
                'next_vaccine_name': 'DHPPi',
              },
          ],
          'invoices': [],
        },
      ),
      'GET /api/portal/appointments': (_, _) => (
        200,
        {
          'clinics': [],
          'items': [
            {
              'key': 'c1-9',
              'source': 'clinic',
              'id': 9,
              'clinic_id': 1,
              'clinic_name': 'Happy Vet',
              'pet_name': 'โมจิ',
              'appointment_at': '${day(2)}T03:00:00Z',
              'type': 'vaccine',
              'status': 'confirmed',
            },
          ],
          'suggest': {'clinics': [], 'pets': []},
          'scan_available': false,
        },
      ),
      'GET /api/notifications': (_, _) => (
        200,
        {
          'unread': unread.length,
          'items': [
            item(
              1,
              'appointment_rescheduled',
              2,
              'โมจิ',
              'ยืนยันนัดของ โมจิ แล้ว (เปลี่ยนเวลา)',
              'อา. 20 ธ.ค. 11:30 · ตรวจรักษา · Happy Vet — เปลี่ยนจาก อา. 20 ธ.ค. 10:00 · ถ้าเวลาใหม่ไม่สะดวก ยกเลิกหรือขอนัดใหม่ได้',
              'appointment',
              '/portal/appointments',
            ),
            item(
              2,
              'vaccine_due',
              1,
              'ข้าวปั้น',
              'เลยกำหนดวัคซีน: ข้าวปั้น',
              'DHPPi · กำหนด 15 ธ.ค. 2569 · Happy Vet — จองนัดได้ในแอป',
              'vaccination',
              '/portal/appointments?book=vaccine',
            ),
            item(
              3,
              'referral_received',
              1,
              'ข้าวปั้น',
              'ใบส่งตัวของ ข้าวปั้น พร้อมแล้ว',
              'Happy Vet ออกใบส่งตัวให้ · รหัส M3NT-FKCM · ใช้ได้ 30 วัน',
              'referral',
              '/portal/referrals',
            ),
            item(
              4,
              'appointment_reminder',
              2,
              'โมจิ',
              'เตือนนัด: โมจิ อา. 20 ธ.ค. 11:30',
              'ตรวจรักษา · Happy Vet',
              'appointment',
              '/portal/appointments',
            ),
          ],
        },
      ),
      'POST /api/notifications': (_, _) {
        unread.clear();
        return (200, {'ok': true});
      },
    },
  );
  return server;
}

void main() {
  Finder inBell(String n) => find.descendant(
    of: find.byTooltip('การแจ้งเตือน'),
    matching: find.text(n),
  );

  testWidgets('opening reads everything; only the vaccine to book stays on '
      'the bell; dots last for the visit', (tester) async {
    final server = await openApp(tester);
    // one vaccine to book + one unread update (its reminder counts once)
    expect(inBell('2'), findsOneWidget);

    await tester.tap(find.byTooltip('การแจ้งเตือน'));
    await tester.pumpAndSettle();
    expect(
      server.calls.where((c) => c == 'POST /api/notifications'),
      hasLength(1),
    );
    expect(find.byKey(const ValueKey('notif-new-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('notif-new-3')), findsNothing);

    // blue card: only what still needs booking
    expect(find.text('ข้าวปั้น เลยมา 7 วัน'), findsOneWidget);
    expect(find.text('จองนัด'), findsOneWidget);
    // not repeated below
    expect(find.text('ข้าวปั้น · เลยกำหนดวัคซีน'), findsNothing);

    // short headlines, facts without the clinic or the hints
    expect(find.text('โมจิ · นัดเปลี่ยนเวลา'), findsOneWidget);
    expect(
      find.text('อา. 20 ธ.ค. 11:30 · ตรวจรักษา\nเปลี่ยนจาก อา. 20 ธ.ค. 10:00'),
      findsOneWidget,
    );
    expect(find.text('รหัส M3NT-FKCM · ใช้ได้ 30 วัน'), findsOneWidget);
    expect(find.text('อา. 20 ธ.ค. 11:30 · ตรวจรักษา'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(inBell('1'), findsOneWidget);
    await tester.tap(find.byTooltip('การแจ้งเตือน'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notif-new-1')), findsNothing);
  });

  testWidgets('one animal, one type, both; a card opens its page', (
    tester,
  ) async {
    await openApp(tester);
    await tester.tap(find.byTooltip('การแจ้งเตือน'));
    await tester.pumpAndSettle();

    Future<void> filter(String label) async {
      await tester.tap(find.byKey(const Key('notif-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last, warnIfMissed: false);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const ValueKey('notif-pet-p2')));
    await tester.pumpAndSettle();
    expect(find.text('จองนัด'), findsNothing);
    expect(find.text('โมจิ · นัดเปลี่ยนเวลา'), findsOneWidget);
    expect(find.text('ข้าวปั้น · ใบส่งตัวพร้อมแล้ว'), findsNothing);

    await filter('ใบส่งตัว');
    expect(find.text('ไม่มีการแจ้งเตือนในส่วนนี้'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('notif-pet-all')));
    await tester.pumpAndSettle();
    expect(find.text('ข้าวปั้น · ใบส่งตัวพร้อมแล้ว'), findsOneWidget);
    expect(find.text('จองนัด'), findsNothing);

    await filter('วัคซีน');
    expect(find.text('จองนัด'), findsOneWidget);
    expect(find.text('โมจิ · นัดเปลี่ยนเวลา'), findsNothing);

    await filter('นัดหมาย');
    await tester.tap(find.text('โมจิ · นัดเปลี่ยนเวลา'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notif-filter')), findsNothing);
  });
}
