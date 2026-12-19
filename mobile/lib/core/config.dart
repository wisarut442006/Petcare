import 'package:flutter/foundation.dart';

/// Where the app sends API requests.
///
/// Override at run time: `flutter run --dart-define=API_BASE_URL=https://...`
/// Defaults:
///  - debug   → the developer's local `npm run dev:https` server (port 3100),
///              reached from the Android emulator through 10.0.2.2
///  - release → production on Vercel
class AppConfig {
  /// Shown under More → About the app. Keep in step with `version:` in pubspec.yaml.
  static const appVersion = '1.0.0';

  static const _fromEnv = String.fromEnvironment('API_BASE_URL');

  static const productionUrl = 'https://petcare-eta-plum.vercel.app';
  static const localEmulatorUrl = 'https://10.0.2.2:3100';

  /// Host of the local dev server as seen from the emulator. Its certificate is
  /// self-signed (Next.js --experimental-https), so debug builds accept it for
  /// this host only. See [ApiClient].
  static const localEmulatorHost = '10.0.2.2';

  static String get apiBaseUrl {
    if (_fromEnv.isNotEmpty) return _fromEnv;
    return kReleaseMode ? productionUrl : localEmulatorUrl;
  }
}
