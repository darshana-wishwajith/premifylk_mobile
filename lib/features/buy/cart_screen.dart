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
import '../shop/product_screens.dart';

/// A cart line resolved against live product data.
class ResolvedLine {
  ResolvedLine(this.index, this.line, this.product);
  final int index;
  final CartLine line;
  final Product? product;
  Plan? get plan => product?.planAt(line.planIndex);
  bool get unavailable => product == null || !product!.inStock;
  int get qty => product == null ? line.qty : line.qty.clamp(1, product!.stock < 1 ? 1 : product!.stock);
  num get total => (plan?.price ?? 0) * qty;
  OrderItem toItem() =>
      OrderItem(productId: product!.id, name: product!.plans.length > 1 || plan!.name != 'Standard' ? '${product!.name} - ${plan!.name}' : product!.name, price: plan!.price, qty: qty);
}

final resolvedCartProvider = Provider<List<ResolvedLine>>((ref) {
  final cart = ref.watch(cartProvider);
  final products = ref.watch(productsProvider).value;
  return [for (final (i, l) in cart.indexed) ResolvedLine(i, l, products?.where((p) => p.id == l.productId).firstOrNull)];
});

/// CU-25 Cart.
class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final loading = ref.watch(productsProvider).isLoading;
    final lines = ref.watch(resolvedCartProvider);
    final ok = lines.where((l) => !l.unavailable).toList();
    final qty = ok.fold<int>(0, (a, l) => a + l.qty);
    final total = ok.fold<num>(0, (a, l) => a + l.total);
    final issues = lines.where((l) => l.unavailable || (l.product != null && l.line.qty > l.product!.stock)).length;

    void remove(ResolvedLine l) {
      final removed = ref.read(cartProvider.notifier).removeAt(l.index);
      snack(context, 'Removed ${l.product?.name ?? 'item'}', action: 'Undo', onAction: () => ref.read(cartProvider.notifier).insert(l.index, removed), bottom: 92);
    }

    void checkout() {
      if (ref.read(userProvider) == null) {
        showSignInSheet(context);
      } else {
        context.push('/checkout');
      }
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Text(lines.isEmpty ? 'Cart' : 'Cart ($qty)', style: T.headlineSm.copyWith(color: c.fg1)),
            ),
            if (lines.isEmpty)
              EmptyState(
                icon: L.shoppingCart,
                big: true,
                title: 'Your cart is empty',
                body: 'Find a subscription and it will show up here.',
                action: 'Browse the shop',
                onAction: () => context.go('/shop'),
              )
            else if (loading && lines.every((l) => l.product == null))
              const Loading()
            else ...[
              if (issues > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: AlertBanner(
                    issues == 1 ? 'One item changed since you added it. Check it below.' : '$issues items changed since you added them. Check them below.',
                    kind: BannerKind.pending,
                    icon: L.circleAlert,
                  ),
                ),
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: RiseIn(
                    child: _CartLineCard(line: l, onRemove: () => remove(l)),
                  ),
                ),
              PCard(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Order summary', style: T.titleSm.copyWith(color: c.fg1)),
                    const SizedBox(height: 10),
                    _kv(context, 'Subtotal ($qty items)', rs(total)),
                    const SizedBox(height: 10),
                    _kv(context, 'Delivery', 'Instant · Free', valueColor: c.success),
                    const SizedBox(height: 10),
                    Divider(color: c.border),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text('Total', style: T.titleSm.copyWith(color: c.fg1)),
                        ),
                        Text(rs(total), style: T.price.copyWith(color: c.fg1)),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(L.shieldCheck, size: 18, color: c.success),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text("You'll pay by bank transfer and upload your slip at checkout. Nothing is charged automatically.", style: T.bodySm.copyWith(color: c.fg2)),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: lines.isEmpty
          ? null
          : Container(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.border)),
                boxShadow: Shadows.stickyBar,
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total', style: T.bodySm.copyWith(color: c.fg2)),
                      Text(rs(total), style: T.price.copyWith(color: c.fg1)),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Btn('Checkout', trailing: L.arrowRight, height: 48, textStyle: T.cta, onTap: ok.isEmpty ? null : checkout),
                  ),
                ],
              ),
            ),
    );
  }
}

Widget _kv(BuildContext context, String k, String v, {Color? valueColor}) {
  final c = context.c;
  return Row(
    children: [
      Expanded(
        child: Text(k, style: T.bodyMd.copyWith(color: c.fg2)),
      ),
      Text(v, style: T.bodyMd.copyWith(color: valueColor ?? c.fg1)),
    ],
  );
}

class _CartLineCard extends ConsumerWidget {
  const _CartLineCard({required this.line, required this.onRemove});
  final ResolvedLine line;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final p = line.product;
    final atMax = p != null && p.inStock && line.qty >= p.stock;
    return PCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (p != null)
            GestureDetector(
              onTap: () => context.push('/product/${p.id}'),
              child: Opacity(
                opacity: line.unavailable ? .5 : 1,
                child: ProductArt(product: p, size: 64, fontSize: 18),
              ),
            )
          else
            Well(L.package, size: 64, shape: BoxShape.rectangle, radius: R.md),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(p?.name ?? 'Unavailable product', style: T.titleSm.copyWith(color: c.fg1)),
                    ),
                    Transform.translate(
                      offset: const Offset(10, -10),
                      child: IconBtn(L.trash2, label: 'Remove ${p?.name ?? 'item'}', dimension: 40, size: 18, color: c.fg2, onTap: onRemove),
                    ),
                  ],
                ),
                if (line.unavailable) ...[
                  Text(p == null ? 'This product was removed from the shop.' : 'Out of stock right now. Remove it to check out.', style: T.bodySm.copyWith(color: c.error)),
                ] else ...[
                  Text('${line.plan!.name} · ${rs(line.plan!.price)} each', style: T.bodySm.copyWith(color: c.fg2)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      QtyStepper(qty: line.qty, max: p!.stock, height: 36, radius: R.md, onChanged: (q) => ref.read(cartProvider.notifier).setQty(line.index, q), onBelowMin: onRemove),
                      const Spacer(),
                      Text(rs(line.total), style: T.priceMd.copyWith(color: c.fg1)),
                    ],
                  ),
                  if (atMax || line.line.qty > p.stock)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Only ${p.stock} available', style: T.bodySm.copyWith(color: c.pending.fg)),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// CU-26 Sign in to check out (guest).
Future<void> showSignInSheet(BuildContext context) {
  return showPSheet(
    context,
    builder: (ctx) {
      final c = ctx.c;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Well(L.logIn, size: 64, iconSize: 28, bg: c.primaryContainer, fg: c.onPrimaryContainer),
            ),
            const SizedBox(height: 12),
            Text(
              'Sign in to check out',
              textAlign: TextAlign.center,
              style: T.titleLg.copyWith(color: c.fg1),
            ),
            const SizedBox(height: 8),
            Text(
              'Your cart is saved. We need an account to send your order details.',
              textAlign: TextAlign.center,
              style: T.bodyMd.copyWith(color: c.fg2),
            ),
            const SizedBox(height: 20),
            Btn(
              'Log in',
              glow: false,
              onTap: () {
                Navigator.pop(ctx);
                context.push('/login?next=/cart');
              },
            ),
            const SizedBox(height: 8),
            Btn(
              'Create account',
              kind: BtnKind.outline,
              onTap: () {
                Navigator.pop(ctx);
                context.push('/signup?next=/cart');
              },
            ),
          ],
        ),
      );
    },
  );
}
