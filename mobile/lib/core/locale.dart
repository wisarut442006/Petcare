import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loaded once in main() and injected with an override.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('override in main()'),
);

const supportedLanguageCodes = ['th', 'en'];
const _prefsKey = 'language';

/// The app language chosen in Settings. Thai by default.
class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() {
    final saved = ref.read(sharedPreferencesProvider).getString(_prefsKey);
    return Locale(supportedLanguageCodes.contains(saved) ? saved! : 'th');
  }

  /// False until a language is saved: the first launch asks for one.
  bool get chosen =>
      ref.read(sharedPreferencesProvider).getString(_prefsKey) != null;

  Future<void> setLanguage(String code) async {
    if (!supportedLanguageCodes.contains(code)) return;
    state = Locale(code);
    await ref.read(sharedPreferencesProvider).setString(_prefsKey, code);
  }
}

final localeProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);
