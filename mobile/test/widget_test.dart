import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:petcare_owner/core/portal_api.dart';
import 'package:petcare_owner/core/api_client.dart';
import 'package:petcare_owner/features/appointments/appointments_screen.dart';
import 'package:petcare_owner/core/auth/google_auth.dart';
import 'package:petcare_owner/core/auth/token_store.dart';
import 'package:petcare_owner/core/locale.dart';
import 'package:petcare_owner/core/push.dart';
import 'package:petcare_owner/features/more/profile_screen.dart';
import 'package:petcare_owner/features/pets/pet_avatar.dart';
import 'package:petcare_owner/main.dart';

import 'fake_server.dart';

Future<(FakeServer, TokenStore)> pumpApp(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  bool firstRun = false,
  Map<String, Handler> routes = const {},
  Tokens? saved,
  GoogleIdTokens? google,
  FakePush? push,
  XFile? photo,
}) async {
  // a saved language: the first-launch language sheet is tested on its own
  SharedPreferences.setMockInitialValues(
    firstRun ? prefs : {'language': 'th', ...prefs},
  );
  final sp = await SharedPreferences.getInstance();
  final server = FakeServer({...emptyPortal(), ...routes});
  final store = TokenStore.memory();
  if (saved != null) await store.save(saved);
  await tester.pumpWidget(
    ProviderScope(
      retry: noRetry,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        tokenStoreProvider.overrideWithValue(store),
        httpAdapterProvider.overrideWithValue(server),
        googleIdTokensProvider.overrideWithValue(
          google ?? FakeGoogle('id-token'),
        ),
        pushMessagingProvider.overrideWithValue(push ?? FakePush.off()),
        photoPickerProvider.overrideWithValue((_) async => photo),
      ],
      child: const PawbeanApp(),
    ),
  );
  await tester.pumpAndSettle();
  return (server, store);
}

/// The Google account picker: returns [token] (null = the person closed it).
class FakeGoogle implements GoogleIdTokens {
  FakeGoogle(this.token);
  final String? token;
  final List<String> asked = [];

  @override
  Future<String?> fetch(String serverClientId) async {
    asked.add(serverClientId);
    return token;
  }
}

/// The phone's push service. [FakePush.off] = a build without Firebase.
class FakePush implements PushMessaging {
  FakePush({this.allowed = false, this.grant = true, this.launchedBy})
    : available = true;
  FakePush.off()
    : available = false,
      allowed = false,
      grant = false,
      launchedBy = null;

  final bool available;
  bool allowed;

  /// What the person answers to the system permission prompt.
  final bool grant;
  final PushMessage? launchedBy;
  int prompts = 0;
  final foregroundCtl = StreamController<PushMessage>.broadcast();
  final openedCtl = StreamController<PushMessage>.broadcast();

  @override
  Future<bool> start() async => available;
  @override
  Future<bool> permitted() async => allowed;
  @override
  Future<bool> requestPermission() async {
    prompts++;
    return allowed = grant;
  }

  @override
  Future<String?> token() async => 'fcm-token-0123456789-abcdef';
  @override
  Stream<String> get tokenRefresh => const Stream.empty();
  @override
  Stream<PushMessage> get foreground => foregroundCtl.stream;
  @override
  Stream<PushMessage> get opened => openedCtl.stream;
  @override
  Future<PushMessage?> initial() async => launchedBy;
}

const _providers = {'GET /api/auth/providers': _providersOk};
(int, Object?) _providersOk(RequestOptions _, Map<String, dynamic> _) => (
  200,
  {
    'google': true,
    'google_client_id': 'web-client.apps',
    'email_delivery': true,
  },
);

