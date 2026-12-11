import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'shop_common.dart';

/// CU-17 Categories.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final cats = ref.watch(categoriesProvider);
    final products = ref.watch(productsProvider).value ?? const <Product>[];
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(height: 56),
          Expanded(
            child: cats.when(
              loading: () => const Loading(),
              error: (e, _) => ErrorRetry(error: e, onRetry: () => ref.invalidate(categoriesProvider)),
              data: (list) => ListView(
                padding: EdgeInsets.zero,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Text('Categories', style: T.headlineSm.copyWith(color: c.fg1)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final w = (box.maxWidth - 12) / 2;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            for (final (i, cat) in list.indexed)
                              SizedBox(
                                width: w,
                                child: RiseIn(
                                  delay: Duration(milliseconds: 30 * i),
                                  child: PCard(
                                    onTap: () => context.push('/category/${Uri.encodeComponent(cat.name)}'),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Well(categoryIcon(cat.name), size: 40, iconSize: 20, bg: c.primaryContainer, fg: c.onPrimaryContainer, shape: BoxShape.rectangle, radius: R.md),
                                        const SizedBox(height: 12),
                                        Text(cat.name, style: T.titleSm.copyWith(color: c.fg1)),
                                        Builder(
                                          builder: (_) {
                                            final n = products.where((p) => p.category == cat.name).length;
                                            return Text('$n ${n == 1 ? 'product' : 'products'}', style: T.bodySm.copyWith(color: c.fg2));
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// CU-18 Category page (and its empty state).
class CategoryScreen extends ConsumerStatefulWidget {
  const CategoryScreen({super.key, required this.name});
  final String name;
  @override
  ConsumerState<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends ConsumerState<CategoryScreen> {
  SortBy _sort = SortBy.popular;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final products = ref.watch(productsProvider);
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];
    final cat = cats.firstWhere(
      (x) => x.name == widget.name,
      orElse: () => Category(id: widget.name, name: widget.name, slug: widget.name),
    );
    final items = sortProducts((products.value ?? const <Product>[]).where((p) => p.category == widget.name).toList(), _sort);
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(title: widget.name),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.xl)),
                  child: Row(
                    children: [
                      Well(categoryIcon(cat.name), size: 48, iconSize: 24, bg: c.primaryContainer, fg: c.onPrimaryContainer, shape: BoxShape.rectangle, radius: R.md),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(categoryBlurb(cat), style: T.bodyMd.copyWith(color: c.fg1)),
                            const SizedBox(height: 2),
                            Text('${items.length} ${items.length == 1 ? 'product' : 'products'}', style: T.labelMd.copyWith(color: c.fg2)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (products.isLoading && items.isEmpty)
                  const Loading()
                else if (items.isEmpty)
                  EmptyState(
                    icon: L.package,
                    title: 'New products coming soon',
                    body: "Tell us what you need and we'll source it.",
                    action: 'Request a product',
                    onAction: () => context.push('/request'),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: ChipRow(
                      children: [
                        for (final s in const [SortBy.popular, SortBy.priceLow, SortBy.newest]) PChip(s.label, selected: _sort == s, onTap: () => setState(() => _sort = s)),
                      ],
                    ),
                  ),
                  ProductGrid(products: items, onOpen: (p) => openProduct(context, p)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// CU-19 Deals & plans: countdown to Monday, best-value plans, bundles.
class DealsScreen extends ConsumerStatefulWidget {
  const DealsScreen({super.key});
  @override
  ConsumerState<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends ConsumerState<DealsScreen> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final products = ref.watch(productsProvider).value ?? const <Product>[];
    final deals = dealsFrom(products).take(6).toList();
    final left = dealEnd().difference(DateTime.now());
    final clock = [('Days', left.inDays), ('Hours', left.inHours % 24), ('Mins', left.inMinutes % 60)];
    Product? find(String q) => products.where((p) => p.name.toLowerCase().contains(q)).firstOrNull;
    final bundles =
        [
              ('Starter', ['spotify', 'canva'], false),
              ('Creator', ['chatgpt', 'canva', 'capcut'], true),
              ('Family', ['netflix', 'spotify', 'office'], false),
            ]
            .map((b) {
              final items = [for (final q in b.$2) find(q)].whereType<Product>().toList();
              return (b.$1, items, b.$3);
            })
            .where((b) => b.$2.length >= 2)
            .toList();

    return Scaffold(
      backgroundColor: c.bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            decoration: const BoxDecoration(gradient: Palette.brandGradient),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned(
                  right: -40,
                  top: -30,
                  child: Container(
                    width: 180,
                    height: 180,
                    decoration: const BoxDecoration(color: Color(0x33FFFFFF), shape: BoxShape.circle),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 4, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Transform.translate(
                        offset: const Offset(-12, 0),
                        child: IconBtn(L.arrowLeft, label: 'Back', color: Palette.neutral900, onTap: () => context.pop()),
                      ),
                      const SizedBox(height: 4),
                      Text('Weekend deals', style: T.headlineSm.copyWith(color: Palette.neutral900)),
                      Text('Best-value plans until Monday midnight.', style: T.bodyMd.copyWith(color: Palette.neutral900)),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          for (final (k, v) in clock) ...[
                            Container(
                              width: 64,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(color: const Color(0x80FFFFFF), borderRadius: BorderRadius.circular(R.md)),
                              child: Column(
                                children: [
                                  Text(
                                    v.toString().padLeft(2, '0'),
                                    style: const TextStyle(fontFamily: T.mono, fontWeight: FontWeight.w700, fontSize: 26, height: 32 / 26, color: Palette.neutral900),
                                  ),
                                  Text(k, style: T.labelSm.copyWith(color: Palette.neutral900)),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
            child: Text("Today's deals", style: T.titleMd.copyWith(color: c.fg1)),
          ),
          if (deals.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('No deals right now. Check back on the weekend.', style: T.bodyMd.copyWith(color: c.fg2)),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = (box.maxWidth - 12) / 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final d in deals)
                        SizedBox(
                          width: w,
                          child: Opacity(
                            opacity: d.product.inStock ? 1 : .6,
                            child: ProductCard(
                              product: d.product,
                              onTap: () => openProduct(context, d.product),
                              dealPill: d.product.inStock ? '${d.percent}% off' : 'Sold out',
                              dealPillTone: d.product.inStock ? Tone(Palette.neutral0, c.error) : const Tone(Palette.neutral0, Palette.neutral700),
                              price: rs(d.price),
                              oldPrice: rs(d.oldPrice),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          if (bundles.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 32, 16, 4),
              child: Text('Bundle plans', style: T.titleMd.copyWith(color: c.fg1)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text('Several tools in one order. We set them all up together.', style: T.bodyMd.copyWith(color: c.fg2)),
            ),
            for (final (name, items, popular) in bundles)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(R.xl),
                        border: Border.all(color: popular ? c.primary : c.border, width: popular ? 2 : 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Text(name, style: T.titleMd.copyWith(color: c.fg1)),
                              ),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: rs(items.fold<num>(0, (a, p) => a + p.minPrice)),
                                      style: const TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w700, fontSize: 20, height: 28 / 20).copyWith(color: c.fg1),
                                    ),
                                    TextSpan(
                                      text: ' total',
                                      style: T.bodySm.copyWith(color: c.fg2),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          for (final p in items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Icon(L.check, size: 16, color: c.success),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(p.name, style: T.bodyMd.copyWith(color: c.fg1)),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 4),
                          Btn(
                            'Choose plan',
                            kind: popular ? BtnKind.primary : BtnKind.outline,
                            height: 48,
                            glow: false,
                            onTap: () {
                              for (final p in items.where((p) => p.inStock)) {
                                ref.read(cartProvider.notifier).add(p, 0, 1);
                              }
                              snack(context, '$name plan added to cart', action: 'View cart', onAction: () => context.go('/cart'));
                            },
                          ),
                        ],
                      ),
                    ),
                    if (popular)
                      Positioned(
                        top: -12,
                        left: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(R.full)),
                          child: Text('Most popular', style: T.labelMd.copyWith(color: c.onPrimary)),
                        ),
                      ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// CU-23 Wishlist (saved on this device, like the website).
class WishlistScreen extends ConsumerWidget {
  const WishlistScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final ids = ref.watch(wishlistProvider);
    final all = ref.watch(productsProvider).value ?? const <Product>[];
    final items = [for (final id in ids) all.where((p) => p.id == id).firstOrNull].whereType<Product>().toList();
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(title: 'Wishlist (${items.length})'),
          Expanded(
            child: items.isEmpty
                ? SingleChildScrollView(
                    child: EmptyState(
                      icon: L.heart,
                      big: true,
                      title: 'Save products you love',
                      body: 'Tap the heart on any product to keep it here.',
                      action: 'Browse the shop',
                      onAction: () => context.go('/shop'),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final p = items[i];
                      return RiseIn(
                        child: PCard(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                onTap: () => openProduct(context, p),
                                child: ProductArt(product: p, size: 64, fontSize: 16),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Text(p.name, style: T.titleSm.copyWith(color: c.fg1)),
                                        ),
                                        Transform.translate(
                                          offset: const Offset(10, -10),
                                          child: IconBtn(
                                            Icons.favorite_rounded,
                                            label: 'Remove from wishlist',
                                            dimension: 40,
                                            size: 18,
                                            color: c.error,
                                            onTap: () {
                                              ref.read(wishlistProvider.notifier).set(p.id, false);
                                              snack(context, 'Removed from wishlist', action: 'Undo', onAction: () => ref.read(wishlistProvider.notifier).set(p.id, true));
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        Text(
                                          rs(p.minPrice),
                                          style: const TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w700, fontSize: 15, height: 20 / 15).copyWith(color: c.fg1),
                                        ),
                                        const SizedBox(width: 8),
                                        StockBadge(p.stock),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    p.inStock
                                        ? Btn(
                                            'Move to cart',
                                            kind: BtnKind.dark,
                                            icon: L.shoppingCart,
                                            height: 36,
                                            expand: false,
                                            padding: 14,
                                            radius: R.md,
                                            textStyle: T.labelMd,
                                            onTap: () {
                                              ref.read(cartProvider.notifier).add(p, 0, 1);
                                              ref.read(wishlistProvider.notifier).set(p.id, false);
                                              snack(context, 'Moved to cart', action: 'View cart', onAction: () => context.go('/cart'));
                                            },
                                          )
                                        : Btn(
                                            'Notify me',
                                            kind: BtnKind.outline,
                                            icon: L.bell,
                                            height: 36,
                                            expand: false,
                                            padding: 14,
                                            radius: R.md,
                                            textStyle: T.labelMd,
                                            onTap: () => snack(context, "We'll message you when it's back"),
                                          ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// CU-24 Request a product.
class RequestScreen extends ConsumerStatefulWidget {
  const RequestScreen({super.key, this.initial = ''});
  final String initial;
  @override
  ConsumerState<RequestScreen> createState() => _RequestScreenState();
}

class _RequestScreenState extends ConsumerState<RequestScreen> {
  late final _name = TextEditingController(text: widget.initial);
  final _plan = TextEditingController();
  final _notes = TextEditingController();
  late final _wa = TextEditingController(text: waPretty(ref.read(userProvider)?.whatsapp ?? ''));
  bool _err = false, _busy = false, _done = false;

  Future<void> _send() async {
    if (_name.text.trim().isEmpty) return setState(() => _err = true);
    setState(() => _busy = true);
    try {
      await ref.read(supportRepoProvider).requestProduct(user: ref.read(userProvider), name: _name.text, plan: _plan.text, notes: _notes.text, whatsapp: waE164(_wa.text));
    } on AppError {
      // No requests collection yet: hand the request to WhatsApp instead.
      final text = Uri.encodeComponent('Product request: ${_name.text.trim()}${_plan.text.trim().isEmpty ? '' : ' (${_plan.text.trim()})'}. ${_notes.text.trim()}');
      await launchUrl(Uri.parse('https://wa.me/${Env.whatsapp.replaceAll('+', '')}?text=$text'), mode: LaunchMode.externalApplication);
    }
    if (mounted) setState(() => (_busy = false, _done = true));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'Request a product'),
          if (_done)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Well(L.check, size: 96, iconSize: 48, bg: c.successContainer, fg: c.success),
                          const SizedBox(height: 20),
                          Text('Request sent', style: T.headlineSm.copyWith(color: c.fg1)),
                          const SizedBox(height: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 280),
                            child: Text(
                              "We'll message you on WhatsApp within 24 hours with a price for ${_name.text.trim()}.",
                              textAlign: TextAlign.center,
                              style: T.bodyMd.copyWith(color: c.fg2),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Btn('Back to shop', glow: false, onTap: () => context.go('/shop')),
                  ],
                ),
              ),
            )
          else ...[
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(R.xl)),
                    child: Row(
                      children: [
                        Icon(L.sparkles, size: 24, color: c.onPrimaryContainer),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text("Can't find it? We'll source it for you and message you with a price.", style: T.bodyMd.copyWith(color: c.onPrimaryContainer)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  PField(
                    label: 'Product name',
                    hint: 'e.g. Grammarly Premium',
                    controller: _name,
                    error: _err ? 'Tell us which product you need' : null,
                    onChanged: (_) => setState(() => _err = false),
                  ),
                  const SizedBox(height: 16),
                  PField(label: 'Preferred plan', labelTrailing: '(optional)', hint: 'e.g. 1 year, private account', controller: _plan),
                  const SizedBox(height: 16),
                  PField(label: 'Notes', labelTrailing: '(optional)', hint: 'Anything we should know', controller: _notes, maxLines: 3),
                  const SizedBox(height: 16),
                  PField(label: 'WhatsApp number', prefix: '+94', controller: _wa, keyboard: TextInputType.phone, helper: "We'll reply here within 24 hours."),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Btn('Send request', loading: _busy, glow: false, onTap: _send),
            ),
          ],
        ],
      ),
    );
  }
}
