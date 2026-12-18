import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'api_error.dart';
import 'theme.dart';

/// Shows loading / error (with retry) / data for an AsyncValue.
/// Keeps showing the previous data while it reloads.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.onRetry,
    required this.data,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) data;

  @override
  Widget build(BuildContext context) {
    final v = value;
    if (v.hasValue) return data(v.requireValue);
    if (v.hasError) return ErrorView(error: v.error!, onRetry: onRetry);
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: CircularProgressIndicator(),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IconBadge(
              Icons.cloud_off_outlined,
              size: 64,
              bg: AppColors.errorTint,
              fg: AppColors.error,
            ),
            const SizedBox(height: 16),
            Text(errorMessage(context, error), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: Text(t.retry)),
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.icon,
    required this.text,
    this.action,
  });
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconBadge(icon, size: 72),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: AppColors.muted),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 12, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// An icon on a soft rounded tile.
class IconBadge extends StatelessWidget {
  const IconBadge(
    this.icon, {
    super.key,
    this.size = 44,
    this.bg = AppColors.sageTint,
    this.fg = AppColors.sageDark,
  });
  final IconData icon;
  final double size;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: fg, size: size * 0.5),
    );
  }
}

/// A white rounded card that can be tapped.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.color = AppColors.card,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
    this.radius = 20,
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Padding(
      padding: margin,
      child: Material(
        color: color,
        borderRadius: r,
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// List tiles on one white rounded card, split by thin lines (settings style).
class TileGroup extends StatelessWidget {
  const TileGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final (i, c) in children.indexed) ...[
              if (i > 0) const Divider(indent: 16, endIndent: 16, height: 1),
              c,
            ],
          ],
        ),
      ),
    );
  }
}

/// A small pill label (status, place).
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color, this.bg});
  final String text;
  final Color? color;
  final Color? bg;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.sageDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg ?? c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w500),
      ),
    );
  }
}

/// A Tag coloured for an appointment / referral status.
class StatusTag extends StatelessWidget {
  const StatusTag(this.text, this.status, {super.key});
  final String text;
  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = statusColors(status);
    return Tag(text, color: fg, bg: bg);
  }
}

/// Background / text colours of a status pill.
(Color, Color) statusColors(String status) => switch (status) {
  'pending' => (AppColors.butter, AppColors.butterInk),
  'confirmed' ||
  'scheduled' ||
  'accepted' => (AppColors.sageTint, AppColors.sageDark),
  'checked_in' ||
  'completed' ||
  'done' => (AppColors.sageTint, AppColors.sageDark),
  'cancelled' ||
  'no_show' ||
  'missed' ||
  'rejected' ||
  'expired' => (AppColors.errorTint, AppColors.error),
  _ => (AppColors.grey, AppColors.muted),
};

Color statusColor(BuildContext context, String status) =>
    statusColors(status).$2;

/// Runs a write, shows the server's message on failure. Returns true on success.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action, {
  String? done,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
    return true;
  } catch (e) {
    if (context.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(context, e))));
    }
    return false;
  }
}

Future<bool> confirm(
  BuildContext context,
  String title, {
  String? body,
  String? ok,
  String? cancel,
  bool danger = false,
}) async {
  final t = AppLocalizations.of(context);
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(cancel ?? t.cancel),
        ),
        FilledButton(
          style: danger
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(c).colorScheme.error,
                )
              : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok ?? t.ok),
        ),
      ],
    ),
  );
  return r == true;
}

/// One line of a [confirmDanger] dialog: what happens, and whether it is
/// a loss (red ✕), safe (green ✓) or plain information.
enum PointKind { info, safe, loss }

/// Asks before an action that removes or separates data. The title names
/// what is affected; [points] spell out the consequences. Cancel is the
/// wide, easy button; the red one says exactly what it does.
Future<bool> confirmDanger(
  BuildContext context, {
  required IconData icon,
  required String title,
  required List<(PointKind, String)> points,
  required String ok,
}) async {
  final t = AppLocalizations.of(context);
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => Dialog(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBadge(
              icon,
              size: 48,
              bg: AppColors.errorTint,
              fg: AppColors.error,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            for (final (kind, text) in points)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2, right: 8),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: Icon(
                          switch (kind) {
                            PointKind.loss => Icons.close_rounded,
                            PointKind.safe => Icons.check_rounded,
                            PointKind.info => Icons.circle,
                          },
                          size: kind == PointKind.info ? 8 : 18,
                          color: switch (kind) {
                            PointKind.loss => AppColors.error,
                            PointKind.safe => AppColors.sage,
                            PointKind.info => AppColors.muted,
                          },
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        text,
                        style: const TextStyle(fontSize: 14, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () => Navigator.pop(c, true),
                child: Text(ok),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(t.cancel),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return r == true;
}

/// Pull-to-refresh that waits for [provider] to reload.
class RefreshList extends ConsumerWidget {
  const RefreshList({
    super.key,
    required this.provider,
    required this.children,
    this.padding,
  });
  final ProviderOrFamily provider;
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(provider),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: padding ?? const EdgeInsets.only(top: 8, bottom: 96),
        children: children,
      ),
    );
  }
}
