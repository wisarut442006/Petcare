import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/locale.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';

/// App language (Thai / English). Open from the login screen too.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final code = ref.watch(localeProvider).languageCode;

    Widget choice(String value, String label) {
      final on = code == value;
      return Expanded(
        child: Semantics(
          selected: on,
          inMutuallyExclusiveGroup: true,
          child: Material(
            color: on ? AppColors.sageTint : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
            child: InkWell(
              key: ValueKey('lang-$value'),
              borderRadius: BorderRadius.circular(15),
              onTap: () => ref.read(localeProvider.notifier).setLanguage(value),
              child: SizedBox(
                height: 48,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (on) ...[
                      const Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: AppColors.sageDark,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                        color: on ? AppColors.sageDark : AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(t.settingsLanguage)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Material(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                children: [
                  choice('th', t.languageThai),
                  const SizedBox(width: 6),
                  choice('en', t.languageEnglish),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
