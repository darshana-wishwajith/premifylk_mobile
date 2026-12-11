import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';
import '../data/backend.dart';
import '../data/models.dart';
import 'app_state.dart';

final productsProvider = FutureProvider<List<Product>>((ref) => ref.watch(catalogRepoProvider).products());

final productByIdProvider = Provider.family<Product?, String>((ref, id) {
  final list = ref.watch(productsProvider).value;
  if (list == null) return null;
  for (final p in list) {
    if (p.id == id) return p;
  }
  return null;
});

/// Single product, falling back to a direct fetch when it isn't in the list.
final productProvider = FutureProvider.family<Product, String>((ref, id) async {
  final fromList = ref.watch(productByIdProvider(id));
  if (fromList != null) return fromList;
  return ref.watch(catalogRepoProvider).product(id);
});

final categoriesProvider = FutureProvider<List<Category>>((ref) async {
  try {
    final c = await ref.watch(catalogRepoProvider).categories();
    if (c.isNotEmpty) return c;
  } catch (_) {}
  // Fall back to the categories products actually use.
  final products = await ref.watch(productsProvider.future);
  final names = {
    for (final p in products)
      if (p.category.isNotEmpty) p.category,
  }.toList()..sort();
  return [for (final n in names) Category(id: n, name: n, slug: n.toLowerCase())];
});

final faqsProvider = FutureProvider<List<Faq>>((ref) async {
  try {
    final f = await ref.watch(catalogRepoProvider).faqs();
    if (f.isNotEmpty) return f;
  } catch (_) {}
  return defaultFaqs;
});

final reviewsProvider = FutureProvider.family<List<Review>, String>((ref, productId) async {
  try {
    return await ref.watch(catalogRepoProvider).reviews(productId);
  } catch (_) {
    return const [];
  }
});

final myOrdersProvider = FutureProvider<List<Order>>((ref) async {
  final u = ref.watch(userProvider);
  if (u == null) return const [];
  return ref.watch(orderRepoProvider).myOrders(u.email);
});

final orderProvider = FutureProvider.family<Order, String>((ref, id) async {
  final list = ref.watch(myOrdersProvider).value;
  if (list != null) {
    for (final o in list) {
      if (o.id == id) return o;
    }
  }
  return ref.watch(orderRepoProvider).order(id);
});

/// Subscriptions come from completed orders that staff gave start/end dates.
final subscriptionsProvider = Provider<AsyncValue<List<Subscription>>>((ref) {
  return ref
      .watch(myOrdersProvider)
      .whenData(
        (orders) => [
          for (final o in orders)
            if (o.status == OrderStatus.completed && o.subscriptionStart != null && o.subscriptionEnd != null)
              for (final i in o.items) Subscription(orderId: o.id, item: i, start: o.subscriptionStart!, end: o.subscriptionEnd!),
        ]..sort((a, b) => a.daysLeft.compareTo(b.daysLeft)),
      );
});

final myTicketsProvider = FutureProvider<List<Ticket>>((ref) async {
  final u = ref.watch(userProvider);
  if (u == null) return const [];
  return ref.watch(supportRepoProvider).myTickets(u.email);
});

final ticketProvider = FutureProvider.family<Ticket, String>((ref, id) => ref.watch(supportRepoProvider).ticket(id));

final chatMessagesProvider = FutureProvider<List<ChatMessage>>((ref) async {
  final u = ref.watch(userProvider);
  if (u == null) return const [];
  return ref.watch(chatRepoProvider).involving(u.id);
});

/// Other party for the customer's support chat: whoever last wrote to them,
/// else the configured support agent.
final supportPartnerProvider = Provider<String?>((ref) {
  final u = ref.watch(userProvider);
  final msgs = ref.watch(chatMessagesProvider).value ?? const [];
  for (final m in msgs.reversed) {
    final other = m.senderId == u?.id ? m.receiverId : m.senderId;
    if (other.isNotEmpty) return other;
  }
  return Env.supportAgentId.isEmpty ? null : Env.supportAgentId;
});

final unreadChatProvider = Provider<int>((ref) {
  final u = ref.watch(userProvider);
  final msgs = ref.watch(chatMessagesProvider).value ?? const [];
  return msgs.where((m) => m.receiverId == u?.id && !m.isRead).length;
});

/// In-app notifications are derived from the customer's own data until push
/// notifications (FCM) have a backend store.
class AppNotification {
  AppNotification({required this.id, required this.kind, required this.title, required this.body, required this.at, this.orderId, this.productId, this.ticketId});
  final String id, kind, title, body;
  final DateTime at;
  final String? orderId, productId, ticketId;
}

