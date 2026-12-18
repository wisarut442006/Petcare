import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:petcare_owner/core/api_client.dart';
import 'package:petcare_owner/core/auth/token_store.dart';
import 'package:petcare_owner/core/locale.dart';
import 'package:petcare_owner/main.dart';

import 'fake_server.dart';

Future<(FakeServer, TokenStore)> pumpApp(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  Map<String, Handler> routes = const {},
  Tokens? saved,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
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
      ],
      child: const PetCareApp(),
    ),
  );
  await tester.pumpAndSettle();
  return (server, store);
}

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

  testWidgets('settings opens from the login screen and lists both languages', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('ตั้งค่า'));
    await tester.pumpAndSettle();
    expect(find.text('ไทย'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
  });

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

    await tester.tap(find.byKey(const ValueKey('nav-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Happy Vet'), findsWidgets);
  });
}
