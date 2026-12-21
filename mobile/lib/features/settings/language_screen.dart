import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/locale.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';

/// App language (Thai / English), from More › Settings & privacy. The first
/// launch asks with [showLanguageSheet].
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

/// First launch: a sheet that asks for the app language. Picking one switches
/// the app at once (this sheet too); closing it in any way keeps the current
/// one, so it is asked only once.
Future<void> showLanguageSheet(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    // as tall as its content; scrolls on a short screen
    isScrollControlled: true,
    backgroundColor: AppColors.card,
    builder: (_) => const _LanguageSheet(),
  );
  final locale = container.read(localeProvider);
  await container
      .read(localeProvider.notifier)
      .setLanguage(locale.languageCode);
}

class _LanguageSheet extends ConsumerWidget {
  const _LanguageSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final code = ref.watch(localeProvider).languageCode;

    Widget option(String value, String label, String sub) {
      final on = code == value;
      return Semantics(
        selected: on,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: on ? AppColors.sageTint : AppColors.bg,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            key: ValueKey('first-lang-$value'),
            borderRadius: BorderRadius.circular(18),
            onTap: () => ref.read(localeProvider.notifier).setLanguage(value),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                            color: on ? AppColors.sageDark : AppColors.ink,
                          ),
                        ),
                        Text(
                          sub,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (on)
                    const Icon(Icons.check_rounded, color: AppColors.sageDark),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t.languagePickTitle,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            option('th', 'ภาษาไทย', t.languageThaiSub),
            const SizedBox(height: 10),
            option('en', 'English', t.languageEnglishSub),
            const SizedBox(height: 12),
            Text(
              t.languageLaterNote,
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('first-lang-ok'),
              onPressed: () => Navigator.pop(context),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(t.ok),
            ),
          ],
        ),
      ),
    );
  }
}
