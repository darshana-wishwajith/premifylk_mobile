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
import '../shell.dart';
import 'shop_common.dart';

List<String> galleryCaptions(Product p) => ['', p.ownership, 'Delivered to email + WhatsApp'];

/// CU-20 Product detail (and its out-of-stock state).
class ProductScreen extends ConsumerStatefulWidget {
  const ProductScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends ConsumerState<ProductScreen> {
  int _plan = 0, _qty = 1, _gal = 0;
  bool _descOpen = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final async = ref.watch(productProvider(widget.id));
    return async.when(
      loading: () => Screen(
        child: Column(
          children: [
            TopBar(onBack: () => context.pop()),
            const Expanded(child: Loading()),
          ],
        ),
      ),
      error: (e, _) => Screen(
        child: Column(
          children: [
            TopBar(onBack: () => context.pop()),
            Expanded(
              child: ErrorRetry(error: e, onRetry: () => ref.invalidate(productProvider(widget.id))),
            ),
          ],
        ),
      ),
      data: (p) {
        final plan = p.planAt(_plan);
        final wished = ref.watch(wishlistProvider).contains(p.id);
        final reviews = ref.watch(reviewsProvider(p.id)).value ?? const <Review>[];
        final all = ref.watch(productsProvider).value ?? const <Product>[];
        final related = all
            .where((x) => x.id != p.id && x.category == p.category)
            .followedBy(sortProducts(all, SortBy.popular).where((x) => x.id != p.id && x.category != p.category))
            .take(5)
            .toList();
        final rating = p.rating ?? (reviews.isEmpty ? null : reviews.fold<int>(0, (a, r) => a + r.rating) / reviews.length);
        final reviewCount = p.reviewCount > 0 ? p.reviewCount : reviews.length;
        final images = p.images.length > 1 ? p.images.length : 3;
        final atMax = p.inStock && _qty >= p.stock;
        final desc = p.description.isNotEmpty
            ? p.description
            : '${p.name} with every premium feature unlocked. After we verify your bank transfer, we send the login or activation details to your email and WhatsApp. If anything stops working during your plan, we replace it or refund the unused days.';

        return Scaffold(
          backgroundColor: c.bg,
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              Stack(
                children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).width * .75 + MediaQuery.paddingOf(context).top,
                    child: PageView.builder(
                      itemCount: images,
                      onPageChanged: (i) => setState(() => _gal = i),
                      itemBuilder: (_, i) => GestureDetector(
                        onTap: () => context.push('/product/${p.id}/viewer?i=$i'),
                        child: ProductArt(product: p, radius: 0, inset: false, fontSize: 72, imageIndex: i, caption: p.images.length > 1 ? null : galleryCaptions(p)[i % 3]),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: MediaQuery.paddingOf(context).top + 12,
                    child: IconBtn(L.arrowLeft, label: 'Back', bg: c.surface, shadow: true, onTap: () => context.pop()),
                  ),
                  Positioned(
                    right: 12,
                    top: MediaQuery.paddingOf(context).top + 12,
                    child: IconBtn(
                      wished ? Icons.favorite_rounded : L.heart,
                      label: wished ? 'Remove from wishlist' : 'Add to wishlist',
                      bg: c.surface,
                      shadow: true,
                      color: wished ? c.error : c.fg1,
                      onTap: () {
                        ref.read(wishlistProvider.notifier).set(p.id, !wished);
                        snack(context, !wished ? 'Saved to wishlist' : 'Removed from wishlist', bottom: 92);
                      },
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12,
                    child: Center(
                      child: Dots(count: images, index: _gal, active: Palette.neutral0, inactive: const Color(0x8CFFFFFF), outline: true),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.category.toUpperCase(), style: T.labelMd.copyWith(color: c.fg3, letterSpacing: .72)),
                    const SizedBox(height: 6),
                    Text(p.name, style: T.titleLg.copyWith(color: c.fg1)),
                    if (rating != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.star_rounded, size: 18, color: c.primary),
                          const SizedBox(width: 6),
                          Text(
                            rating.toStringAsFixed(1),
                            style: T.bodyMd.copyWith(color: c.fg1, fontWeight: FontWeight.w600),
                          ),
                          Text(' · $reviewCount reviews', style: T.bodyMd.copyWith(color: c.fg2)),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: rs(plan.price * _qty),
                                  style: T.priceXl.copyWith(color: c.fg1),
                                ),
                                TextSpan(
                                  text: '  / ${_qty > 1 ? '${plan.name} × $_qty' : plan.name}',
                                  style: T.bodyMd.copyWith(color: c.fg2),
                                ),
                              ],
                            ),
                          ),
                        ),
                        StockBadge(p.stock, height: 28),
                      ],
                    ),
                  ],
                ),
              ),
              if (p.plans.length > 1 || p.plans.first.name != 'Standard')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Choose a plan', style: T.titleSm.copyWith(color: c.fg1)),
                      const SizedBox(height: 8),
                      for (final (i, pl) in p.plans.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Semantics(
                            selected: i == _plan,
                            button: true,
                            child: Pressable(
                              onTap: () => setState(() {
                                _plan = i;
                                _qty = _qty.clamp(1, p.stock < 1 ? 1 : p.stock);
                              }),
                              child: AnimatedContainer(
                                duration: Motion.short,
                                constraints: const BoxConstraints(minHeight: 56),
                                padding: EdgeInsets.symmetric(horizontal: i == _plan ? 16 : 17),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: BorderRadius.circular(R.lg),
                                  border: Border.all(color: i == _plan ? c.primary : c.border, width: i == _plan ? 2 : 1),
                                ),
                                child: Row(
                                  children: [
                                    RadioDot(selected: i == _plan),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(pl.name, style: T.labelLg.copyWith(color: c.fg1)),
                                    ),
                                    if (p.saveLabel(i).isNotEmpty) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(color: c.successContainer, borderRadius: BorderRadius.circular(R.full)),
                                        child: Text(p.saveLabel(i), style: T.labelSm.copyWith(color: c.success)),
                                      ),
                                      const SizedBox(width: 12),
                                    ],
                                    Text(rs(pl.price), style: T.titleSm.copyWith(color: c.fg1)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('What you get', style: T.titleSm.copyWith(color: c.fg1)),
                    const SizedBox(height: 4),
                    for (final (icon, k, v) in [
                      (L.calendar, 'Duration', plan.name),
                      (L.users, 'Ownership', p.ownership.isEmpty ? 'Private account' : p.ownership),
                      (L.zap, 'Delivery', 'Within 30 min'),
                      (L.shieldCheck, 'Warranty', 'Full plan length'),
                    ])
                      Container(
                        constraints: const BoxConstraints(minHeight: 52),
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: c.border)),
                        ),
                        child: Row(
                          children: [
                            Well(icon, size: 36, iconSize: 18, fg: c.fg1, shape: BoxShape.rectangle, radius: R.md),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(k, style: T.bodyMd.copyWith(color: c.fg2)),
                            ),
                            Flexible(
                              child: Text(
                                v,
                                textAlign: TextAlign.right,
                                style: T.labelLg.copyWith(color: c.fg1),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('About this subscription', style: T.titleSm.copyWith(color: c.fg1)),
                    const SizedBox(height: 6),
                    AnimatedSize(
                      duration: Motion.medium,
                      alignment: Alignment.topCenter,
                      child: Text(
                        desc,
                        maxLines: _descOpen ? null : 3,
                        overflow: _descOpen ? null : TextOverflow.fade,
                        style: T.bodyMd.copyWith(color: c.fg2),
                      ),
                    ),
                    LinkBtn(_descOpen ? 'Show less' : 'Read more', height: 40, onTap: () => setState(() => _descOpen = !_descOpen)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Reviews', style: T.titleSm.copyWith(color: c.fg1)),
                        ),
                        if (reviews.isNotEmpty) LinkBtn('See all $reviewCount', height: 40, onTap: () => context.push('/product/${p.id}/reviews')),
                      ],
                    ),
                    if (reviews.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text('No reviews yet. Be the first after your order is delivered.', style: T.bodyMd.copyWith(color: c.fg2)),
                      )
                    else
                      for (final r in reviews.take(2))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ReviewCard(review: r, compact: true),
                        ),
                  ],
                ),
              ),
              if (related.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                  child: Text('You might also like', style: T.titleSm.copyWith(color: c.fg1)),
                ),
                ProductRail(products: related, onOpen: (x) => openProduct(context, x)),
              ],
              const SizedBox(height: 24),
            ],
          ),
          bottomNavigationBar: StickyBar(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (p.inStock)
                  Row(
                    children: [
                      QtyStepper(qty: _qty, max: p.stock, onChanged: (q) => setState(() => _qty = q)),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 5,
                        child: Btn(
                          'Buy now',
                          kind: BtnKind.tonal,
                          height: 48,
                          padding: 8,
                          onTap: () {
                            ref.read(cartProvider.notifier).add(p, _plan, _qty);
                            context.go('/cart');
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 6,
                        child: Btn(
                          'Add to cart',
                          height: 48,
                          padding: 8,
                          textStyle: T.titleSm,
                          onTap: () {
                            ref.read(cartProvider.notifier).add(p, _plan, _qty);
                            snack(context, 'Added to cart', action: 'View cart', onAction: () => context.go('/cart'), bottom: 92);
                          },
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      const Expanded(child: Btn('Out of stock', height: 48)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Btn('Notify me', kind: BtnKind.outline, icon: L.bell, height: 48, onTap: () => snack(context, "We'll message you when it's back", bottom: 92)),
                      ),
                    ],
                  ),
                if (atMax)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Only ${p.stock} available', style: T.bodySm.copyWith(color: c.fg2)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// −  n  + quantity stepper (capped to stock).
class QtyStepper extends StatelessWidget {
  const QtyStepper({super.key, required this.qty, required this.max, required this.onChanged, this.height = 48, this.min = 1, this.radius = R.lg, this.onBelowMin});
  final int qty, max, min;
  final ValueChanged<int> onChanged;
  final double height, radius;
  final VoidCallback? onBelowMin;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final canDec = qty > min || onBelowMin != null;
    final canInc = qty < max;
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.borderStrong),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepBtn(icon: L.minus, label: 'Decrease quantity', enabled: canDec, height: height, onTap: () => qty > min ? onChanged(qty - 1) : onBelowMin?.call()),
          SizedBox(
            width: 20,
            child: Semantics(
              liveRegion: true,
              child: Text(
                '$qty',
                textAlign: TextAlign.center,
                style: (height >= 48 ? T.titleSm : T.labelLg).copyWith(color: c.fg1),
              ),
            ),
          ),
          _StepBtn(icon: L.plus, label: 'Increase quantity', enabled: canInc, height: height, onTap: () => onChanged(qty + 1)),
        ],
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({required this.icon, required this.label, required this.enabled, required this.onTap, required this.height});
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final double height;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: enabled,
    label: label,
    excludeSemantics: true,
    child: InkWell(
      onTap: enabled ? onTap : null,
      child: SizedBox(
        width: 40,
        height: height,
        child: Icon(icon, size: height >= 48 ? 18 : 16, color: enabled ? context.c.fg1 : context.c.fgDisabled),
      ),
    ),
  );
}

class ReviewCard extends StatelessWidget {
  const ReviewCard({super.key, required this.review, this.compact = false});
  final Review review;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(R.lg),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Initials(initials(review.userName), size: compact ? 32 : 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Text(review.userName, style: T.labelLg.copyWith(color: c.fg1)),
                        if (!compact && review.verified)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(color: c.successContainer, borderRadius: BorderRadius.circular(R.full)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(L.check, size: 10, color: c.success),
                                const SizedBox(width: 3),
                                Text('Verified purchase', style: T.labelSm.copyWith(color: c.success)),
                              ],
                            ),
                          ),
                      ],
                    ),
                    Text(dayMonthYear(review.createdAt), style: T.bodySm.copyWith(color: c.fg3)),
                  ],
                ),
              ),
              if (compact) Stars(review.rating),
            ],
          ),
          if (!compact) ...[const SizedBox(height: 8), Stars(review.rating)],
          const SizedBox(height: 8),
          Text(review.comment, style: T.bodyMd.copyWith(color: c.fg2)),
        ],
      ),
    );
  }
}

