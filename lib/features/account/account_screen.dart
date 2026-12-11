import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/ui.dart';
import 'orders_screen.dart';

/// Profile photo, or initials.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.user, required this.size, this.style});
  final AppUser? user;
  final double size;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final id = user?.avatarId;
    final fallback = Initials(initials(user?.name ?? 'Guest'), size: size, bg: c.primaryContainer, fg: c.onPrimaryContainer, style: style ?? T.titleLg);
    if (id == null || id.isEmpty || Env.productBucket.isEmpty) return fallback;
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: CachedNetworkImage(imageUrl: filePreviewUrl(Env.productBucket, id, width: 256), fit: BoxFit.cover, placeholder: (_, _) => fallback, errorWidget: (_, _, _) => fallback),
      ),
    );
  }
}

Future<void> confirmLogout(BuildContext context, WidgetRef ref) async {
  final ok = await showPDialog(context, icon: L.logOut, title: 'Log out of Premify LK?', body: 'Your cart will be kept on this device.', okLabel: 'Log out', danger: true);
  if (!ok) return;
  await ref.read(sessionProvider.notifier).signOut();
  if (context.mounted) context.go('/login');
}

/// Appearance: System / Light / Dark.
class ThemePicker extends ConsumerWidget {
  const ThemePicker({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Segmented<ThemeMode>(
    options: ThemeMode.values,
    value: ref.watch(themeModeProvider),
    height: 48,
    labels: const {ThemeMode.system: 'System', ThemeMode.light: 'Light', ThemeMode.dark: 'Dark'},
    icons: const {ThemeMode.system: L.monitor, ThemeMode.light: L.sun, ThemeMode.dark: L.moon},
    onChanged: (m) => ref.read(themeModeProvider.notifier).set(m),
  );
}

/// CU-31 Account.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final user = ref.watch(userProvider);
    final orders = ref.watch(myOrdersProvider).value ?? const <Order>[];
    final subs = ref.watch(subscriptionsProvider).value ?? const <Subscription>[];
    final active = subs.where((s) => !s.expired).toList();
    final wish = ref.watch(wishlistProvider).length;
    final unreadN = ref.watch(unreadNotifCountProvider);
    final unreadChat = ref.watch(unreadChatProvider);
    final spent = orders.where((o) => o.status != OrderStatus.cancelled && o.status != OrderStatus.refunded).fold<num>(0, (a, o) => a + o.amount);

    final menu = <(String, IconData, String, String)>[
      ('My orders', L.package, '/orders', user == null ? '' : '${orders.length}'),
      ('My subscriptions', L.refreshCw, '/subscriptions', user == null ? '' : '${active.length} active'),
      ('Wishlist', L.heart, '/wishlist', '$wish'),
      ('Notifications', L.bell, '/notifications', unreadN > 0 ? '$unreadN new' : ''),
      ('Support', L.lifeBuoy, '/support', ''),
      ('Chat', L.messageCircle, '/chats', unreadChat > 0 ? '$unreadChat new' : ''),
      ('Help centre', L.info, '/help', ''),
      ('Settings', L.settings2, '/settings', ''),
      ('About', L.sparkles, '/about', ''),
      ('Contact', L.phone, '/contact', ''),
      ('Legal', L.fileText, '/legal', ''),
    ];

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          ref.invalidate(myOrdersProvider);
          await ref.read(sessionProvider.notifier).refresh();
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Avatar(user: user, size: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.name ?? 'Guest', style: T.titleMd.copyWith(color: c.fg1)),
                        Text(
                          user?.email ?? 'Sign in to track orders',
                          overflow: TextOverflow.ellipsis,
                          style: T.bodySm.copyWith(color: c.fg2),
                        ),
                      ],
                    ),
                  ),
                  if (user != null)
                    Btn('Edit', kind: BtnKind.outline, height: 40, expand: false, padding: 14, radius: R.full, onTap: () => context.push('/settings'))
                  else
                    Btn('Sign in', height: 40, expand: false, padding: 14, radius: R.full, glow: false, onTap: () => context.push('/login')),
                ],
              ),
            ),
            if (user != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final (i, (icon, k, v)) in [(L.wallet, 'Total spent', rs(spent)), (L.zap, 'Active subs', '${active.length}'), (L.package, 'Orders', '${orders.length}')].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(R.lg),
                            border: Border.all(color: c.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(icon, size: 18, color: c.fg2),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  v,
                                  style: const TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w700, fontSize: 16, height: 22 / 16).copyWith(color: c.fg1),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(k, style: T.labelSm.copyWith(color: c.fg2)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (active.isNotEmpty)
                PCard(
                  margin: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Transform.translate(
                        offset: const Offset(0, -8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('Active subscriptions', style: T.titleSm.copyWith(color: c.fg1)),
                            ),
                            LinkBtn('See all', height: 40, onTap: () => context.push('/subscriptions')),
                          ],
                        ),
                      ),
                      for (final s in active.take(3)) ...[
                        Row(
                          children: [
                            OrderItemArt(item: s.item, size: 32, fontSize: 10, radius: R.sm),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(s.item.productName, style: T.labelLg.copyWith(color: c.fg1)),
                            ),
                            Text('${s.daysLeft} days left', style: T.labelMd.copyWith(color: s.endingSoon ? c.pending.fg : c.fg2)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(minHeight: 6, value: s.daysLeft / s.totalDays, color: s.endingSoon ? c.primary : c.success, backgroundColor: c.surface3),
                        ),
                        if (s.endingSoon) ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Btn(
                              'Renew now',
                              height: 32,
                              expand: false,
                              padding: 12,
                              radius: R.full,
                              glow: false,
                              textStyle: T.labelMd,
                              onTap: () => context.push('/product/${s.item.productId}'),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                      ],
                    ],
                  ),
                ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Appearance', style: T.titleSm.copyWith(color: c.fg1)),
                  const SizedBox(height: 8),
                  const ThemePicker(),
                ],
              ),
            ),
            PCard(
              margin: const EdgeInsets.fromLTRB(16, 24, 16, 0),
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, (label, icon, route, badge)) in menu.indexed)
                    MenuRow(icon: icon, label: label, badge: badge, first: i == 0, onTap: () => route == '/orders' ? context.go(route) : context.push(route)),
                ],
              ),
            ),
            if (user != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Btn('Log out', kind: BtnKind.dangerText, icon: L.logOut, height: 48, onTap: () => confirmLogout(context, ref)),
              )
            else
              const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
