import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../auth/auth_widgets.dart';

/// AI reading of slip photos (consent) and the privacy notice.
class PrivacySettingsScreen extends ConsumerWidget {
  const PrivacySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final me = ref.watch(meProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t.privacyCenter)),
      body: ListView(
        padding: const EdgeInsets.only(top: 4, bottom: 32),
        children: [
          TileGroup(
            children: [
              SwitchListTile(
                key: const ValueKey('ai-scan'),
                secondary: const IconBadge(
                  Icons.document_scanner_outlined,
                  size: 40,
                ),
                title: Text(t.aiScanSetting),
                subtitle: Text(t.aiScanSettingSub),
                value: me.aiScanConsent,
                onChanged: (v) => runAction(
                  context,
                  () => ref.read(authProvider.notifier).setAiScanConsent(v),
                  done: t.saved,
                ),
              ),
              ListTile(
                leading: const IconBadge(Icons.shield_outlined, size: 40),
                title: Text(t.privacyNotice),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: openPrivacyNotice,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