final notificationsProvider = Provider<List<AppNotification>>((ref) {
  final orders = ref.watch(myOrdersProvider).value ?? const [];
  final subs = ref.watch(subscriptionsProvider).value ?? const [];
  final tickets = ref.watch(myTicketsProvider).value ?? const [];
  final out = <AppNotification>[];
  for (final o in orders.take(20)) {
    final first = o.items.isEmpty ? 'Your order' : o.items.first.productName;
    switch (o.status) {
      case OrderStatus.verified:
        out.add(
          AppNotification(
            id: 'o-${o.id}-v',
            kind: 'verified',
            title: 'Payment verified',
            body: 'Order #${o.number} is being prepared. $first arrives within 30 minutes.',
            at: o.when(OrderStatus.verified) ?? o.createdAt,
            orderId: o.id,
          ),
        );
      case OrderStatus.completed:
        out.add(
          AppNotification(
            id: 'o-${o.id}-c',
            kind: 'completed',
            title: 'Order completed',
            body: '$first details were sent to your email.',
            at: o.when(OrderStatus.completed) ?? o.createdAt,
            orderId: o.id,
          ),
        );
      case OrderStatus.refunded:
        out.add(
          AppNotification(
            id: 'o-${o.id}-r',
            kind: 'refunded',
            title: 'Refund sent',
            body: 'We refunded order #${o.number} to your bank account.',
            at: o.when(OrderStatus.refunded) ?? o.createdAt,
            orderId: o.id,
          ),
        );
      case OrderStatus.cancelled:
        out.add(
          AppNotification(id: 'o-${o.id}-x', kind: 'cancelled', title: 'Order cancelled', body: 'Order #${o.number} was cancelled.', at: o.when(OrderStatus.cancelled) ?? o.createdAt, orderId: o.id),
        );
      default:
        break;
    }
  }
  for (final s in subs.where((s) => s.endingSoon)) {
    out.add(
      AppNotification(
        id: 's-${s.orderId}-${s.item.productId}',
        kind: 'renew',
        title: '${s.item.productName} ends in ${s.daysLeft} days',
        body: 'Renew now to keep your account and settings.',
        at: s.end.subtract(const Duration(days: 7)),
        productId: s.item.productId,
      ),
    );
  }
  for (final t in tickets) {
    final staff = t.replies.where((r) => !r.fromCustomer).toList();
    if (staff.isNotEmpty) {
      out.add(
        AppNotification(id: 't-${t.id}-${staff.length}', kind: 'ticket', title: 'New reply on your ticket', body: '${staff.last.author} replied to "${t.subject}".', at: staff.last.at, ticketId: t.id),
      );
    }
  }
  out.sort((a, b) => b.at.compareTo(a.at));
  return out;
});

final unreadNotifCountProvider = Provider<int>((ref) {
  final read = ref.watch(readNotifsProvider);
  return ref.watch(notificationsProvider).where((n) => !read.contains(n.id)).length;
});

/// Shown when the FAQ collection is empty or unreachable.
final defaultFaqs = [
  Faq('How do I receive my subscription?', 'We send the login or activation link to your email and WhatsApp, usually within 30 minutes of verifying your payment.', 'Delivery'),
  Faq('Is paying by bank transfer safe?', 'Yes. You pay our registered business account and upload the slip. Your slip is stored privately — only our staff can see it.', 'Payments'),
  Faq('What if my account stops working?', "Message us on WhatsApp. We'll replace it or refund the unused days of your plan.", 'Refunds'),
  Faq('How long does delivery take?', 'Most orders are delivered within 30 minutes of payment verification, between 8am and 10pm.', 'Orders'),
  Faq('Can I change or cancel my order?', 'Yes, before your payment is verified. Open the order and message us from Support.', 'Orders'),
  Faq('Which banks can I transfer from?', 'Any Sri Lankan bank. Use online banking, the ATM or a branch deposit, then upload the slip.', 'Payments'),
  Faq('My slip was rejected. What now?', 'Usually the amount or date is not readable. Upload a clearer photo from the order page.', 'Payments'),
  Faq('Where do I receive my login?', 'We send it to your account email and your WhatsApp number at the same time.', 'Delivery'),
  Faq('When do I get a refund?', 'If we cannot deliver or replace a subscription, we refund the unused days within 3 working days.', 'Refunds'),
  Faq('How do I change my WhatsApp number?', 'Go to Account, then Settings, edit WhatsApp and tap Save.', 'Account'),
  Faq('Can I use one account on two phones?', 'Yes. Sign in with the same email on any device.', 'Account'),
];
