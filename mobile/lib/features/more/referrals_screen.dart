import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';

/// Referrals the owner issued and ones clinics issued for them.
class ReferralsScreen extends ConsumerWidget {
  const ReferralsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final list = ref.watch(referralsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.referralsTitle)),
      body: AsyncView(
        value: list,
        onRetry: () => ref.invalidate(referralsProvider),
        data: (items) => items.isEmpty
            ? EmptyView(icon: Icons.qr_code_2, text: t.referralsEmpty)
            : RefreshList(
                provider: referralsProvider,
                children: [
                  for (final r in items)
                    ListTile(
                      onTap: () => context.push('/referral', extra: r),
                      leading: Text(
                        speciesEmoji(r.species),
                        style: const TextStyle(fontSize: 28),
                      ),
                      title: Text('${r.petName} · ${r.code}'),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [
                              if (r.sourceClinic != null)
                                t.referralFrom(r.sourceClinic!),
                              if (r.claimedClinic != null)
                                t.referralTo(r.claimedClinic!),
                            ].join(' → '),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            children: [
                              Tag(
                                f.referralStatus(
                                  r.status,
                                  claimed: r.claimedClinic != null,
                                ),
                                color: statusColor(context, r.status),
                              ),
                              Tag(
                                r.issuedVia == 'owner' ? t.byOwner : t.byClinic,
                                color: Theme.of(context).colorScheme.outline,
                              ),
                            ],
                          ),
                        ],
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.qr_code),
                    ),
                ],
              ),
      ),
    );
  }
}

/// The code and QR to show at the receiving clinic.
class ReferralQrScreen extends StatelessWidget {
  const ReferralQrScreen({super.key, required this.referral});
  final Referral referral;

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    final r = referral;
    final usable = r.status == 'pending' && r.claimedClinic == null;
    return Scaffold(
      appBar: AppBar(title: Text(r.petName)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (r.sourceClinic != null)
            Text(t.referralFrom(r.sourceClinic!), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Center(
            child: Tag(
              f.referralStatus(r.status, claimed: r.claimedClinic != null),
              color: statusColor(context, r.status),
            ),
          ),
          const SizedBox(height: 16),
          if (r.verifyUrl.isNotEmpty)
            Center(
              child: Opacity(
                opacity: usable ? 1 : 0.3,
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(12),
                  child: QrImageView(data: r.verifyUrl, size: 240),
                ),
              ),
            ),
          const SizedBox(height: 16),
          if (usable) Text(t.referralShow, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text(
            t.referralCode,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: r.code));
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(t.referralCopied)));
            },
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    r.code,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      letterSpacing: 4,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.copy, size: 20),
                ],
              ),
            ),
          ),
          if (r.expiresAt != null)
            Text(
              t.referralExpires(f.date(r.expiresAt)),
              textAlign: TextAlign.center,
            ),
          if (r.claimedClinic != null) ...[
            const SizedBox(height: 8),
            Text(t.referralTo(r.claimedClinic!), textAlign: TextAlign.center),
          ],
          if (r.rejectReason != null) ...[
            const SizedBox(height: 8),
            Text(
              t.referralRejectReason(r.rejectReason!),
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    );
  }
}
