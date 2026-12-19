import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/locale.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'profile_screen.dart';

/// The More tab: profile, shortcuts (notifications, referrals, bills), two
/// dropdowns (linked clinics; settings & privacy) and sign-out.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final me = ref.watch(meProvider);
    final unread = ref.watch(notificationsProvider).value?.unread ?? 0;
    final lang = ref.watch(localeProvider).languageCode;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: Text(
          t.navMore,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
      body: ListView(
        // room for the floating tab bar
        padding: const EdgeInsets.only(bottom: 110),
        children: [
          const _ProfileCard(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Shortcut(
                    icon: Icons.notifications_outlined,
                    label: t.notificationsTitle,
                    bg: AppColors.sky,
                    fg: AppColors.skyInk,
                    badge: unread,
                    onTap: () => context.push('/notifications'),
                  ),
                  const SizedBox(width: 10),
                  _Shortcut(
                    icon: Icons.qr_code_2,
                    label: t.referralsTitle,
                    bg: AppColors.lavender,
                    fg: AppColors.lavenderInk,
                    onTap: () => context.push('/referrals'),
                  ),
                  const SizedBox(width: 10),
                  _Shortcut(
                    icon: Icons.receipt_long_outlined,
                    label: t.billsTitle,
                    bg: AppColors.butter,
                    fg: AppColors.butterInk,
                    onTap: () => context.push('/bills'),
                  ),
                ],
              ),
            ),
          ),
          TileGroup(
            children: [
              _Dropdown(
                key: const ValueKey('drop-clinics'),
                icon: Icons.local_hospital_outlined,
                title: t.linkedClinicsTitle,
                trailing: me.clinics.isEmpty
                    ? null
                    : t.clinicsCount(me.clinics.length),
                children: [
                  if (me.clinics.isEmpty)
                    _DropItem(
                      icon: Icons.link_off,
                      label: t.noLinkedClinics,
                      sub: t.homeNoClinic,
                    )
                  else
                    for (final c in me.clinics)
                      _DropItem(
                        icon: Icons.local_hospital_outlined,
                        label: c.name,
                        sub: [
                          if (c.province != null) c.province!,
                          // clinic numbers usually start with "HN" already
                          if (c.hn != null)
                            c.hn!.toUpperCase().startsWith('HN')
                                ? c.hn!
                                : t.hnAt(c.hn!),
                        ].join(' · '),
                      ),
                ],
              ),
              _Dropdown(
                key: const ValueKey('drop-settings'),
                icon: Icons.settings_outlined,
                title: t.settingsPrivacyGroup,
                children: [
                  _DropItem(
                    icon: Icons.language,
                    label: t.settingsLanguage,
                    trailing: lang == 'en' ? t.languageEnglish : t.languageThai,
                    onTap: () => context.push('/settings'),
                  ),
                  _DropItem(
                    icon: Icons.notifications_active_outlined,
                    label: t.notifySettingsTitle,
                    onTap: () => context.push('/settings/notifications'),
                  ),
                  _DropItem(
                    icon: Icons.verified_user_outlined,
                    label: t.privacyCenter,
                    onTap: () => context.push('/settings/privacy'),
                  ),
                  _DropItem(
                    icon: Icons.lock_outline,
                    label: t.signInSecurity,
                    onTap: () => context.push('/settings/security'),
                  ),
                  _DropItem(
                    icon: Icons.info_outline,
                    label: t.aboutApp,
                    trailing: AppConfig.appVersion,
                    onTap: () => showAboutDialog(
                      context: context,
                      applicationName: t.appTitle,
                      applicationVersion: AppConfig.appVersion,
                    ),
                  ),
                  _DropItem(
                    icon: Icons.delete_outline,
                    label: t.deleteAccount,
                    color: AppColors.error,
                    onTap: () => context.push('/settings/delete-account'),
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Material(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () async {
                  if (await confirm(
                    context,
                    t.logoutConfirm,
                    ok: t.logout,
                    danger: true,
                  )) {
                    await ref.read(authProvider.notifier).logout();
                  }
                },
                child: SizedBox(
                  height: 52,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.logout,
                        size: 20,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        t.logout,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the three shortcut tiles under the profile.
class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
    this.badge = 0,
  });
  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
            child: Column(
              children: [
                Badge(
                  isLabelVisible: badge > 0,
                  label: Text('$badge'),
                  child: IconBadge(icon, size: 44, bg: bg, fg: fg),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A heading that opens and closes the list under it.
class _Dropdown extends StatefulWidget {
  const _Dropdown({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final String? trailing;
  final List<Widget> children;

  @override
  State<_Dropdown> createState() => _DropdownState();
}

class _DropdownState extends State<_Dropdown> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Semantics(
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _open ? AppColors.sageTint : AppColors.grey,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      widget.icon,
                      size: 22,
                      color: _open ? AppColors.sageDark : AppColors.ink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (widget.trailing != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        widget.trailing!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.keyboard_arrow_down,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(children: widget.children),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// A row inside a [_Dropdown].
class _DropItem extends StatelessWidget {
  const _DropItem({
    required this.icon,
    required this.label,
    this.sub,
    this.trailing,
    this.color,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final String? sub;
  final String? trailing;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 6, 16, 6),
          child: Row(
            children: [
              Icon(icon, size: 22, color: color ?? AppColors.sageDark),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(fontSize: 15, color: color)),
                    if (sub != null && sub!.isNotEmpty)
                      Text(
                        sub!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.muted,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null)
                Text(
                  trailing!,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The account at the top of the More tab: photo (the owner's own), name,
/// phone and e-mail. Tapping it opens the profile page.
class _ProfileCard extends ConsumerWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final me = ref.watch(meProvider);
    const sub = TextStyle(fontSize: 13, color: AppColors.muted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('profile-card'),
          onTap: () => context.push('/profile'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: Column(
              children: [
                Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const UserAvatar(radius: 32),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: AppColors.sage,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.photo_camera_outlined,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            me.fullName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (me.phone != null) Text(me.phone!, style: sub),
                          Text(
                            me.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: sub,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppColors.line),
                SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.profileOpen,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.sageDark,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: AppColors.sageDark,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
