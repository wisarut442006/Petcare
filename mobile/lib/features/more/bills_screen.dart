import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/open_file.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Bills from every linked clinic: totals paid / unpaid, then each bill.
class BillsScreen extends ConsumerStatefulWidget {
  const BillsScreen({super.key});

  @override
  ConsumerState<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends ConsumerState<BillsScreen> {
  int? _clinic; // null = every clinic

  @override
  Widget build(BuildContext context) {
    final f = Fmt(context);
    final t = f.t;
    final portal = ref.watch(portalProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.billsTitle)),
      body: AsyncView(
        value: portal,
        onRetry: () => ref.invalidate(portalProvider),
        data: (p) {
          final all = p.invoices;
          if (all.isEmpty) {
            return EmptyView(
              icon: Icons.receipt_long_outlined,
              text: t.billsEmpty,
            );
          }
          final clinics = {for (final i in all) i.clinicId: i.clinicName};
          final shown = all
              .where((i) => _clinic == null || i.clinicId == _clinic)
              .toList();
          final paid = shown.where((i) => i.paid).toList();
          final open = shown.where((i) => !i.paid).toList();
          double sum(List<Invoice> l) => l.fold(0, (s, i) => s + i.total);

          return RefreshList(
            provider: portalProvider,
            children: [
              if (clinics.length > 1)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      for (final (id, name) in [
                        (null, t.billsAllClinics),
                        ...clinics.entries.map((e) => (e.key, e.value)),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(name),
                            selected: _clinic == id,
                            onSelected: (_) => setState(() => _clinic = id),
                          ),
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: _Total(
                        label: t.billsOpen,
                        amount: f.baht(sum(open)),
                        count: t.billsCount(open.length),
                        bg: AppColors.butter,
                        fg: AppColors.butterInk,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Total(
                        label: t.billsPaid,
                        amount: f.baht(sum(paid)),
                        count: t.billsCount(paid.length),
                        bg: AppColors.sageTint,
                        fg: AppColors.sageDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              for (final i in shown)
                AppCard(
                  onTap: () => downloadAndOpen(
                    context,
                    ref,
                    path: '/api/invoices/${i.id}/pdf',
                    fileName: '${i.number}.pdf',
                    options: clinicOptions(i.clinicId),
                  ),
                  child: Row(
                    children: [
                      const IconBadge(Icons.receipt_long_outlined),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              i.number,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              f.date(i.date),
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.muted,
                              ),
                            ),
                            Text(
                              i.clinicName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            f.baht(i.total),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Tooltip(
                                message: t.billPdf,
                                child: const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  size: 18,
                                  color: AppColors.sage,
                                ),
                              ),
                              const SizedBox(width: 6),
                              i.paid
                                  ? Tag(t.billsPaid)
                                  : Tag(
                                      t.billsOpen,
                                      color: AppColors.butterInk,
                                      bg: AppColors.butter,
                                    ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(
                  t.billsLimitNote,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({
    required this.label,
    required this.amount,
    required this.count,
    required this.bg,
    required this.fg,
  });
  final String label;
  final String amount;
  final String count;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: fg, fontSize: 13)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: TextStyle(
                color: fg,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(count, style: TextStyle(color: fg, fontSize: 12)),
        ],
      ),
    );
  }
}
