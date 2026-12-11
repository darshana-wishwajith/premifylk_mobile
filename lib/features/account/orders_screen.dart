import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import '../shop/shop_screen.dart';

/// What the customer should know about each status.
String statusHint(Order o) => switch (o.status) {
  OrderStatus.pending => "We're checking your payment slip. This usually takes under 30 minutes.",
  OrderStatus.verified => "Payment received. We're preparing your subscription.",
  OrderStatus.processing => 'Activating your subscription now.',
  OrderStatus.completed => 'Details sent to your email and WhatsApp.',
  OrderStatus.cancelled => 'This order was cancelled.',
  OrderStatus.refunded => o.refundedAmount > 0 ? '${rs(o.refundedAmount)} refunded to your bank account.' : 'This order was refunded to your bank account.',
};

/// Art for an order line: the live product if we still sell it.
class OrderItemArt extends ConsumerWidget {
  const OrderItemArt({super.key, required this.item, required this.size, this.fontSize = 14, this.radius = R.md});
  final OrderItem item;
  final double size, fontSize, radius;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p =
        ref.watch(productByIdProvider(item.productId)) ??
        Product(
          id: item.productId.isEmpty ? item.name : item.productId,
          name: item.productName,
          category: '',
          price: item.price,
          stock: 0,
          images: const [],
          plans: [Plan(id: 'x', name: item.planName, price: item.price)],
          createdAt: DateTime.now(),
        );
    return ProductArt(product: p, size: size, fontSize: fontSize, radius: radius);
  }
}

/// Guest view for tabs that need an account.
class SignInPrompt extends StatelessWidget {
  const SignInPrompt({super.key, required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title, body;
  @override
  Widget build(BuildContext context) => EmptyState(icon: icon, big: true, title: title, body: body, action: 'Sign in', onAction: () => context.push('/login'));
}

/// CU-32 My orders.
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});
  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  final _q = TextEditingController();
  String _f = 'All';
  static const _groups = {
    'In progress': [OrderStatus.pending, OrderStatus.verified, OrderStatus.processing],
    'Completed': [OrderStatus.completed],
    'Cancelled & refunded': [OrderStatus.cancelled, OrderStatus.refunded],
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final user = ref.watch(userProvider);
    final orders = ref.watch(myOrdersProvider);
    final q = _q.text.trim().toLowerCase();
    final list = (orders.value ?? const <Order>[])
        .where((o) => (_f == 'All' || _groups[_f]!.contains(o.status)) && (q.isEmpty || '${o.number} ${o.items.map((i) => i.name).join(' ')}'.toLowerCase().contains(q.replaceAll('#', ''))))
        .toList();
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          ref.invalidate(myOrdersProvider);
          try {
            await ref.read(myOrdersProvider.future);
          } catch (_) {}
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Text('My orders', style: T.headlineSm.copyWith(color: c.fg1)),
            ),
            if (user == null)
              const SignInPrompt(icon: L.package, title: 'Track your orders here', body: 'Sign in to see your orders, slips and delivery status.')
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SearchPill(controller: _q, hint: 'Order # or product', onChanged: (_) => setState(() {})),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
                child: ChipRow(
                  children: [
                    for (final f in ['All', ..._groups.keys]) PChip(f, selected: _f == f, onTap: () => setState(() => _f = f)),
                  ],
                ),
              ),
              if (orders.isLoading && !orders.hasValue)
                const Loading()
              else if (orders.hasError && !orders.hasValue)
                ErrorRetry(error: orders.error!, onRetry: () => ref.invalidate(myOrdersProvider))
              else if (list.isEmpty)
                EmptyState(
                  icon: L.package,
                  title: (orders.value ?? const []).isEmpty ? 'No orders yet' : 'No orders here',
                  body: (orders.value ?? const []).isEmpty ? 'Your orders will appear here after checkout.' : 'Try another filter, or browse the shop.',
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
                  action: (orders.value ?? const []).isEmpty ? 'Browse the shop' : null,
                  onAction: () => context.go('/shop'),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: Column(
                    children: [
                      for (final o in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: RiseIn(child: OrderCard(order: o)),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order});
  final Order order;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final o = order;
    final first = o.items.isEmpty ? null : o.items.first;
    return PCard(
      onTap: () => context.push('/order/${o.id}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('#${o.number}', style: T.monoMd.copyWith(color: c.fg1)),
              ),
              Text(dayMonthYear(o.createdAt), style: T.bodySm.copyWith(color: c.fg3)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (first != null) OrderItemArt(item: first, size: 48) else Well(L.package, size: 48, shape: BoxShape.rectangle, radius: R.md),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${first?.productName ?? 'Order'}${o.items.length > 1 ? ' + ${o.items.length - 1} more' : ''}', style: T.titleSm.copyWith(color: c.fg1)),
                    Text('${o.qty} ${o.qty == 1 ? 'item' : 'items'} · ${rs(o.amount)}', style: T.bodySm.copyWith(color: c.fg2)),
                  ],
                ),
              ),
              Icon(L.chevronRight, size: 18, color: c.fg3),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusBadge(o.status),
                const SizedBox(height: 6),
                Text(statusHint(o), style: T.bodySm.copyWith(color: c.fg2)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
