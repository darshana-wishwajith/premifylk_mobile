import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/staff_backend.dart';
import '../../state/app_state.dart';

const lowStockAt = 3;

final isAdminProvider = Provider<bool>((ref) => ref.watch(userProvider)?.role == UserRole.admin);

final staffOrdersProvider = FutureProvider<List<Order>>((ref) => ref.watch(staffRepoProvider).orders());
final staffProductsProvider = FutureProvider<List<Product>>((ref) => ref.watch(staffRepoProvider).products());
final staffCustomersProvider = FutureProvider<List<Customer>>((ref) => ref.watch(staffRepoProvider).customers());
final staffManagersProvider = FutureProvider<List<Manager>>((ref) => ref.watch(staffRepoProvider).managers());
final staffTicketsProvider = FutureProvider<List<Ticket>>((ref) => ref.watch(staffRepoProvider).tickets());
final staffFaqsProvider = FutureProvider<List<Faq>>((ref) => ref.watch(staffRepoProvider).faqs());
final staffSubscribersProvider = FutureProvider<List<Subscriber>>((ref) => ref.watch(staffRepoProvider).subscribers());
final staffUsersProvider = FutureProvider<List<StaffUserRow>>((ref) async {
  final r = await ref.watch(staffRepoProvider).api('list-users');
  return [for (final u in (r['users'] as List? ?? const [])) StaffUserRow.fromJson(u as Map)];
});

final staffChatProvider = FutureProvider<List<ChatMessage>>((ref) async {
  final u = ref.watch(userProvider);
  if (u == null) return const [];
  return ref.watch(chatRepoProvider).involving(u.id);
});

final staffOrderProvider = Provider.family<Order?, String>((ref, id) {
  for (final o in ref.watch(staffOrdersProvider).value ?? const <Order>[]) {
    if (o.id == id) return o;
  }
  return null;
});

/// Keeps staff lists fresh: Appwrite Realtime events refresh the matching list.
final staffLiveProvider = Provider<void>((ref) {
  if (!Env.isConfigured) return;
  final rt = ref.watch(realtimeProvider);
  final base = 'databases.${Env.databaseId}.collections';
  final sub = rt.subscribe([
    '$base.${Env.ordersCollection}.documents',
    '$base.${Env.ticketsCollection}.documents',
    '$base.${Env.chatCollection}.documents',
    '$base.${Env.productsCollection}.documents',
  ]);
  Timer? debounce;
  final pending = <String>{};
  final s = sub.stream.listen((e) {
    for (final c in e.channels) {
      if (c.contains('.${Env.ordersCollection}.')) pending.add('o');
      if (c.contains('.${Env.ticketsCollection}.')) pending.add('t');
      if (c.contains('.${Env.chatCollection}.')) pending.add('c');
      if (c.contains('.${Env.productsCollection}.')) pending.add('p');
    }
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 600), () {
      if (pending.remove('o')) ref.invalidate(staffOrdersProvider);
      if (pending.remove('t')) ref.invalidate(staffTicketsProvider);
      if (pending.remove('c')) ref.invalidate(staffChatProvider);
      if (pending.remove('p')) ref.invalidate(staffProductsProvider);
    });
  });
  ref.onDispose(() {
    debounce?.cancel();
    s.cancel();
    sub.close();
  });
});

bool isToDo(Order o) => const [OrderStatus.pending, OrderStatus.verified, OrderStatus.processing].contains(o.status);
bool needsSlipCheck(Order o) => o.status == OrderStatus.pending && o.paymentSlipId != null;

final pendingCountProvider = Provider<int>((ref) => (ref.watch(staffOrdersProvider).value ?? const []).where(isToDo).length);

final lowStockProductsProvider = Provider<List<Product>>((ref) {
  final list = (ref.watch(staffProductsProvider).value ?? const <Product>[]).where((p) => p.stock <= lowStockAt).toList()..sort((a, b) => a.stock.compareTo(b.stock));
  return list;
});

final staffUnreadChatProvider = Provider<int>((ref) {
  final me = ref.watch(userProvider)?.id;
  return (ref.watch(staffChatProvider).value ?? const <ChatMessage>[]).where((m) => m.receiverId == me && !m.isRead).length;
});

/// A conversation in the staff chat inbox.
class Conversation {
  Conversation({required this.otherId, required this.name, required this.last, required this.unread, this.email = ''});
  final String otherId, name, email;
  final ChatMessage last;
  final int unread;
}

final conversationsProvider = Provider<List<Conversation>>((ref) {
  final me = ref.watch(userProvider)?.id;
  final msgs = ref.watch(staffChatProvider).value ?? const <ChatMessage>[];
  final customers = ref.watch(staffCustomersProvider).value ?? const <Customer>[];
  final byUser = {
    for (final c in customers)
      if (c.userId.isNotEmpty) c.userId: c,
  };
  final map = <String, List<ChatMessage>>{};
  for (final m in msgs) {
    final other = m.senderId == me ? m.receiverId : m.senderId;
    map.putIfAbsent(other, () => []).add(m);
  }
  final out = [
    for (final e in map.entries)
      Conversation(
        otherId: e.key,
        name: byUser[e.key]?.name ?? 'Customer ${e.key.substring(0, e.key.length.clamp(0, 4)).toUpperCase()}',
        email: byUser[e.key]?.email ?? '',
        last: e.value.reduce((a, b) => a.sentAt.isAfter(b.sentAt) ? a : b),
        unread: e.value.where((m) => m.receiverId == me && !m.isRead).length,
      ),
  ]..sort((a, b) => b.last.sentAt.compareTo(a.last.sentAt));
  return out;
});

