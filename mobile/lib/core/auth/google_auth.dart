import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

/// Native Google Sign-In, reduced to what the server needs: a Google ID token
/// issued to the web client ID ([serverClientId], from GET /api/auth/providers).
/// Behind a provider so tests can replace it.
abstract class GoogleIdTokens {
  /// The ID token, or null when the person closed the account picker.
  Future<String?> fetch(String serverClientId);
}

class PluginGoogleIdTokens implements GoogleIdTokens {
  Future<void>? _init;

  @override
  Future<String?> fetch(String serverClientId) async {
    final g = GoogleSignIn.instance;
    // initialize must run once per app run
    await (_init ??= g.initialize(serverClientId: serverClientId));
    try {
      final account = await g.authenticate();
      final token = account.authentication.idToken;
      // our server keeps the session; forget the choice so the picker shows next time
      await g.signOut();
      return token;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
  }
}

final googleIdTokensProvider = Provider<GoogleIdTokens>(
  (ref) => PluginGoogleIdTokens(),
);

/// The person closed the Google account picker: nothing to show.
class GoogleCancelled implements Exception {
  const GoogleCancelled();
}

/// A new person signed in with Google: the app asks for name and phone, then
/// finishes the sign-up with [ticket] (valid for a short time).
class GoogleSignup {
  const GoogleSignup({
    required this.ticket,
    required this.email,
    required this.name,
  });
  final String ticket;
  final String email;
  final String name;
}

/// Google's four-colour "G".
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/google_g.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

/// White outlined "Continue with Google" button.
class GoogleButton extends StatelessWidget {
  const GoogleButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });
  final String label;
  final VoidCallback onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      key: const Key('google-sign-in'),
      onPressed: busy ? null : onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1F1F1F),
        side: const BorderSide(color: Color(0xFFDADCE0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy)
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            const GoogleLogo(),
          const SizedBox(width: 12),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}
