import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../api_error.dart';
import '../models.dart';
import '../push.dart';
import 'google_auth.dart';
import 'token_store.dart';

/// Where the session stands. The router sends each state to its screen.
sealed class AuthState {
  const AuthState();
}

/// Reading the saved session at start-up.
class AuthLoading extends AuthState {
  const AuthLoading();
}

/// The saved session could not be checked (no network). Retry from the splash screen.
class AuthUnavailable extends AuthState {
  const AuthUnavailable(this.error);
  final Object error;
}

class SignedOut extends AuthState {
  const SignedOut({this.expired = false, this.deleted = false});

  /// True when the server ended the session (shown as a note on the login screen).
  final bool expired;

  /// True right after the owner deleted their account (the app shows a goodbye page).
  final bool deleted;
}

class SignedIn extends AuthState {
  const SignedIn(this.me);
  final Me me;
}

/// Staff accounts use the web app; this app is for pet owners only.
class StaffAccountException implements Exception {
  const StaffAccountException();
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(restore);
    return const AuthLoading();
  }

  TokenStore get _store => ref.read(tokenStoreProvider);
  Dio get _dio => ref.read(dioProvider);

  /// Start-up: use the saved tokens if the server still accepts them.
  Future<void> restore() async {
    state = const AuthLoading();
    final tokens = await _store.load();
    if (tokens == null) {
      state = const SignedOut();
      return;
    }
    try {
      await _loadMe();
    } catch (e) {
      final code = apiStatus(e);
      if (code == 401 || e is StaffAccountException) {
        await _store.clear();
        state = const SignedOut();
      } else {
        state = AuthUnavailable(e);
      }
    }
  }

  Future<void> _loadMe() async {
    final res = await _dio.get<Map<String, dynamic>>('/api/auth/me');
    final me = Me.fromJson(res.data!);
    if (!me.isOwner) {
      await _signOutQuietly();
      throw const StaffAccountException();
    }
    state = SignedIn(me);
  }

  /// Re-reads the profile (after consent, linking at a clinic, …).
  Future<void> reloadMe() => _loadMe();

  /// Saves the session from a sign-in response, then loads the profile.
  Future<void> _startSession(Map<String, dynamic> session) async {
    final tokens = Tokens.fromSession(session);
    if (tokens == null) throw const FormatException('no tokens');
    final user = session['user'];
    final roles = user is Map ? (user['roles'] as List?) ?? const [] : const [];
    await _store.save(tokens);
    if (!roles.contains('OWNER')) {
      await _signOutQuietly();
      throw const StaffAccountException();
    }
    await _loadMe();
  }

  Future<void> login(String email, String password) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/auth/login',
      data: {'email': email.trim(), 'password': password},
    );
    await _startSession(res.data!);
  }

  /// A Google ID token for our server (account picker on the phone).
  Future<String> _googleIdToken() async {
    final res = await _dio.get<Map<String, dynamic>>('/api/auth/providers');
    final clientId = res.data?['google_client_id'];
    if (clientId is! String || clientId.isEmpty) {
      throw UserMessage((t) => t.googleNotConfigured);
    }
    final token = await ref.read(googleIdTokensProvider).fetch(clientId);
    if (token == null) throw const GoogleCancelled();
    return token;
  }

  /// Sign in with Google. Returns null once signed in, or a [GoogleSignup]
  /// when this Google account is new (any Google account may sign up).
  /// An existing account with the same e-mail is linked by the server.
  Future<GoogleSignup?> signInWithGoogle() async {
    final idToken = await _googleIdToken();
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/auth/google/token',
      data: {'id_token': idToken},
    );
    final data = res.data!;
    if (res.statusCode == 202) {
      return GoogleSignup(
        ticket: data['signup_ticket'] as String,
        email: data['email'] as String? ?? '',
        name: data['name'] as String? ?? '',
      );
    }
    await _startSession(data);
    return null;
  }

  /// Finishes a Google sign-up: creates the owner account and signs in.
  Future<void> completeGoogleSignup({
    required String ticket,
    required String fullName,
    required String phone,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/auth/google/complete',
      data: {
        'signup_ticket': ticket,
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'accept_privacy': true,
      },
    );
    await _startSession(res.data!);
  }

  /// Links a Google account to the signed-in account. The server accepts only
  /// a Google account with the same e-mail as this account.
  Future<void> linkGoogle() async {
    final idToken = await _googleIdToken();
    await _dio.post<Map<String, dynamic>>(
      '/api/auth/google/link',
      data: {'id_token': idToken},
    );
  }

  /// Sign-up step 1. Returns the code when the server shows it (development
  /// servers without e-mail delivery).
  Future<String?> sendRegisterOtp(String email) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/auth/register/send-otp',
      data: {'email': email.trim()},
    );
    return res.data?['dev_otp'] as String?;
  }

  /// Sign-up step 2 → verification token for step 3.
  Future<String> verifyRegisterOtp(String email, String otp) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/auth/register/verify-otp',
      data: {'email': email.trim(), 'otp': otp.trim()},
    );
    return res.data!['verification_token'] as String;
  }

  /// Sign-up step 3: creates the owner account and signs in.
  Future<void> register({
    required String verificationToken,
    required String fullName,
    required String phone,
    required String password,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/auth/register',
      data: {
        'verification_token': verificationToken,
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'password': password,
        'accept_privacy': true,
      },
    );
    await _startSession(res.data!);
  }

  Future<String?> sendResetOtp(String email) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/auth/forgot-password',
      data: {'email': email.trim()},
    );
    return res.data?['dev_otp'] as String?;
  }

  Future<String> verifyResetOtp(String email, String otp) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/auth/forgot-password/verify-otp',
      data: {'email': email.trim(), 'otp': otp.trim()},
    );
    return res.data!['reset_token'] as String;
  }

  /// Sets the new password and signs in (other devices are signed out).
  Future<void> resetPassword(String resetToken, String newPassword) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/auth/reset-password',
      data: {'reset_token': resetToken, 'new_password': newPassword},
    );
    await _startSession(res.data!);
  }

  /// Changes (or, for a Google-only account, sets) the password. The server
  /// signs out every device, this one included, and returns a fresh session.
  Future<void> changePassword({
    String? currentPassword,
    required String newPassword,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/api/auth/change-password',
      data: {'current_password': ?currentPassword, 'new_password': newPassword},
    );
    await _startSession(res.data!);
  }

  /// Accepts the current privacy notice (re-consent gate).
  Future<void> acceptPrivacy() async {
    await _dio.post<Map<String, dynamic>>(
      '/api/auth/consent',
      data: {'privacy': true},
    );
    await _loadMe();
  }

  /// Gives or withdraws consent to AI reading of slip photos.
  Future<void> setAiScanConsent(bool granted) async {
    await _dio.post<Map<String, dynamic>>(
      '/api/auth/consent',
      data: {'ai_scan': granted},
    );
    await _loadMe();
  }

  Future<void> logout() async {
    // while the session still works: this phone stops getting this account's pushes
    await ref.read(pushRegistrarProvider).unregister();
    await _signOutQuietly();
    state = const SignedOut();
  }

  /// Deletes this account for good (DELETE /api/auth/me). The server also
  /// drops this phone's push token and every session, so only the local
  /// tokens are left to forget.
  Future<void> deleteAccount() async {
    await _dio.delete<Map<String, dynamic>>(
      '/api/auth/me',
      data: {'confirm': true},
    );
    await _store.clear();
    state = const SignedOut(deleted: true);
  }

  /// Revokes the refresh token on the server (best effort) and forgets it here.
  Future<void> _signOutQuietly() async {
    final t = _store.current;
    if (t != null) {
      try {
        await _dio.post<void>(
          '/api/auth/logout',
          data: {'refresh_token': t.refresh},
        );
      } on DioException {
        // offline: the token still expires on its own
      }
    }
    await _store.clear();
  }

  /// Called by the HTTP client when the server refused the refresh token.
  void sessionExpired() {
    if (state is SignedIn) state = const SignedOut(expired: true);
  }
}

final authProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// The signed-in account's id, or null. Data providers watch it so they are
/// rebuilt for a new account and never show the previous account's data.
final currentUserIdProvider = Provider<int?>((ref) {
  final s = ref.watch(authProvider);
  return s is SignedIn ? s.me.userId : null;
});

/// The signed-in owner's profile. Screens behind sign-in read it; for the
/// frame between sign-out and the redirect to /login it is an empty profile.
final meProvider = Provider<Me>((ref) {
  final s = ref.watch(authProvider);
  if (s is SignedIn) return s.me;
  return const Me(
    userId: 0,
    email: '',
    fullName: '',
    roles: [],
    clinics: [],
    privacyOk: true,
    aiScanConsent: false,
  );
});