final openTicketsCountProvider = Provider<int>((ref) => (ref.watch(staffTicketsProvider).value ?? const <Ticket>[]).where((t) => t.status != TicketStatus.closed).length);

/// Staff notifications, built from live data until push (FCM) has a store.
class StaffNotif {
  StaffNotif({required this.id, required this.kind, required this.title, required this.sub, required this.at, this.route});
  final String id, kind, title, sub;
  final DateTime at;
  final String? route;
}

final staffNotificationsProvider = Provider<List<StaffNotif>>((ref) {
  final admin = ref.watch(isAdminProvider);
  final orders = ref.watch(staffOrdersProvider).value ?? const <Order>[];
  final low = ref.watch(lowStockProductsProvider);
  final tickets = ref.watch(staffTicketsProvider).value ?? const <Ticket>[];
  final convs = ref.watch(conversationsProvider);
  final out = <StaffNotif>[];
  for (final o in orders.where(isToDo).take(30)) {
    if (o.paymentSlipId != null && o.status == OrderStatus.pending) {
      out.add(
        StaffNotif(
          id: 'slip-${o.id}',
          kind: 'slip',
          title: 'Slip uploaded · #${o.number}',
          sub: '${o.customerName}${admin ? ' · Rs. ${o.amount.round()}' : ''}',
          at: o.createdAt,
          route: '/staff/order/${o.id}',
        ),
      );
    } else {
      out.add(
        StaffNotif(
          id: 'order-${o.id}',
          kind: 'order',
          title: 'New order #${o.number}${admin ? ' – Rs. ${o.amount.round()}' : ''}',
          sub: o.customerName,
          at: o.createdAt,
          route: '/staff/order/${o.id}',
        ),
      );
    }
  }
  for (final p in low) {
    out.add(
      StaffNotif(
        id: 'stock-${p.id}-${p.stock}',
        kind: 'stock',
        title: p.stock == 0 ? '${p.name} is out of stock' : 'Low stock · ${p.name}',
        sub: p.stock == 0 ? 'Restock to keep selling' : '${p.stock} left',
        at: p.updatedAt ?? DateTime.now(),
        route: '/staff/inventory',
      ),
    );
  }
  for (final t in tickets.where((t) => t.awaitingStaff)) {
    out.add(
      StaffNotif(id: 'ticket-${t.id}-${t.replies.length}', kind: 'ticket', title: 'New ticket · ${t.subject}', sub: t.customerName, at: t.updatedAt ?? t.createdAt, route: '/staff/ticket/${t.id}'),
    );
  }
  for (final c in convs.where((c) => c.unread > 0)) {
    out.add(StaffNotif(id: 'chat-${c.last.id}', kind: 'chat', title: 'New message from ${c.name}', sub: c.last.content, at: c.last.sentAt, route: '/staff/chat/${c.otherId}'));
  }
  out.sort((a, b) => b.at.compareTo(a.at));
  return out;
});

final staffUnreadNotifProvider = Provider<int>((ref) {
  final read = ref.watch(readNotifsProvider);
  return ref.watch(staffNotificationsProvider).where((n) => !read.contains(n.id)).length;
});

/// Notification switches (AD-43 / MG-26), saved on the device.
class NotifPrefsNotifier extends Notifier<Map<String, bool>> {
  static const keys = ['orders', 'slips', 'stock', 'tickets', 'chat'];
  @override
  Map<String, bool> build() => {for (final k in keys) k: ref.read(prefsProvider).getBool('notif.$k') ?? true};
  void set(String k, bool v) {
    state = {...state, k: v};
    ref.read(prefsProvider).setBool('notif.$k', v);
  }
}

final notifPrefsProvider = NotifierProvider<NotifPrefsNotifier, Map<String, bool>>(NotifPrefsNotifier.new);

/// Date range applied to the orders list (AD-10 / MG-11).
class DateRangeNotifier extends Notifier<(DateTime, DateTime)?> {
  @override
  (DateTime, DateTime)? build() => null;
  void set((DateTime, DateTime)? r) => state = r;
}

final orderRangeProvider = NotifierProvider<DateRangeNotifier, (DateTime, DateTime)?>(DateRangeNotifier.new);

/// Search text handed from the dashboard to the orders list.
class OrderQueryNotifier extends Notifier<String> {
  @override
  String build() => '';
  void set(String q) => state = q;
}

final orderQueryProvider = NotifierProvider<OrderQueryNotifier, String>(OrderQueryNotifier.new);