/// CU-21 All reviews.
class ReviewsScreen extends ConsumerStatefulWidget {
  const ReviewsScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends ConsumerState<ReviewsScreen> {
  String _f = 'All';
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final p = ref.watch(productProvider(widget.id)).value;
    final all = ref.watch(reviewsProvider(widget.id)).value ?? const <Review>[];
    final list = all.where((r) => _f == 'All' || (_f == '5★' && r.rating == 5) || (_f == 'With photos' && r.hasPhoto)).toList();
    final avg = all.isEmpty ? (p?.rating ?? 0) : all.fold<int>(0, (a, r) => a + r.rating) / all.length;
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(title: 'Reviews · ${p?.name ?? ''}'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                PCard(
                  child: Row(
                    children: [
                      Column(
                        children: [
                          Text(
                            avg.toStringAsFixed(1),
                            style: const TextStyle(fontFamily: T.sans, fontSize: 40, height: 44 / 40, fontWeight: FontWeight.w700).copyWith(color: c.fg1),
                          ),
                          const SizedBox(height: 4),
                          Stars(avg.round()),
                          const SizedBox(height: 4),
                          Text('${all.length} reviews', style: T.bodySm.copyWith(color: c.fg2)),
                        ],
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          children: [
                            for (var n = 5; n >= 1; n--)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 8,
                                      child: Text('$n', style: T.labelSm.copyWith(color: c.fg2)),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(3),
                                        child: LinearProgressIndicator(
                                          minHeight: 6,
                                          value: all.isEmpty ? 0 : all.where((r) => r.rating == n).length / all.length,
                                          color: c.primary,
                                          backgroundColor: c.surface3,
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 28,
                                      child: Text(
                                        '${all.where((r) => r.rating == n).length}',
                                        textAlign: TextAlign.right,
                                        style: T.labelSm.copyWith(color: c.fg2),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final f in const ['All', '5★', 'With photos']) PChip(f, selected: _f == f, onTap: () => setState(() => _f = f)),
                    ],
                  ),
                ),
                if (list.isEmpty)
                  const EmptyState(icon: L.star, title: 'No reviews yet', body: 'Reviews with photos will show up here.', padding: EdgeInsets.symmetric(horizontal: 24, vertical: 40))
                else
                  for (final r in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ReviewCard(review: r),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// CU-22 Image viewer: tap to zoom, swipe, thumbnails.
class ImageViewerScreen extends ConsumerStatefulWidget {
  const ImageViewerScreen({super.key, required this.id, this.start = 0});
  final String id;
  final int start;
  @override
  ConsumerState<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends ConsumerState<ImageViewerScreen> {
  late int _i = widget.start;
  late final _page = PageController(initialPage: widget.start);
  bool _zoom = false;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(productProvider(widget.id)).value;
    if (p == null) return const Scaffold(backgroundColor: Palette.neutral950, body: Loading());
    final n = p.images.length > 1 ? p.images.length : 3;
    return Theme(
      data: Theme.of(context).copyWith(extensions: [PremifyColors.dark]),
      child: Scaffold(
        backgroundColor: Palette.neutral950,
        body: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 56,
                child: Row(
                  children: [
                    const SizedBox(width: 4),
                    IconBtn(L.x, label: 'Close', color: Palette.neutral50, onTap: () => context.pop()),
                    Expanded(
                      child: Text(
                        '${_i + 1} / $n',
                        textAlign: TextAlign.center,
                        style: T.labelLg.copyWith(color: Palette.neutral50),
                      ),
                    ),
                    const SizedBox(width: 52),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _page,
                  itemCount: n,
                  onPageChanged: (i) => setState(() {
                    _i = i;
                    _zoom = false;
                  }),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => setState(() => _zoom = !_zoom),
                    child: Center(
                      child: AnimatedScale(
                        scale: _zoom && i == _i ? 1.8 : 1,
                        duration: const Duration(milliseconds: 300),
                        curve: Motion.emphasized,
                        child: SizedBox(
                          width: 340,
                          height: 255,
                          child: ProductArt(
                            product: p,
                            fontSize: 72,
                            imageIndex: i,
                            inset: false,
                            caption: p.images.length > 1 ? null : (galleryCaptions(p)[i % 3].isEmpty ? p.name : galleryCaptions(p)[i % 3]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text('Tap to zoom · swipe to browse', style: T.bodySm.copyWith(color: Palette.neutral400)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < n; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Semantics(
                          button: true,
                          label: 'Image ${i + 1}',
                          child: GestureDetector(
                            onTap: () => _page.animateToPage(i, duration: Motion.medium, curve: Motion.standard),
                            child: Opacity(
                              opacity: i == _i ? 1 : .6,
                              child: Container(
                                width: 56,
                                height: 42,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(R.sm),
                                  border: Border.all(color: i == _i ? Palette.amber500 : Palette.neutral700, width: i == _i ? 2 : 1),
                                ),
                                child: ProductArt(product: p, radius: R.sm - 1, fontSize: 12, imageIndex: i, inset: false),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
