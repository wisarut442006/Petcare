import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'theme.dart';

/// Day and month on a small tile, the left side of every history row.
class DateBlock extends StatelessWidget {
  const DateBlock(this.date, {super.key, this.strong = false});
  final DateTime? date;

  /// Filled: the newest entry or the next appointment.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final d = date;
    final fg = strong ? Colors.white : AppColors.ink;
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: strong ? AppColors.sage : AppColors.grey,
        borderRadius: BorderRadius.circular(14),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              d == null ? '-' : '${d.day}',
              style: TextStyle(
                fontSize: 18,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
            if (d != null)
              Text(
                Fmt(context).monthShort(d),
                style: TextStyle(fontSize: 12, height: 1.3, color: fg),
              ),
          ],
        ),
      ),
    );
  }
}

/// One line of a history: date tile, title, subtitle.
class HistoryRow extends StatelessWidget {
  const HistoryRow({
    super.key,
    required this.date,
    required this.title,
    this.subtitle = '',
    this.strong = false,
    this.extra,
    this.trailing,
    this.onTap,
  });
  final DateTime? date;
  final String title;
  final String subtitle;
  final bool strong;
  final Widget? extra;

  /// Defaults to a chevron when the row can be tapped.
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 70),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
          child: Row(
            children: [
              DateBlock(date, strong: strong),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                    if (extra != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: extra,
                      ),
                  ],
                ),
              ),
              if (trailing != null)
                trailing!
              else if (onTap != null)
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// A heading and its rows on one white card.
class HistoryGroup extends StatelessWidget {
  const HistoryGroup({super.key, this.title, this.note, required this.rows});
  final String? title;

  /// Small text at the right end of the heading.
  final String? note;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) HistoryHeading(title!, note: note),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Material(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, r) in rows.indexed) ...[
                  if (i > 0)
                    const Divider(indent: 78, endIndent: 16, height: 1),
                  r,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class HistoryHeading extends StatelessWidget {
  const HistoryHeading(this.title, {super.key, this.note});
  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              note ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Splits a list that is already sorted into runs with the same heading.
List<(String, List<T>)> groupRuns<T>(
  Iterable<T> items,
  String Function(T) heading,
) {
  final out = <(String, List<T>)>[];
  for (final x in items) {
    final h = heading(x);
    if (out.isEmpty || out.last.$1 != h) out.add((h, <T>[]));
    out.last.$2.add(x);
  }
  return out;
}
