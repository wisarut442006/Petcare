import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/appointments/appointments_screen.dart';
import '../features/appointments/book_screen.dart';
import '../features/appointments/external_form_screen.dart';
import '../features/appointments/scan_slip_screen.dart';
import '../features/auth/consent_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/google_signup_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/home/home_screen.dart';
import '../features/home/shell.dart';
import '../features/more/bills_screen.dart';
import '../features/more/password_screen.dart';
import '../features/more/profile_screen.dart';
import '../features/more/more_screen.dart';
import '../features/more/notifications_screen.dart';
import '../features/more/referrals_screen.dart';
import '../features/pets/pet_detail_screen.dart';
import '../features/pets/pet_form_screen.dart';
import '../features/pets/pets_screen.dart';
import '../features/pets/visit_screen.dart';
import '../features/settings/delete_account_screen.dart';
import '../features/settings/language_screen.dart';
import '../features/settings/notify_settings_screen.dart';
import '../features/settings/privacy_settings_screen.dart';
import '../features/settings/security_screen.dart';
import 'auth/auth_controller.dart';
import 'auth/google_auth.dart';
import 'models.dart';

/// Screens open without signing in.
const _publicPaths = [
  '/login',
  '/register',
  '/forgot-password',
  '/google-signup',
  '/settings',
  '/account-deleted',
];

/// Where [auth] may be, given the location asked for; null = stay.
@visibleForTesting
String? authRedirect(AuthState auth, String location) {
  final public = _publicPaths.contains(location);
  switch (auth) {
    case AuthLoading() || AuthUnavailable():
      return location == '/splash' ? null : '/splash';
    case SignedOut(:final deleted):
      if (public) return null;
      return deleted ? '/account-deleted' : '/login';
    case SignedIn(:final me):
      if (!me.privacyOk) return location == '/consent' ? null : '/consent';
      if (public && location != '/settings') return '/';
      if (location == '/splash' || location == '/consent') return '/';
      return null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  // the router stays the same; auth changes only re-run the redirect
  final refresh = ValueNotifier(0);
  ref.listen(authProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) =>
        authRedirect(ref.read(authProvider), state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/google-signup',
        builder: (_, s) => GoogleSignupScreen(signup: s.extra! as GoogleSignup),
      ),
      GoRoute(path: '/consent', builder: (_, _) => const ConsentScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const LanguageScreen()),
      GoRoute(
        path: '/account-deleted',
        builder: (_, _) => const AccountDeletedScreen(),
      ),

      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/pets', builder: (_, _) => const PetsScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/appointments',
                builder: (_, _) => const AppointmentsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/more', builder: (_, _) => const MoreScreen()),
            ],
          ),
        ],
      ),

      // full-screen pages above the tabs
      GoRoute(path: '/pet/new', builder: (_, _) => const PetFormScreen()),
      GoRoute(
        path: '/pet/:key',
        builder: (_, s) => PetDetailScreen(petKey: s.pathParameters['key']!),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, s) => PetFormScreen(editKey: s.pathParameters['key']),
          ),
        ],
      ),
      GoRoute(
        path: '/visit/:clinic/:visit',
        builder: (_, s) => VisitScreen(
          clinicId: int.parse(s.pathParameters['clinic']!),
          visitId: int.parse(s.pathParameters['visit']!),
        ),
      ),
      GoRoute(
        path: '/book',
        builder: (_, s) {
          final q = s.uri.queryParameters;
          return BookScreen(
            clinicId: int.tryParse(q['clinic'] ?? ''),
            petId: int.tryParse(q['pet'] ?? ''),
            type: q['type'],
          );
        },
      ),
      GoRoute(
        path: '/external',
        builder: (_, s) => ExternalFormScreen(
          initial: s.extra is ExternalFormArgs
              ? s.extra as ExternalFormArgs
              : null,
        ),
      ),
      GoRoute(path: '/scan', builder: (_, _) => const ScanSlipScreen()),
      GoRoute(path: '/referrals', builder: (_, _) => const ReferralsScreen()),
      GoRoute(path: '/bills', builder: (_, _) => const BillsScreen()),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(
        path: '/profile/edit',
        builder: (_, _) => const ProfileEditScreen(),
      ),
      GoRoute(
        path: '/password',
        builder: (_, s) => PasswordScreen(hasPassword: s.extra != false),
      ),
      GoRoute(
        path: '/referral',
        builder: (_, s) => ReferralQrScreen(referral: s.extra! as Referral),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/settings/notifications',
        builder: (_, _) => const NotifySettingsScreen(),
      ),
      GoRoute(
        path: '/settings/privacy',
        builder: (_, _) => const PrivacySettingsScreen(),
      ),
      GoRoute(
        path: '/settings/security',
        builder: (_, _) => const SecurityScreen(),
      ),
      GoRoute(
        path: '/settings/delete-account',
        builder: (_, _) => const DeleteAccountScreen(),
      ),
    ],
  );
});