void main() {
  testWidgets('signed out: login screen in Thai by default', (tester) async {
    await pumpApp(tester);
    expect(find.text('แอปสำหรับเจ้าของสัตว์เลี้ยง'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'เข้าสู่ระบบ'), findsOneWidget);
  });

  testWidgets('uses the saved language', (tester) async {
    await pumpApp(tester, prefs: {'language': 'en'});
    expect(find.text('For pet owners'), findsOneWidget);
  });

  testWidgets(
    'first launch asks for the language once; it switches at once; no settings button on login',
    (tester) async {
      await pumpApp(tester, firstRun: true);
      expect(find.text('เลือกภาษา'), findsOneWidget);
      expect(find.textContaining('เปลี่ยนภายหลังได้'), findsOneWidget);
      expect(find.text('ตั้งค่า'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('first-lang-en')));
      await tester.pumpAndSettle();
      expect(find.text('Choose a language'), findsOneWidget);
      expect(find.textContaining('change this later'), findsOneWidget);

      await tester.tap(find.byKey(const Key('first-lang-ok')));
      await tester.pumpAndSettle();
      expect(find.text('For pet owners'), findsOneWidget);
      final sp = await SharedPreferences.getInstance();
      expect(sp.getString('language'), 'en');
    },
  );

  testWidgets(
    'first launch: closing the sheet keeps Thai and does not ask again',
    (tester) async {
      await pumpApp(tester, firstRun: true);
      await tester.tapAt(const Offset(20, 20)); // outside the sheet
      await tester.pumpAndSettle();
      expect(find.text('เลือกภาษา'), findsNothing);
      final sp = await SharedPreferences.getInstance();
      expect(sp.getString('language'), 'th');
    },
  );

  testWidgets('sign in → home greets the owner; tokens are kept', (
    tester,
  ) async {
    final (server, store) = await pumpApp(
      tester,
      routes: {
        'POST /api/auth/login': (_, b) => b['password'] == 'secret123'
            ? (200, session())
            : (401, {'error': 'wrong'}),
        'GET /api/auth/me': (req, _) =>
            req.headers['Authorization'] == 'Bearer A1'
            ? (200, me())
            : (401, {'error': 'login'}),
      },
    );
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'owner@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'เข้าสู่ระบบ'));
    await tester.pumpAndSettle();

    expect(find.text('สวัสดี Somchai'), findsOneWidget);
    expect(store.current?.refresh, 'R1');
    expect(
      server.calls,
      containsAll([
        'POST /api/auth/login',
        'GET /api/auth/me',
        'GET /api/portal/appointments',
      ]),
    );
  });

  testWidgets('wrong password shows the server message', (tester) async {
    await pumpApp(
      tester,
      routes: {
        'POST /api/auth/login': (_, _) =>
            (401, {'error': 'อีเมลหรือรหัสผ่านไม่ถูกต้อง (เหลือ 4 ครั้ง)'}),
      },
    );
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'owner@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'nope');
    await tester.tap(find.widgetWithText(FilledButton, 'เข้าสู่ระบบ'));
    await tester.pumpAndSettle();
    expect(
      find.text('อีเมลหรือรหัสผ่านไม่ถูกต้อง (เหลือ 4 ครั้ง)'),
      findsOneWidget,
    );
  });

  testWidgets('staff accounts are refused and signed out again', (
    tester,
  ) async {
    final (server, store) = await pumpApp(
      tester,
      routes: {
        'POST /api/auth/login': (_, _) => (200, session(roles: ['VET'])),
        'POST /api/auth/logout': (_, _) => (200, {'ok': true}),
      },
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'vet@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'เข้าสู่ระบบ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('บัญชีพนักงานคลินิก'), findsOneWidget);
    expect(store.current, isNull);
    expect(server.calls, contains('POST /api/auth/logout'));
  });

  testWidgets(
    'home header: owner photo, clinic count as plain text, tap opens profile',
    (tester) async {
      final (server, _) = await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        routes: {
          'GET /api/auth/me': (_, _) => (
            200,
            {
              ...me(
                clinics: [
                  {'clinic_id': 1, 'clinic_name': 'Clinic A'},
                  {'clinic_id': 2, 'clinic_name': 'Clinic B'},
                ],
              ),
              'avatar_version': '42',
            },
          ),
          ...emptyPortal(),
        },
      );
      final header = find.byKey(const Key('home-header'));
      expect(
        find.descendant(of: header, matching: find.text('สวัสดี Somchai')),
        findsOneWidget,
      );
      expect(find.text('ผูกไว้ 2 คลินิก'), findsOneWidget);
      // clinic names are no longer squeezed into the header
      expect(find.textContaining('Clinic A'), findsNothing);
      expect(
        server.requests.any(
          (r) => r.uri.toString().contains('/api/portal/avatar?v=42'),
        ),
        isTrue,
        reason: 'the header shows the owner\'s own photo',
      );

      await tester.tap(find.text('ผูกไว้ 2 คลินิก'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
    },
  );

  testWidgets('saved session + new privacy notice → consent gate, then home', (
    tester,
  ) async {
    var accepted = false;
    final (server, _) = await pumpApp(
      tester,
      saved: const Tokens(access: 'A1', refresh: 'R1'),
      routes: {
        'GET /api/auth/me': (_, _) => (200, me(privacyOk: accepted)),
        'POST /api/auth/consent': (_, b) {
          accepted = b['privacy'] == true;
          return (200, {'privacy_ok': accepted});
        },
      },
    );
    expect(find.text('ฉันได้อ่านและยอมรับ'), findsOneWidget);
    await tester.tap(find.text('ฉันได้อ่านและยอมรับ'));
    await tester.pumpAndSettle();
    expect(find.text('สวัสดี Somchai'), findsOneWidget);
    expect(server.calls, contains('POST /api/auth/consent'));
  });

  testWidgets(
    'expired access token is refreshed once and the request retried',
    (tester) async {
      final (server, store) = await pumpApp(
        tester,
        saved: const Tokens(access: 'OLD', refresh: 'R1'),
        routes: {
          'GET /api/auth/me': (req, _) =>
              req.headers['Authorization'] == 'Bearer A2'
              ? (200, me())
              : (401, {'error': 'expired'}),
          'POST /api/auth/refresh': (_, b) => b['refresh_token'] == 'R1'
              ? (200, session(access: 'A2', refresh: 'R2'))
              : (401, {'error': 'bad'}),
        },
      );
      expect(find.text('สวัสดี Somchai'), findsOneWidget);
      expect(store.current?.access, 'A2');
      expect(store.current?.refresh, 'R2');
      expect(
        server.calls.where((c) => c == 'POST /api/auth/refresh').length,
        1,
      );
    },
  );

  testWidgets('refused refresh token → back to login, tokens forgotten', (
    tester,
  ) async {
    final (_, store) = await pumpApp(
      tester,
      saved: const Tokens(access: 'OLD', refresh: 'GONE'),
      routes: {
        'GET /api/auth/me': (_, _) => (401, {'error': 'expired'}),
        'POST /api/auth/refresh': (_, _) => (401, {'error': 'bad'}),
      },
    );
    expect(find.widgetWithText(FilledButton, 'เข้าสู่ระบบ'), findsOneWidget);
    expect(store.current, isNull);
  });

  testWidgets('home lists upcoming appointments and pets; tabs switch', (
    tester,
  ) async {
    final soon = DateTime.now()
        .add(const Duration(days: 2))
        .toUtc()
        .toIso8601String();
    await pumpApp(
      tester,
      saved: const Tokens(access: 'A1', refresh: 'R1'),
      routes: {
        'GET /api/auth/me': (_, _) => (
          200,
          me(
            clinics: [
              {
                'clinic_id': 1,
                'clinic_name': 'Happy Vet',
                'province': 'Bangkok',
                'hn': 'HN001',
              },
            ],
          ),
        ),
        'GET /api/portal/appointments': (_, _) => (
          200,
          {
            'clinics': [],
            'items': [
              {
                'key': 'c1-5',
                'source': 'clinic',
                'id': 5,
                'clinic_id': 1,
                'clinic_name': 'Happy Vet',
                'pet_name': 'Mali',
                'species': 'dog',
                'appointment_at': soon,
                'has_time': true,
                'type': 'vaccine',
                'status': 'confirmed',
              },
            ],
            'suggest': {'clinics': [], 'pets': []},
            'scan_available': false,
          },
        ),
        'GET /api/portal/pets': (_, _) => (
          200,
          {
            'refs': [],
            'groups': [
              {
                'key': 'p3',
                'keys': ['p3'],
                'name': 'Mali',
                'species': 'dog',
                'members': [
                  {
                    'key': 'p3',
                    'kind': 'clinic',
                    'pet_id': 3,
                    'clinic_id': 1,
                    'clinic_name': 'Happy Vet',
                    'name': 'Mali',
                    'species': 'dog',
                    'sex': 'female',
                  },
                ],
              },
            ],
            'suggestions': [],
          },
        ),
      },
    );
    expect(find.textContaining('ฉีดวัคซีน'), findsWidgets);
    expect(find.text('Mali'), findsWidgets); // pet switcher + pet card

    // the tab bar shows a label only on the open tab
    await tester.tap(find.byKey(const ValueKey('nav-2')));
    await tester.pumpAndSettle();
    expect(find.text('ยืนยันแล้ว'), findsOneWidget);

    // the switch counts what is coming up; the other half opens the past
    final tabs = find.byType(TabBar);
    expect(find.descendant(of: tabs, matching: find.text('1')), findsOneWidget);
    await tester.tap(
      find.descendant(of: tabs, matching: find.text('ที่ผ่านมา')),
    );
    await tester.pumpAndSettle();
    expect(find.text('ยืนยันแล้ว'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('nav-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Happy Vet'), findsWidgets);
  });

  for (final (name, uploadStatus, message) in [
    ('uploaded', 200, 'บันทึกแล้ว'),
    ('upload refused', 500, 'บันทึกข้อมูลแล้ว แต่อัปโหลดรูปไม่สำเร็จ'),
  ]) {
    testWidgets('add a pet with a photo: $name', (tester) async {
      var saved = false;
      final (server, _) = await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        photo: XFile('assets/images/google_g.png'),
        routes: {
          'GET /api/auth/me': (_, _) => (200, me()),
          'POST /api/portal/pets': (_, _) {
            saved = true;
            return (
              201,
              {
                'pet': {'key': 'h5'},
              },
            );
          },
          'GET /api/portal/pets': (_, _) {
            final pet = {
              'key': 'h5',
              'name': 'ถุงทอง',
              'species': 'cat',
              'sex': 'unknown',
            };
            return (
              200,
              {
                'refs': [if (saved) pet],
                'groups': [
                  if (saved)
                    {
                      ...pet,
                      'members': [pet],
                    },
                ],
                'suggestions': [],
              },
            );
          },
          'GET /api/portal/pets/h5': (_, _) {
            final pet = {
              'key': 'h5',
              'name': 'ถุงทอง',
              'species': 'cat',
              'sex': 'unknown',
            };
            return (
              200,
              {
                'group': {
                  ...pet,
                  'members': [pet],
                },
                'refs': [pet],
                'suggestions': [],
                'visits': [],
                'vaccinations': [],
                'appointments': [],
                'weights': [],
                'others': [],
              },
            );
          },
          'PUT /api/portal/pets/h5/photo': (_, _) =>
              (uploadStatus, <String, dynamic>{}),
        },
      );
      await tester.tap(find.byKey(const ValueKey('nav-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      // no name yet: nothing is sent
      await tester.tap(find.widgetWithText(FilledButton, 'บันทึก'));
      await tester.pumpAndSettle();
      expect(server.calls, isNot(contains('POST /api/portal/pets')));

      Future<void> pick() async {
        await tester.ensureVisible(find.byKey(const Key('new-pet-photo')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('new-pet-photo')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('เลือกจากคลังภาพ'));
        await tester.pumpAndSettle();
      }

      await pick();
      await tester.tap(find.text('เอารูปออก'));
      await tester.pumpAndSettle();
      expect(find.text('เพิ่มรูปน้อง'), findsOneWidget);
      await pick();
      expect(find.text('เปลี่ยนรูป'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'ถุงทอง');
      // reading the file is real I/O; wait until the new pet's page is there
      final page = find.byKey(const Key('pet-photo'));
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(FilledButton, 'บันทึก'));
        for (var i = 0; i < 100 && page.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      expect(page, findsOneWidget);
      expect(find.textContaining(message), findsOneWidget);
      final writes = server.calls.where((c) => !c.startsWith('GET')).toList();
      expect(writes, [
        'POST /api/portal/pets',
        'PUT /api/portal/pets/h5/photo',
      ]);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('new-pet-photo')), findsNothing);
    });
  }

  // appointment day, its status → what the due vaccine offers on the home page
  for (final (name, d, status, text, button) in [
    ('confirmed', 5, 'confirmed', 'มีนัดฉีดวัคซีนแล้ว', null),
    ('requested', 5, 'pending', 'ขอนัดฉีดแล้ว รอคลินิกยืนยัน', null),
    ('missed', -1, 'confirmed', null, 'จองนัดใหม่'),
    ('for the dose before', -20, 'confirmed', null, 'จองนัดฉีด'),
  ]) {
    testWidgets('home, vaccine due, appointment $name', (tester) async {
      String day(int d) {
        final n = DateTime.now();
        final x = DateTime(n.year, n.month, n.day + d);
        return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
      }

      await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        routes: {
          'GET /api/auth/me': (_, _) => (
            200,
            me(
              clinics: [
                {'clinic_id': 1, 'clinic_name': 'Happy Vet', 'hn': 'HN001'},
              ],
            ),
          ),
          'GET /api/portal': (_, _) => (
            200,
            {
              'clinics': [],
              'pets': [
                {
                  'pet_id': 3,
                  'clinic_id': 1,
                  'clinic_name': 'Happy Vet',
                  'name': 'Mali',
                  'next_vaccine_due': day(1),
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
                  'key': 'c1-5',
                  'source': 'clinic',
                  'id': 5,
                  'clinic_id': 1,
                  'clinic_name': 'Happy Vet',
                  'pet_name': 'Mali',
                  'species': 'cat',
                  'appointment_at': '${day(d)}T10:00:00',
                  'has_time': true,
                  'type': 'vaccine',
                  'status': status,
                },
              ],
              'suggest': {'clinics': [], 'pets': []},
              'scan_available': false,
            },
          ),
        },
      );
      expect(find.text('วัคซีนที่ใกล้ถึงกำหนด'), findsOneWidget);
      if (text != null) expect(find.textContaining(text), findsOneWidget);
      for (final b in ['จองนัดฉีด', 'จองนัดใหม่']) {
        expect(find.text(b), b == button ? findsOneWidget : findsNothing);
      }
    });
  }

  testWidgets('home lists vaccines due; bills show totals by status', (
    tester,
  ) async {
    String day(int d) {
      final x = DateTime.now().add(Duration(days: d));
      return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    }

    await pumpApp(
      tester,
      saved: const Tokens(access: 'A1', refresh: 'R1'),
      routes: {
        'GET /api/auth/me': (_, _) => (
          200,
          me(
            clinics: [
              {'clinic_id': 1, 'clinic_name': 'Happy Vet', 'hn': 'HN001'},
            ],
          ),
        ),
        'GET /api/portal': (_, _) => (
          200,
          {
            'clinics': [],
            'pets': [
              {
                'pet_id': 3,
                'clinic_id': 1,
                'clinic_name': 'Happy Vet',
                'name': 'Mali',
                'next_vaccine_due': day(3),
              },
              {
                'pet_id': 4,
                'clinic_id': 1,
                'clinic_name': 'Happy Vet',
                'name': 'Later',
                'next_vaccine_due': day(60),
              },
            ],
            'invoices': [
              {
                'invoice_id': 1,
                'invoice_no': 'INV-001',
                'status': 'paid',
                'total': 1250,
                'created_at': '2026-12-01T03:00:00Z',
                'clinic_id': 1,
                'clinic_name': 'Happy Vet',
              },
              {
                'invoice_id': 2,
                'invoice_no': 'INV-002',
                'status': 'issued',
                'total': 300.5,
                'created_at': '2026-12-02T03:00:00Z',
                'clinic_id': 1,
                'clinic_name': 'Happy Vet',
              },
            ],
          },
        ),
      },
    );
    expect(find.text('วัคซีนที่ใกล้ถึงกำหนด'), findsOneWidget);
    expect(find.text('จองนัดฉีด'), findsOneWidget);
    expect(find.text('Later'), findsNothing); // due in 60 days: not yet

    await tester.tap(find.byKey(const ValueKey('nav-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ใบเสร็จ / ค่ารักษา'));
    await tester.pumpAndSettle();
    expect(find.text('INV-001'), findsOneWidget);
    expect(find.text('INV-002'), findsOneWidget);
    expect(find.text('1,250.00 บาท'), findsWidgets); // paid total + the bill
    expect(find.text('300.50 บาท'), findsWidgets);
  });

  testWidgets('pet detail: allergies box, owner-only photo; '
      'security page shows Google status', (tester) async {
    final mali = {
      'key': 'p3',
      'kind': 'clinic',
      'pet_id': 3,
      'clinic_id': 1,
      'clinic_name': 'Happy Vet',
      'name': 'Mali',
      'species': 'dog',
      'sex': 'female',
    };
    final group = {
      'key': 'p3',
      'keys': ['p3'],
      'name': 'Mali',
      'species': 'dog',
      'members': [mali],
      'photo_key': 'p3',
      'photo_version': '5',
    };
    final (server, _) = await pumpApp(
      tester,
      saved: const Tokens(access: 'A1', refresh: 'R1'),
      routes: {
        'GET /api/auth/me': (_, _) => (
          200,
          me(
            clinics: [
              {'clinic_id': 1, 'clinic_name': 'Happy Vet', 'hn': 'HN001'},
            ],
          ),
        ),
        'GET /api/portal/pets': (_, _) => (
          200,
          {
            'refs': [mali],
            'groups': [group],
            'suggestions': [],
          },
        ),
        'GET /api/portal/pets/p3': (_, _) => (
          200,
          {
            'group': group,
            'refs': [mali],
            'suggestions': [],
            'visits': [],
            'vaccinations': [],
            'appointments': [],
            'weights': [],
            'others': [],
          },
        ),
        'GET /api/portal': (_, _) => (
          200,
          {
            'clinics': [],
            'pets': [
              {
                'pet_id': 3,
                'clinic_id': 1,
                'clinic_name': 'Happy Vet',
                'name': 'Mali',
                'allergies': 'Penicillin',
                'photo_version': null,
              },
            ],
            'invoices': [],
          },
        ),
        // the owner's photo (bytes are not a real image here; the card still
        // switches to the photo layout)
        'GET /api/portal/pets/p3/photo?v=5': (_, _) => (200, 'img'),
        'GET /api/portal/settings': (_, _) => (
          200,
          {
            'profile': {
              'full_name': 'Somchai Jaidee',
              'has_password': true,
              'google_linked': true,
            },
            'prefs': {},
          },
        ),
      },
    );

    // home: the owner's photo fills the pet card; no photo button on it
    expect(find.byKey(const Key('pet-hero-photo')), findsOneWidget);
    expect(find.byKey(const Key('pet-hero')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('nav-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mali').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pet-allergies')), findsOneWidget);
    expect(find.text('Penicillin'), findsOneWidget);

    await tester.tap(find.byKey(const Key('pet-photo')));
    await tester.pumpAndSettle();
    expect(find.text('รูปโปรไฟล์ของ Mali'), findsOneWidget);
    expect(find.text('รูปนี้เห็นเฉพาะคุณ คลินิกไม่เห็น'), findsOneWidget);
    expect(find.text('ลบรูป'), findsOneWidget);
    // the owner's own photo, never the clinic's
    expect(
      server.calls.any((c) => c.startsWith('GET /api/portal/pets/p3/photo')),
      isTrue,
    );
    expect(server.calls.any((c) => c.contains('/api/pets/')), isFalse);
    await tester.tapAt(const Offset(10, 10)); // close the sheet
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.byKey(const Key('pet-allergies')))).pop();
    await tester.pumpAndSettle();

    await openSettingsPage(tester, 'รหัสผ่านและการเข้าสู่ระบบ');
    expect(find.byKey(const Key('google-status')), findsOneWidget);
    expect(find.text('บัญชี Google'), findsOneWidget);
    expect(find.text('เชื่อมแล้ว'), findsOneWidget);
    // let the 5-minute photo cache timer run out
    await tester.pump(const Duration(minutes: 6));
  });

  testWidgets('pet detail: every tab; a booked vaccine cannot be booked twice', (
    tester,
  ) async {
    String day(int d) {
      final n = DateTime.now();
      final x = DateTime(n.year, n.month, n.day + d);
      return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    }

    final mali = {
      'key': 'p3',
      'kind': 'clinic',
      'pet_id': 3,
      'clinic_id': 1,
      'clinic_name': 'Happy Vet',
      'name': 'Mali',
      'species': 'cat',
      'sex': 'female',
    };
    final group = {
      'key': 'p3',
      'keys': ['p3'],
      'name': 'Mali',
      'species': 'cat',
      'members': [mali],
    };
    var appointments = <Map<String, Object?>>[
      {
        'appointment_id': 7,
        'appointment_at': '${day(8)}T10:00:00',
        'type': 'vaccine',
        'status': 'confirmed',
        'clinic_id': 1,
        'clinic_name': 'Happy Vet',
      },
    ];
    await pumpApp(
      tester,
      saved: const Tokens(access: 'A1', refresh: 'R1'),
      routes: {
        'GET /api/auth/me': (_, _) => (
          200,
          me(
            clinics: [
              {'clinic_id': 1, 'clinic_name': 'Happy Vet', 'hn': 'HN001'},
            ],
          ),
        ),
        'GET /api/portal/pets': (_, _) => (
          200,
          {
            'refs': [mali],
            'groups': [group],
            'suggestions': [],
          },
        ),
        'GET /api/portal/pets/p3': (_, _) => (
          200,
          {
            'group': group,
            'refs': [mali],
            'suggestions': [],
            'others': [],
            'visits': [
              {
                'visit_id': 5,
                'visit_date': day(-3),
                'diagnosis': 'Otitis externa',
                'doctor_name': 'Dr. A',
                'clinic_id': 1,
                'clinic_name': 'Happy Vet',
              },
            ],
            'vaccinations': [
              {
                'vaccine_name': 'FVRCP',
                'dose_no': 2,
                'vaccinated_at': day(-370),
                'next_due_date': day(-5),
                'clinic_id': 1,
                'clinic_name': 'Happy Vet',
              },
            ],
            'appointments': appointments,
            'weights': [
              {
                'id': 'a',
                'pet_key': 'p3',
                'weight_kg': 3.6,
                'date': day(-90),
                'place': 'Happy Vet',
              },
              {
                'id': 'b',
                'pet_key': 'p3',
                'weight_kg': 4.1,
                'date': day(-3),
                'place': 'Happy Vet',
              },
            ],
          },
        ),
        'GET /api/portal/files': (_, _) => (200, []),
      },
    );
    await tester.tap(find.byKey(const ValueKey('nav-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mali').last);
    await tester.pumpAndSettle();

    expect(find.text('Otitis externa'), findsOneWidget);
    expect(find.text('Dr. A'), findsOneWidget); // the clinic is in the heading

    Finder tab(String s) =>
        find.descendant(of: find.byType(TabBar), matching: find.text(s));
    await tester.tap(tab('วัคซีน'));
    await tester.pumpAndSettle();
    expect(find.text('มีนัดฉีดวัคซีนแล้ว'), findsOneWidget);
    expect(find.byKey(const Key('book-vaccine')), findsNothing);

    await tester.tap(tab('นัดหมาย'));
    await tester.pumpAndSettle();
    expect(find.text('ที่จะถึง'), findsOneWidget);
    expect(find.byKey(const ValueKey('fab-book')), findsOneWidget);

    await tester.tap(tab('น้ำหนัก'));
    await tester.pumpAndSettle();
    expect(find.text('4.1 กก.'), findsWidgets);
    expect(find.textContaining('เพิ่มขึ้น 0.5 กก.'), findsOneWidget);

    await tester.tap(tab('ผลตรวจ'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // the appointment's day passes with no dose recorded → book again
    appointments = [
      {...appointments.first, 'appointment_at': '${day(-1)}T10:00:00'},
    ];
    ProviderScope.containerOf(tester.element(find.byType(TabBar)))
        .invalidate(petOverviewProvider);
    await tester.pumpAndSettle();
    await tester.tap(tab('วัคซีน'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('vaccine-again')), findsOneWidget);
    expect(find.text('จองนัดใหม่'), findsOneWidget);
    await tester.tap(find.byKey(const Key('book-vaccine')));
    await tester.pumpAndSettle();
    expect(find.text('ฉีดวัคซีน'), findsWidgets); // the form, type filled in
  });

  testWidgets('Google: a new account asks for name + phone, then signs in', (
    tester,
  ) async {
    final google = FakeGoogle('id-new');
    final (server, store) = await pumpApp(
      tester,
      google: google,
      routes: {
        ..._providers,
        'POST /api/auth/google/token': (_, b) => b['id_token'] == 'id-new'
            ? (
                202,
                {
                  'signup_ticket': 'T1',
                  'email': 'new@gmail.com',
                  'name': 'New Person',
                },
              )
            : (401, {'error': 'bad'}),
        'POST /api/auth/google/complete': (_, b) =>
            b['signup_ticket'] == 'T1' && b['accept_privacy'] == true
            ? (200, session())
            : (400, {'error': 'bad'}),
        'GET /api/auth/me': (_, _) => (200, me()),
      },
    );
    expect(find.byType(GoogleLogo), findsOneWidget);
    await tester.tap(find.byKey(const Key('google-sign-in')));
    await tester.pumpAndSettle();
    expect(google.asked, ['web-client.apps']);
    expect(find.text('new@gmail.com'), findsOneWidget);
    expect(find.text('New Person'), findsOneWidget, reason: 'name from Google');

    await tester.enterText(find.byKey(const Key('google-phone')), '0812345678');
    await tester.tap(find.widgetWithText(FilledButton, 'สมัครและเข้าสู่ระบบ'));
    await tester.pumpAndSettle();
    expect(
      find.text('กรุณาอ่านและยอมรับนโยบายความเป็นส่วนตัวก่อนสมัคร'),
      findsOneWidget,
    );
    expect(server.calls, isNot(contains('POST /api/auth/google/complete')));

    await tester.tap(find.byKey(const Key('google-privacy')));
    await tester.tap(find.widgetWithText(FilledButton, 'สมัครและเข้าสู่ระบบ'));
    await tester.pumpAndSettle();
    expect(find.text('สวัสดี Somchai'), findsOneWidget);
    expect(store.current?.refresh, 'R1');
  });

  testWidgets(
    'Google: existing account signs straight in; closing the picker does nothing',
    (tester) async {
      final (server, _) = await pumpApp(
        tester,
        google: FakeGoogle(null),
        routes: {..._providers},
      );
      await tester.tap(find.byKey(const Key('google-sign-in')));
      await tester.pumpAndSettle();
      expect(server.calls, isNot(contains('POST /api/auth/google/token')));
      expect(find.text('แอปสำหรับเจ้าของสัตว์เลี้ยง'), findsOneWidget);
      expect(find.textContaining('ผิดพลาด'), findsNothing);
    },
  );

  testWidgets('Google: existing account signs straight in', (tester) async {
    await pumpApp(
      tester,
      routes: {
        ..._providers,
        'POST /api/auth/google/token': (_, _) => (200, session()),
        'GET /api/auth/me': (_, _) => (200, me()),
      },
    );
    await tester.tap(find.byKey(const Key('google-sign-in')));
    await tester.pumpAndSettle();
    expect(find.text('สวัสดี Somchai'), findsOneWidget);
  });

  testWidgets(
    'Security: link Google (same e-mail); a mismatch shows the server message',
    (tester) async {
      var linked = false;
      var mismatch = true;
      final (server, _) = await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        routes: {
          ..._providers,
          'GET /api/auth/me': (_, _) => (200, me()),
          'GET /api/portal/settings': (_, _) => (
            200,
            {
              'profile': {
                'full_name': 'Somchai Jaidee',
                'has_password': true,
                'google_linked': linked,
              },
              'prefs': {},
            },
          ),
          'POST /api/auth/google/link': (_, b) {
            if (mismatch) {
              return (
                400,
                {
                  'error': 'ต้องใช้บัญชี Google ที่อีเมลตรงกับบัญชีนี้ (owner@example.com)',
                  'code': 'EMAIL_MISMATCH',
                },
              );
            }
            linked = true;
            return (200, {'google_linked': true});
          },
        },
      );
      await openSettingsPage(tester, 'รหัสผ่านและการเข้าสู่ระบบ');
      final tile = find.byKey(const Key('google-status'));
      expect(
        find.descendant(of: tile, matching: find.byType(GoogleLogo)),
        findsOneWidget,
      );
      expect(find.text('ยังไม่เชื่อม'), findsOneWidget);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.textContaining('อีเมลตรงกับบัญชีนี้'), findsOneWidget);
      expect(find.text('ยังไม่เชื่อม'), findsOneWidget);

      mismatch = false;
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('เชื่อมแล้ว'), findsOneWidget);
      expect(
        server.calls.where((c) => c == 'POST /api/auth/google/link').length,
        2,
      );
    },
  );

  testWidgets('delete account: explain → tick → type the word → '
      'server deletes, tokens forgotten, goodbye page', (tester) async {
    Object? sent;
    final (server, store) = await pumpApp(
      tester,
      saved: const Tokens(access: 'A1', refresh: 'R1'),
      routes: {
        'GET /api/auth/me': (_, _) => (200, me()),
        'DELETE /api/auth/me': (_, b) {
          sent = b;
          return (200, {'ok': true});
        },
      },
    );
    await openSettingsPage(tester, 'ลบบัญชี');
    expect(find.text('สิ่งที่จะถูกลบ'), findsOneWidget);
    expect(find.text('สิ่งที่คลินิกยังเก็บไว้'), findsOneWidget);

    FilledButton button(String key) =>
        tester.widget<FilledButton>(find.byKey(ValueKey(key)));
    expect(button('delete-continue').onPressed, isNull, reason: 'tick first');
    await tester.tap(find.byKey(const ValueKey('delete-understood')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-continue')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('delete-word')), 'ลบ');
    await tester.pump();
    expect(button('delete-forever').onPressed, isNull, reason: 'wrong word');
    await tester.enterText(
      find.byKey(const ValueKey('delete-word')),
      'ลบบัญชี',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('delete-forever')));
    await tester.pumpAndSettle();

    expect(server.calls, contains('DELETE /api/auth/me'));
    expect(sent, {'confirm': true});
    expect(store.current, isNull);
    expect(find.text('ลบบัญชีแล้ว'), findsOneWidget);
    await tester.tap(find.text('กลับหน้าเข้าสู่ระบบ'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'เข้าสู่ระบบ'), findsOneWidget);
  });

  testWidgets('profile: More card → profile page → edit name and phone', (
    tester,
  ) async {
    var name = 'Somchai Jaidee';
    final (server, _) = await pumpApp(
      tester,
      saved: const Tokens(access: 'A1', refresh: 'R1'),
      routes: {
        'GET /api/auth/me': (_, _) => (
          200,
          {
            ...me(),
            'full_name': name,
            'created_at': '2026-12-01T03:00:00Z',
            'avatar_version': null,
          },
        ),
        'GET /api/portal/settings': (_, _) => (
          200,
          {
            'profile': {'has_password': true, 'google_linked': true},
            'prefs': {},
          },
        ),
        'PATCH /api/portal/settings': (_, b) {
          name = b['full_name'] as String;
          return (200, {'profile': {}, 'prefs': {}});
        },
      },
    );
    await tester.tap(find.byKey(const ValueKey('nav-3')));
    await tester.pumpAndSettle();
    expect(find.text('ดูและแก้ไขโปรไฟล์'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('profile-card')));
    await tester.pumpAndSettle();

    expect(find.text('ใช้ Pawbean ตั้งแต่ ธันวาคม 2569'), findsOneWidget);
    expect(find.text('รูปนี้เห็นเฉพาะคุณ คลินิกไม่เห็น'), findsOneWidget);
    expect(find.text('owner@example.com'), findsOneWidget);
    expect(find.text('เข้าสู่ระบบด้วย Google ได้'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('profile-edit')));
    await tester.pumpAndSettle();
    expect(find.text('อีเมลใช้เข้าสู่ระบบ จึงเปลี่ยนไม่ได้'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('profile-name')),
      'Somchai Rakmaew',
    );
    await tester.tap(find.byKey(const ValueKey('profile-save')));
    await tester.pumpAndSettle();
    expect(server.calls, contains('PATCH /api/portal/settings'));
    expect(
      find.byKey(const ValueKey('profile-save')),
      findsNothing,
      reason: 'closed',
    );
    expect(find.text('Somchai Rakmaew'), findsWidgets);

    // the photo sheet: no photo yet → take / choose only, no remove
    await tester.tap(find.byKey(const ValueKey('avatar-camera')));
    await tester.pumpAndSettle();
    expect(find.text('เลือกจากคลังภาพ'), findsOneWidget);
    expect(find.text('ลบรูปโปรไฟล์'), findsNothing);
  });

  testWidgets('settings dropdown opens the notification settings page', (
    tester,
  ) async {
    await pumpApp(
      tester,
      saved: const Tokens(access: 'A1', refresh: 'R1'),
      routes: {
        'GET /api/auth/me': (_, _) => (200, me()),
        'GET /api/portal/settings': (_, _) => (
          200,
          {
            'profile': {'has_password': true},
            'prefs': {'push': true, 'appointment_reminder': true},
          },
        ),
      },
    );
    await tester.tap(find.byKey(const ValueKey('nav-3')));
    await tester.pumpAndSettle();
    expect(find.text('ตั้งค่าการแจ้งเตือน'), findsNothing, reason: 'closed');
    await openSettingsPage(tester, 'ตั้งค่าการแจ้งเตือน');
    expect(find.text('เลือกเรื่องที่อยากให้ Pawbean แจ้ง'), findsOneWidget);
    expect(find.byKey(const ValueKey('pref-push')), findsOneWidget);
    expect(find.text('24 ชั่วโมงก่อน'), findsOneWidget);
  });

  group('push notifications', () {
    Map<String, Handler> devices(List<Map<String, dynamic>> log) => {
      'GET /api/auth/me': (_, _) => (200, me()),
      'POST /api/devices': (_, b) {
        log.add({'op': 'add', ...b});
        return (200, {'ok': true});
      },
      'DELETE /api/devices': (_, b) {
        log.add({'op': 'remove', ...b});
        return (200, {'ok': true});
      },
      'POST /api/auth/logout': (_, _) => (200, {'ok': true}),
    };

    testWidgets('asks once; Allow → this phone is registered; '
        'sign-out removes it before the session ends', (tester) async {
      final log = <Map<String, dynamic>>[];
      final push = FakePush();
      final (server, _) = await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        push: push,
        routes: devices(log),
      );
      expect(find.text('รับการแจ้งเตือนบนมือถือ'), findsOneWidget);
      await tester.tap(find.text('อนุญาต'));
      await tester.pumpAndSettle();
      expect(push.prompts, 1);
      expect(log, [
        {
          'op': 'add',
          'token': 'fcm-token-0123456789-abcdef',
          'platform': 'android',
        },
      ]);

      await tester.tap(find.byKey(const ValueKey('nav-3')));
      await tester.pumpAndSettle();
      final out = find.text('ออกจากระบบ');
      await tester.scrollUntilVisible(
        out,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      // past the floating tab bar
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(out);
      await tester.pumpAndSettle();
      await tester.tap(find.text('ออกจากระบบ').last);
      await tester.pumpAndSettle();
      expect(log.last, {
        'op': 'remove',
        'token': 'fcm-token-0123456789-abcdef',
      });
      expect(
        server.calls.indexOf('DELETE /api/devices'),
        lessThan(server.calls.indexOf('POST /api/auth/logout')),
      );
    });

    testWidgets('"Not now" is remembered and nothing is registered', (
      tester,
    ) async {
      final log = <Map<String, dynamic>>[];
      final push = FakePush();
      await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        push: push,
        routes: devices(log),
      );
      await tester.tap(find.text('ไว้ทีหลัง'));
      await tester.pumpAndSettle();
      expect(push.prompts, 0);
      expect(log, isEmpty);
      final sp = await SharedPreferences.getInstance();
      expect(sp.getBool('push_asked'), isTrue);
    });

    testWidgets('already allowed: registers without asking; '
        'a message while open shows a banner whose View opens appointments', (
      tester,
    ) async {
      final log = <Map<String, dynamic>>[];
      final push = FakePush(allowed: true);
      await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        push: push,
        routes: devices(log),
      );
      expect(find.text('รับการแจ้งเตือนบนมือถือ'), findsNothing);
      expect(log.single['op'], 'add');

      // a second message replaces the first banner; swipe up dismisses it
      push.foregroundCtl.add(
        const PushMessage(
          title: 'เตือนนัด: โมจิ',
          kind: 'appointment_reminder',
        ),
      );
      await tester.pumpAndSettle();
      push.foregroundCtl.add(
        const PushMessage(
          title: 'นัดของ ข้าวปั้น ถูกยกเลิก',
          body: 'อ. 29 ธ.ค. 14:00 · เพ็ทแคร์',
          link: '/portal/appointments',
          kind: 'appointment_cancelled',
          pet: 'ข้าวปั้น',
          clinic: 'เพ็ทแคร์',
        ),
      );
      await tester.pumpAndSettle();
      final banner = find.byKey(const Key('push-banner'));
      expect(banner, findsOneWidget);
      expect(find.text('เตือนนัด: โมจิ'), findsNothing);
      expect(find.text('นัดของ ข้าวปั้น ถูกยกเลิก'), findsOneWidget);
      expect(find.text(' · เมื่อสักครู่'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);

      await tester.tap(find.descendant(of: banner, matching: find.text('ดู')));
      await tester.pumpAndSettle();
      expect(banner, findsNothing);
      expect(find.byType(AppointmentsScreen), findsOneWidget);
    });

    testWidgets('banner: swipe up closes it; left alone it goes by itself', (
      tester,
    ) async {
      final push = FakePush(allowed: true);
      await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        push: push,
        routes: devices([]),
      );
      push.foregroundCtl.add(const PushMessage(title: 'ใหม่ 1'));
      await tester.pumpAndSettle();
      await tester.fling(
        find.byKey(const Key('push-banner')),
        const Offset(0, -300),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('push-banner')), findsNothing);
      expect(find.byType(AppointmentsScreen), findsNothing);

      push.foregroundCtl.add(const PushMessage(title: 'ใหม่ 2'));
      await tester.pumpAndSettle();
      expect(find.text('ใหม่ 2'), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('push-banner')), findsNothing);
    });

    testWidgets('opened from a referral notification → referrals page', (
      tester,
    ) async {
      await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        push: FakePush(
          allowed: true,
          launchedBy: const PushMessage(title: 'x', link: '/portal/referrals'),
        ),
        routes: {
          ...devices([]),
          'GET /api/portal/referrals': (_, _) => (200, <Object>[]),
        },
      );
      expect(find.text('ใบส่งตัว / ย้ายประวัติ'), findsOneWidget);
    });

    test('notification links → app pages', () {
      expect(routeForLink('/portal/appointments?ext=3'), (
        path: '/appointments',
        tab: true,
      ));
      expect(routeForLink('/portal/appointments?book=vaccine'), (
        path: '/appointments',
        tab: true,
      ));
      expect(routeForLink('/portal/pets?match=1'), (path: '/pets', tab: true));
      expect(routeForLink('/portal/referrals'), (
        path: '/referrals',
        tab: false,
      ));
      expect(routeForLink('https://x.app/portal/referrals'), (
        path: '/referrals',
        tab: false,
      ));
      expect(routeForLink(null), (path: '/notifications', tab: false));
      expect(routeForLink('/somewhere-else'), (
        path: '/notifications',
        tab: false,
      ));
    });
  });

  testWidgets(
    'New appointment sheet: "scan a slip" only while scanning is on',
    (tester) async {
      var scan = false;
      await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        routes: {
          'GET /api/auth/me': (_, _) => (200, me()),
          'GET /api/portal/appointments': (_, _) => (
            200,
            {
              'clinics': [],
              'items': [],
              'suggest': {'clinics': [], 'pets': []},
              'scan_available': scan,
            },
          ),
        },
      );
      await tester.tap(find.byKey(const ValueKey('nav-2')));
      await tester.pumpAndSettle();

      Future<void> openSheet() async {
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();
        expect(find.text('บันทึกนัดของคลินิก'), findsOneWidget);
      }

      await openSheet();
      expect(find.byKey(const Key('new-scan')), findsNothing);
      expect(find.text('สแกนใบนัด'), findsNothing);
      await tester.tapAt(const Offset(10, 10)); // close the sheet
      await tester.pumpAndSettle();

      scan = true;
      ProviderScope.containerOf(
        tester.element(find.byType(FloatingActionButton)),
      ).invalidate(appointmentsProvider);
      await tester.pumpAndSettle();
      await openSheet();
      expect(find.byKey(const Key('new-scan')), findsOneWidget);
    },
  );

  testWidgets(
    'Own appointment form: clinics in the system are suggested and linked',
    (tester) async {
      await pumpApp(
        tester,
        saved: const Tokens(access: 'A1', refresh: 'R1'),
        routes: {
          'GET /api/auth/me': (_, _) => (200, me()),
          'GET /api/portal/appointments': (_, _) => (
            200,
            {
              'clinics': [],
              'items': [],
              'suggest': {
                'clinics': [
                  {'clinic_name': 'Happy Vet', 'clinic_phone': null},
                  {'clinic_name': 'คลินิกหมอบ้าน', 'clinic_phone': '021'},
                ],
                'pets': [],
                'system_clinics': [
                  {
                    'clinic_id': 2,
                    'clinic_name': 'Happy Vet',
                    'clinic_phone': '02-555-0000',
                    'province': 'Bangkok',
                  },
                ],
              },
              'scan_available': false,
            },
          ),
        },
      );
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .push('/external');
      await tester.pumpAndSettle();

      final field = find.byType(TextFormField).first;
      await tester.enterText(field, 'happy');
      await tester.pumpAndSettle();
      // one entry per name: the system clinic, marked, not the old typed one
      expect(find.byKey(const Key('clinic-option-Happy Vet')), findsOneWidget);
      expect(find.text('ในระบบ'), findsOneWidget);
      expect(find.byKey(const Key('clinic-matched')), findsNothing);

      await tester.tap(find.byKey(const Key('clinic-option-Happy Vet')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('clinic-matched')), findsOneWidget);
      expect(find.text('02-555-0000'), findsOneWidget); // phone filled in

      // a name the owner typed before is still offered, without the mark
      await tester.enterText(field, 'หมอบ้าน');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('clinic-option-คลินิกหมอบ้าน')),
        findsOneWidget,
      );
      expect(find.text('ในระบบ'), findsNothing);
      expect(find.byKey(const Key('clinic-matched')), findsNothing);

      // typing the name exactly (spaces and case ignored) links it too
      await tester.enterText(field, 'happy  vet');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('clinic-matched')), findsOneWidget);
    },
  );
}

/// More tab → "Settings & privacy" dropdown → the item called [label].
Future<void> openSettingsPage(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const ValueKey('nav-3')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('การตั้งค่าและความเป็นส่วนตัว'));
  await tester.pumpAndSettle();
  final item = find.text(label);
  // to the end of the list: every item is then clear of the floating tab bar
  await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}
