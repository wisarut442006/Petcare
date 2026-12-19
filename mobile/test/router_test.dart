import 'package:flutter_test/flutter_test.dart';

import 'package:petcare_owner/core/auth/auth_controller.dart';
import 'package:petcare_owner/core/models.dart';
import 'package:petcare_owner/core/router.dart';

Me _me({bool privacyOk = true}) => Me(
  userId: 1,
  email: 'a@b.c',
  fullName: 'A',
  roles: const ['OWNER'],
  clinics: const [],
  privacyOk: privacyOk,
  aiScanConsent: false,
);

void main() {
  test('while the session is being checked everything goes to /splash', () {
    expect(authRedirect(const AuthLoading(), '/'), '/splash');
    expect(authRedirect(const AuthLoading(), '/splash'), isNull);
    expect(authRedirect(AuthUnavailable(Exception()), '/pets'), '/splash');
  });

  test('signed out: only the public pages', () {
    expect(authRedirect(const SignedOut(), '/'), '/login');
    expect(authRedirect(const SignedOut(), '/pet/p1'), '/login');
    expect(authRedirect(const SignedOut(), '/register'), isNull);
    expect(authRedirect(const SignedOut(), '/forgot-password'), isNull);
    expect(authRedirect(const SignedOut(), '/settings'), isNull);
    expect(
      authRedirect(const SignedOut(), '/settings/notifications'),
      '/login',
    );
  });

  test('just deleted the account: the goodbye page, then sign-in works', () {
    const s = SignedOut(deleted: true);
    expect(authRedirect(s, '/settings/delete-account'), '/account-deleted');
    expect(authRedirect(s, '/account-deleted'), isNull);
    expect(authRedirect(s, '/login'), isNull);
    expect(authRedirect(SignedIn(_me()), '/account-deleted'), '/');
  });

  test('signed in without the current privacy notice: consent first', () {
    final s = SignedIn(_me(privacyOk: false));
    expect(authRedirect(s, '/'), '/consent');
    expect(authRedirect(s, '/appointments'), '/consent');
    expect(authRedirect(s, '/consent'), isNull);
  });

  test('signed in: sign-in pages lead home, the rest stays', () {
    final s = SignedIn(_me());
    expect(authRedirect(s, '/login'), '/');
    expect(authRedirect(s, '/consent'), '/');
    expect(authRedirect(s, '/splash'), '/');
    expect(authRedirect(s, '/pet/p1'), isNull);
    expect(authRedirect(s, '/settings'), isNull);
  });

  test('appointment flags', () {
    final future = DateTime.now().add(const Duration(days: 1));
    final past = DateTime.now().subtract(const Duration(days: 1));
    Appointment a({
      required bool external,
      required DateTime at,
      required String status,
      bool hasTime = true,
    }) => Appointment(
      key: 'k',
      external: external,
      id: 1,
      clinicId: external ? null : 1,
      clinicName: 'X',
      petName: 'Y',
      at: at,
      hasTime: hasTime,
      type: 'checkup',
      status: status,
    );
    expect(
      a(external: false, at: future, status: 'pending').cancellable,
      isTrue,
    );
    expect(
      a(external: false, at: past, status: 'pending').cancellable,
      isFalse,
    );
    expect(
      a(external: true, at: future, status: 'scheduled').cancellable,
      isFalse,
    );
    expect(
      a(external: true, at: past, status: 'scheduled').awaitingOutcome,
      isTrue,
    );
    expect(
      a(external: true, at: past, status: 'done').awaitingOutcome,
      isFalse,
    );
    // a date-only outside appointment today is still upcoming
    final todayMidnight = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
    expect(
      a(
        external: true,
        at: todayMidnight,
        status: 'scheduled',
        hasTime: false,
      ).isUpcoming,
      isTrue,
    );
  });
}
