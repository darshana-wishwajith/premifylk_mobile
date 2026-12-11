import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/ui.dart';
import '../shell.dart';

/// CU-36 Notifications, grouped Today / Earlier.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final list = ref.watch(notificationsProvider);
    final read = ref.watch(readNotifsProvider);
    final hasUnread = list.any((n) => !read.contains(n.id));
    final now = DateTime.now();
    bool today(DateTime d) => d.toLocal().year == now.year && d.toLocal().month == now.month && d.toLocal().day == now.day;
    final groups = [('Today', list.where((n) => today(n.at)).toList()), ('Earlier', list.where((n) => !today(n.at)).toList())].where((g) => g.$2.isNotEmpty);

    (IconData, Tone) look(String kind) => switch (kind) {
      'verified' => (L.check, c.completed),
      'completed' => (L.package, c.completed),
      'renew' => (L.refreshCw, c.pending),
      'ticket' => (L.messageCircle, c.processing),
      'refunded' => (L.arrowLeft, c.refunded),
      'cancelled' => (L.x, c.cancelled),
      _ => (L.tag, c.verified),
    };

    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(
            height: 56,
            actions: [
              if (hasUnread) LinkBtn('Mark all read', onTap: () => ref.read(readNotifsProvider.notifier).markAll(list.map((n) => n.id))),
              const SizedBox(width: 8),
            ],
          ),
          Expanded(
            child: RefreshIndicator(
              color: c.primary,
              onRefresh: () async {
                ref.invalidate(myOrdersProvider);
                ref.invalidate(myTicketsProvider);
              },
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text('Notifications', style: T.headlineSm.copyWith(color: c.fg1)),
                  ),
                  if (list.isEmpty) const EmptyState(icon: L.bell, big: true, title: "You're all caught up", body: 'Order and renewal updates will appear here.'),
                  for (final (title, items) in groups) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(title.toUpperCase(), style: T.labelMd.copyWith(color: c.fg2, letterSpacing: .72)),
                    ),
                    for (final n in items)
                      Builder(
                        builder: (context) {
                          final unread = !read.contains(n.id);
                          final (icon, tone) = look(n.kind);
                          return Material(
                            color: unread ? c.primaryContainer : Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                ref.read(readNotifsProvider.notifier).markAll([n.id]);
                                if (n.orderId != null) {
                                  context.push('/order/${n.orderId}');
                                } else if (n.ticketId != null) {
                                  context.push('/ticket/${n.ticketId}');
                                } else if (n.productId != null) {
                                  context.push('/product/${n.productId}');
                                } else {
                                  context.push('/deals');
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Well(icon, size: 40, iconSize: 18, bg: tone.bg, fg: tone.fg),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Text(n.title, style: T.titleSm.copyWith(color: c.fg1)),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(shortStamp(n.at), style: T.labelSm.copyWith(color: c.fg3)),
                                            ],
                                          ),
                                          Text(n.body, style: T.bodyMd.copyWith(color: c.fg2)),
                                        ],
                                      ),
                                    ),
                                    if (unread)
                                      Semantics(
                                        label: 'Unread',
                                        child: Container(
                                          margin: const EdgeInsets.only(left: 12, top: 6),
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
