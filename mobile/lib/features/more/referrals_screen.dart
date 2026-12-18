import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/format.dart';
import '../../core/open_file.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';
import '../../core/theme.dart';
import '../pets/pet_avatar.dart';
import '../pets/shared_files.dart';
import '../pets/visit_screen.dart';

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
                    AppCard(
                      onTap: () => context.push('/referral', extra: r),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PetAvatar(r.petName, radius: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r.petName} · ${r.code}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  [
                                    if (r.sourceClinic != null)
                                      t.referralFrom(r.sourceClinic!),
                                    if (r.claimedClinic != null)
                                      t.referralTo(r.claimedClinic!),
                                  ].join(' → '),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.muted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    StatusTag(
                                      f.referralStatus(
                                        r.status,
                                        claimed: r.claimedClinic != null,
                                      ),
                                      r.status,
                                    ),
                                    Tag(
                                      r.issuedVia == 'owner'
                                          ? t.byOwner
                                          : t.byClinic,
                                      color: AppColors.muted,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.qr_code_rounded,
                            color: AppColors.muted,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// The code and QR to show at the receiving clinic.
class ReferralQrScreen extends ConsumerWidget {
  const ReferralQrScreen({super.key, required this.referral});
  final Referral referral;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            child: StatusTag(
              f.referralStatus(r.status, claimed: r.claimedClinic != null),
              r.status,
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
          const SizedBox(height: 20),
          OutlinedButton.icon(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: Text(t.referralPdf),
            onPressed: () => downloadAndOpen(
              context,
              ref,
              path: '/api/referrals/${r.id}/pdf',
              fileName: 'referral-${r.code}.pdf',
            ),
          ),
          const SizedBox(height: 28),
          _SentRecords(r.id),
        ],
      ),
    );
  }
}

/// The records frozen into the referral when it was issued: what the next
/// clinic receives.
class _SentRecords extends ConsumerWidget {
  const _SentRecords(this.id);
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final detail = ref.watch(referralDetailProvider(id));
    return detail.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(referralDetailProvider(id)),
      ),
      data: (d) {
        final snap = d['snapshot'];
        if (snap is! Map) return const SizedBox.shrink();
        final clinic = (snap['source_clinic'] as Map?)?['name'] as String?;
        List<Json> list(String k) => [
          for (final x in (snap[k] as List? ?? const []))
            if (x is Map) Json.from(x),
        ];
        final visits = list('visits');
        final vaccines = list('vaccinations');
        final files = list('files');
        final petName = (snap['pet'] as Map?)?['name'] as String? ?? '';
        final text = Theme.of(context).textTheme;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.referralSent, style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
              t.referralSentSummary(
                visits.length,
                vaccines.length,
                files.length,
              ),
              style: text.bodySmall?.copyWith(color: AppColors.muted),
            ),
            Text(
              t.referralSentNote,
              style: text.bodySmall?.copyWith(color: AppColors.muted),
            ),
            if (visits.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(t.tabVisits, style: text.titleSmall),
              const SizedBox(height: 6),
              for (final v in visits)
                _VisitCard(
                  VisitDetail(v, clinicName: clinic ?? '', petName: petName),
                ),
            ],
            if (vaccines.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(t.tabVaccines, style: text.titleSmall),
              const SizedBox(height: 6),
              AppCard(
                margin: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final v in vaccines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.vaccines_outlined,
                              size: 20,
                              color: AppColors.sageDark,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${v['vaccine_name'] ?? ''}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    f.date(_day(v['vaccinated_at'])),
                                    style: text.bodySmall?.copyWith(
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (files.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(t.tabFiles, style: text.titleSmall),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [for (final file in files) _FileTile(id, file)],
              ),
            ],
          ],
        );
      },
    );
  }
}

DateTime? _day(Object? v) => v is String ? DateTime.tryParse(v) : null;

class _VisitCard extends StatelessWidget {
  const _VisitCard(this.visit);
  final VisitDetail visit;

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final title =
        visit.field('diagnosis') ??
        visit.field('chief_complaint') ??
        f.t.tabVisits;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: EdgeInsets.zero,
        margin: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            title: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f.date(visit.date)),
                if (visit.doctorName != null)
                  Text(
                    '${f.t.doctor} ${visit.doctorName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
            childrenPadding: const EdgeInsets.only(bottom: 12),
            children: [VisitDetails(visit)],
          ),
        ),
      ),
    );
  }
}

/// One image or result in the referral; tap to view or open it.
class _FileTile extends ConsumerWidget {
  const _FileTile(this.referralId, this.file);
  final int referralId;
  final Json file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final n = file['n'];
    final mime = '${file['mime'] ?? ''}';
    final isImage = mime.startsWith('image/');
    final hasThumb = file['has_thumb'] == true;
    final base = '/api/referrals/$referralId/files/$n';
    final title =
        (file['label'] ?? file['caption']) as String? ??
        f.fileCategory('${file['category'] ?? ''}');
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        if (isImage) {
          openImageViewer(
            context,
            url: base,
            title: title,
            caption: file['caption'] as String?,
          );
        } else {
          downloadAndOpen(
            context,
            ref,
            path: base,
            fileName: '$title${fileExtension(mime, title)}',
          );
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: (isImage || hasThumb)
            ? AuthImage(hasThumb ? '$base?variant=thumb' : base)
            : const ThumbIcon(Icons.description_outlined),
      ),
    );
  }
}
