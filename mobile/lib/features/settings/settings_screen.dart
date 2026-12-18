import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../core/config.dart';
import '../../core/locale.dart';
import '../../l10n/app_localizations.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider);
    final status = ref.watch(serverStatusProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t.settingsTitle)),
      body: ListView(
        children: [
          _SectionHeader(t.settingsLanguage),
          RadioGroup<String>(
            groupValue: locale.languageCode,
            onChanged: (code) {
              if (code != null) {
                ref.read(localeProvider.notifier).setLanguage(code);
              }
            },
            child: Column(
              children: [
                RadioListTile<String>(value: 'th', title: Text(t.languageThai)),
                RadioListTile<String>(
                  value: 'en',
                  title: Text(t.languageEnglish),
                ),
              ],
            ),
          ),
          const Divider(),
          _SectionHeader(t.serverSection),
          ListTile(
            leading: status.when(
              data: (ok) => Icon(
                ok ? Icons.check_circle : Icons.error_outline,
                color: ok
                    ? AppColors.sage
                    : Theme.of(context).colorScheme.error,
              ),
              loading: () => const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              error: (_, _) => const Icon(Icons.error_outline),
            ),
            title: Text(
              status.when(
                data: (ok) => ok ? t.serverOnline : t.serverOffline,
                loading: () => t.serverChecking,
                error: (_, _) => t.serverOffline,
              ),
            ),
            subtitle: Text(AppConfig.apiBaseUrl),
            trailing: TextButton(
              onPressed: () => ref.invalidate(serverStatusProvider),
              child: Text(t.retry),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}
