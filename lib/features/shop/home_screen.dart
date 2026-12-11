import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import 'shop_common.dart';

/// CU-13 Home.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _hero = PageController(viewportFraction: 1);
  int _heroI = 0;
  final _nl = TextEditingController();
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(productsProvider);
    ref.invalidate(categoriesProvider);
    ref.invalidate(faqsProvider);
    try {
      await ref.read(productsProvider.future);
    } catch (_) {}
  }

  Future<void> _subscribe() async {
    if (!isEmail(_nl.text)) return snack(context, 'Enter a valid email to subscribe');
    try {
      await ref.read(supportRepoProvider).subscribe(_nl.text);
      _nl.clear();
      if (mounted) snack(context, "You're subscribed. Watch your inbox for deals.");
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final user = ref.watch(userProvider);
    final products = ref.watch(productsProvider);
    final cats = ref.watch(categoriesProvider).value ?? const [];
    final faqs = ref.watch(faqsProvider).value ?? const [];
    final unread = ref.watch(unreadNotifCountProvider);
    final offline = products.hasError && products.error is AppError && (products.error as AppError).message.contains('offline');
    final list = products.value ?? const <Product>[];
    final newest = list.where((p) => p.isNew).take(8).toList();
    final trending = sortProducts(list, SortBy.popular).take(8).toList();
    final heroes = (trending.isNotEmpty ? trending : list).take(3).toList();
    final left = dealEnd().difference(DateTime.now());

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: c.primary,
        onRefresh: _refresh,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            if (offline)
              Container(
                color: c.pending.bg,
                padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                child: Row(
                  children: [
                    Icon(L.wifiOff, size: 18, color: c.pending.fg),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text("You're offline – showing saved content", style: T.labelLg.copyWith(color: c.pending.fg)),
                    ),
                    LinkBtn('Retry', onTap: _refresh, color: c.pending.fg, underline: true, height: 36),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hi, ${user?.firstName ?? 'there'}', style: T.titleLg.copyWith(color: c.fg1)),
                        Text('What are you upgrading today?', style: T.bodyMd.copyWith(color: c.fg2)),
                      ],
                    ),
                  ),
                  IconBtn(L.bell, label: 'Notifications, $unread unread', size: 24, badge: unread > 0 ? '$unread' : null, onTap: () => context.push('/notifications')),
                  IconBtn(L.heart, label: 'Wishlist', size: 24, onTap: () => context.push('/wishlist')),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Pressable(
                onTap: () => context.push('/search'),
                semanticLabel: 'Search',
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.full)),
                  child: Row(
                    children: [
                      Icon(L.search, size: 20, color: c.fg2),
                      const SizedBox(width: 12),
                      Text('Search Netflix, Canva, ChatGPT…', style: T.bodyLg.copyWith(color: c.fg2)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (products.isLoading && list.isEmpty)
              const Loading()
            else if (heroes.isNotEmpty) ...[
              SizedBox(
                height: 172,
                child: PageView.builder(
                  controller: _hero,
                  padEnds: false,
                  itemCount: heroes.length,
                  onPageChanged: (i) => setState(() => _heroI = i),
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _HeroCard(product: heroes[i], index: i),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Dots(count: heroes.length, index: _heroI),
              ),
            ],
            const SizedBox(height: 20),
            ChipRow(
              children: [
                PChip('All categories', selected: true, icon: L.layoutGrid, height: 40, onTap: () => context.push('/categories')),
                for (final cat in cats) PChip(cat.name, selected: false, icon: categoryIcon(cat.name), height: 40, onTap: () => context.push('/category/${Uri.encodeComponent(cat.name)}')),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: PCard(
                onTap: () => context.push('/deals'),
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(
                  children: [
                    Well(L.zap, size: 40, iconSize: 20, bg: c.primary, fg: c.onPrimary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Weekend deals', style: T.titleSm.copyWith(color: c.fg1)),
                          Text(
                            dealsFrom(list).isEmpty ? 'Best-value plans · ends in' : 'Up to ${dealsFrom(list).map((d) => d.percent).reduce((a, b) => a > b ? a : b)}% off · ends in',
                            style: T.bodySm.copyWith(color: c.fg2),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.md)),
                      child: Text(
                        '${left.inDays}d ${(left.inHours % 24).toString().padLeft(2, '0')}h',
                        style: TextStyle(fontFamily: T.mono, fontWeight: FontWeight.w600, fontSize: 14, height: 20 / 14, color: c.fg1),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(L.chevronRight, size: 18, color: c.fg3),
                  ],
                ),
              ),
            ),
            if (newest.isNotEmpty) ...[
              const SizedBox(height: 32),
              SectionHeader('New listings', action: 'See all', onAction: () => context.go('/shop')),
              const SizedBox(height: 8),
              ProductRail(products: newest, onOpen: (p) => openProduct(context, p)),
            ],
            if (trending.isNotEmpty) ...[
              const SizedBox(height: 32),
              SectionHeader('Trending now', action: 'See all', onAction: () => context.go('/shop')),
              const SizedBox(height: 8),
              ProductRail(products: trending, onOpen: (p) => openProduct(context, p)),
            ],
            if (products.hasError && list.isEmpty && !offline) ErrorRetry(error: products.error!, onRetry: _refresh),
            Container(
              margin: const EdgeInsets.fromLTRB(16, 32, 16, 0),
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.xl)),
              child: Row(
                children: [
                  for (final (icon, label) in const [(L.zap, 'Instant delivery'), (L.shieldCheck, 'Secure bank transfer'), (L.messageCircle, '24/7 WhatsApp support')])
                    Expanded(
                      child: Column(
                        children: [
                          Well(icon, size: 40, iconSize: 20, bg: c.surface, fg: c.fg1),
                          const SizedBox(height: 8),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: T.labelMd.copyWith(color: c.fg1),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 32, 16, 8),
              child: Text('What customers say', style: T.titleMd.copyWith(color: c.fg1)),
            ),
            SizedBox(
              height: 176,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _testimonials.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final (q, n, p) = _testimonials[i];
                  return SizedBox(
                    width: 260,
                    child: PCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Stars(5, size: 14),
                          const SizedBox(height: 10),
                          Expanded(
                            child: Text('“$q”', style: T.bodyMd.copyWith(color: c.fg1)),
                          ),
                          Row(
                            children: [
                              Initials(initials(n)),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(n, style: T.labelLg.copyWith(color: c.fg1)),
                                  Text(p, style: T.bodySm.copyWith(color: c.fg3)),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 32, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader('Questions, answered', action: 'See all', onAction: () => context.push('/help'), padding: EdgeInsets.zero),
                  const SizedBox(height: 8),
                  FaqList(items: faqs.take(3).toList()),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
              child: PCard(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Well(L.mail, size: 40, iconSize: 20, bg: c.primaryContainer, fg: c.onPrimaryContainer),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Get new deals first', style: T.titleSm.copyWith(color: c.fg1)),
                            Text('One email a week. No spam.', style: T.bodySm.copyWith(color: c.fg2)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: PField(controller: _nl, hint: 'you@gmail.com', keyboard: TextInputType.emailAddress, height: 48, onSubmitted: (_) => _subscribe()),
                        ),
                        const SizedBox(width: 8),
                        Btn('Subscribe', kind: BtnKind.dark, height: 48, expand: false, padding: 16, onTap: _subscribe),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _testimonials = [
  ('Got my ChatGPT Plus in 20 minutes. Paid by bank transfer, no card needed.', 'Nadeesha R.', 'ChatGPT Plus'),
  ('Cheapest Canva Pro I found, and they answered on WhatsApp at 10pm.', 'Ashan F.', 'Canva Pro'),
  ('Netflix stopped once and they replaced it the same day.', 'Ruwan K.', 'Netflix Premium'),
];

/// Brand-gradient hero (the only gradient on Home).
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.product, required this.index});
  final Product product;
  final int index;
  @override
  Widget build(BuildContext context) {
    final over = const ['This week only', 'Most popular', 'For creators'][index % 3];
    final title = product.hasManyPlans ? '${product.name} from ${rs(product.minPrice)}' : '${product.name} for ${rs(product.minPrice)}';
    final sub = product.ownership.isNotEmpty ? product.ownership : product.plans.first.name;
    return Pressable(
      onTap: () => openProduct(context, product),
      semanticLabel: title,
      child: Container(
        decoration: BoxDecoration(gradient: Palette.brandGradient, borderRadius: BorderRadius.circular(R.xl)),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -28,
              child: Container(
                width: 150,
                height: 150,
                decoration: const BoxDecoration(color: Color(0x2EFFFFFF), shape: BoxShape.circle),
              ),
            ),
            Positioned(
              right: 22,
              top: 40,
              child: Transform.rotate(
                angle: -0.105,
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(color: Palette.neutral900, borderRadius: BorderRadius.circular(R.lg), boxShadow: Shadows.s3),
                  clipBehavior: Clip.antiAlias,
                  child: product.images.isEmpty
                      ? Center(
                          child: Text(
                            product.mono,
                            style: const TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w700, fontSize: 28, letterSpacing: -.84, color: Palette.amber400),
                          ),
                        )
                      : ProductArt(product: product, radius: 0, inset: false),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 188),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          over.toUpperCase(),
                          style: T.labelSm.copyWith(fontWeight: FontWeight.w600, letterSpacing: .88, color: Palette.neutral900),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.titleLg.copyWith(color: Palette.neutral900),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: Palette.neutral900, borderRadius: BorderRadius.circular(R.full)),
                        child: Text('Shop now', style: T.labelLg.copyWith(color: Palette.neutral0)),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          sub,
                          overflow: TextOverflow.ellipsis,
                          style: T.labelMd.copyWith(color: Palette.neutral900),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
