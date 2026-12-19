import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/push.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../pets/pet_avatar.dart';

/// The status dot on the banner's avatar: what kind of news it is.
({Color color, IconData icon}) pushStatus(String kind) => switch (kind) {
  final k when k.endsWith('cancelled') || k.endsWith('rejected') => (
    color: const Color(0xFFE5484D),
    icon: Icons.close_rounded,
  ),
  final k
      when k.endsWith('confirmed') ||
          k.endsWith('rescheduled') ||
          k.endsWith('created') =>
    (color: const Color(0xFF1F9D63), icon: Icons.check_rounded),
  final k when k.startsWith('vaccine') => (
    color: const Color(0xFFD97706),
    icon: Icons.vaccines_rounded,
  ),
  final k when k.startsWith('referral') => (
    color: const Color(0xFF7C5CD6),
    icon: Icons.qr_code_2_rounded,
  ),
  final k when k.endsWith('reminder') => (
    color: AppColors.sage,
    icon: Icons.schedule_rounded,
  ),
  _ => (color: AppColors.sage, icon: Icons.notifications_rounded),
};

/// A notification that arrives while the app is open: a white capsule that
/// slides down from the top (design N5a). Tap it or "View" to open, swipe it
/// up to dismiss; it leaves by itself after a few seconds.
class PushBanner extends StatefulWidget {
  const PushBanner({
    super.key,
    required this.message,
    required this.onOpen,
    required this.onClose,
    this.stay = const Duration(seconds: 6),
  });

  final PushMessage message;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final Duration stay;

  @override
  State<PushBanner> createState() => _PushBannerState();
}

class _PushBannerState extends State<PushBanner>
    with SingleTickerProviderStateMixin {
  late final _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  )..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.stay, _leave);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _slide.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    _timer?.cancel();
    if (!mounted) return;
    await _slide.reverse();
    if (mounted) widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final m = widget.message;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final top = MediaQuery.paddingOf(context).top + 8;
    final position = Tween(
      begin: const Offset(0, -1.4),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slide, curve: Curves.easeOutCubic));

    final capsule = Container(
      key: const Key('push-banner'),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0x0A1B2433)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x291B2433),
            blurRadius: 36,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Row(
            children: [
              _Avatar(m),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: Text(
                            m.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                              height: 1.35,
                            ),
                          ),
                        ),
                        Text(
                          ' · ${t.pushJustNow}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                    if ((m.body ?? m.clinic) != null)
                      Text(
                        m.body ?? m.clinic!,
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
              TextButton(
                onPressed: widget.onOpen,
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.sageTint,
                  foregroundColor: AppColors.sageDark,
                  minimumSize: const Size(56, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(t.pushView),
              ),
            ],
          ),
          // swipe-up handle
          Positioned(
            left: 0,
            right: 0,
            bottom: -10,
            child: Center(
              child: Container(
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final banner = Semantics(
      liveRegion: true,
      container: true,
      child: Dismissible(
        key: ObjectKey(m),
        direction: DismissDirection.up,
        onDismissed: (_) => widget.onClose(),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: widget.onOpen,
            child: capsule,
          ),
        ),
      ),
    );

    return Positioned(
      left: 12,
      right: 12,
      top: top,
      child: reduce
          ? banner
          : SlideTransition(position: position, child: banner),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.m);
  final PushMessage m;

  @override
  Widget build(BuildContext context) {
    final s = pushStatus(m.kind);
    if (m.pet == null) {
      return Container(
        width: 48,
        height: 48,
        decoration: const BoxDecoration(
          color: AppColors.sageTint,
          shape: BoxShape.circle,
        ),
        child: Icon(s.icon, color: s.color, size: 24),
      );
    }
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PetAvatar(m.pet!, radius: 24),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: s.color,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.card, width: 3),
              ),
              child: Icon(s.icon, size: 12, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
