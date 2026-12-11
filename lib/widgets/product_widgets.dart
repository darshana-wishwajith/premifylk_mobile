import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme/tokens.dart';
import '../data/backend.dart';
import '../data/models.dart';
import 'ui.dart';

/// The four placeholder art colour pairs (background, monogram).
const artPairs = [(Palette.neutral900, Palette.amber400), (Palette.amber500, Palette.neutral900), (Palette.amber100, Palette.amber900), (Palette.neutral200, Palette.neutral900)];

/// Product artwork: the real image when the product has one, otherwise the
/// monogram tile from the design.
class ProductArt extends StatelessWidget {
  const ProductArt({super.key, required this.product, this.size, this.radius = R.md, this.fontSize = 28, this.aspect, this.imageIndex = 0, this.caption, this.inset = true});
  final Product product;
  final double? size;
  final double radius;
  final double fontSize;
  final double? aspect;
  final int imageIndex;
  final String? caption;
  final bool inset;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = artPairs[product.art];
    final url = product.images.length > imageIndex ? productImageUrl(product.images[imageIndex]) : (product.images.isNotEmpty ? productImageUrl(product.images.first) : null);
    Widget mono = Container(
      color: bg,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            product.mono,
            style: TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w700, fontSize: fontSize, height: 1, letterSpacing: -fontSize * .03, color: fg),
          ),
          if (caption != null && caption!.isNotEmpty) ...[const SizedBox(height: 12), Text(caption!, style: T.labelLg.copyWith(color: fg.withValues(alpha: .85)))],
        ],
      ),
    );
    final child = url == null ? mono : CachedNetworkImage(imageUrl: url, fit: BoxFit.cover, placeholder: (_, _) => mono, errorWidget: (_, _, _) => mono, fadeInDuration: Motion.medium);
    Widget box = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          if (inset)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: c.border),
              ),
            ),
        ],
      ),
    );
    if (size != null) return SizedBox.square(dimension: size, child: box);
    if (aspect != null) return AspectRatio(aspectRatio: aspect!, child: box);
    return box;
  }
}

/// ProductCard: 4:3 art, category, name (2 lines), price from, stock badge.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap, this.dealPill, this.dealPillTone, this.oldPrice, this.price});
  final Product product;
  final VoidCallback onTap;
  final String? dealPill, oldPrice, price;
  final Tone? dealPillTone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      semanticLabel: product.name,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(R.xl),
          border: Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ProductArt(product: product, aspect: 4 / 3),
                if (dealPill == null && product.isNew)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: _Pill('New', bg: c.surface, fg: c.fg1),
                  ),
                if (dealPill != null)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: _Pill(dealPill!, bg: dealPillTone?.bg ?? c.error, fg: dealPillTone?.fg ?? Palette.neutral0),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (dealPill == null) ...[
              Text(
                product.category.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.labelSm.copyWith(color: c.fg3, letterSpacing: .44),
              ),
              const SizedBox(height: 6),
            ],
            SizedBox(
              height: 40,
              child: Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: T.titleSm.copyWith(color: c.fg1),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 4,
              runSpacing: 0,
              children: [
                if (dealPill == null && product.hasManyPlans)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text('From', style: T.labelSm.copyWith(color: c.fg3)),
                  ),
                Text(price ?? rs(product.minPrice), style: T.priceMd.copyWith(color: c.fg1)),
                if (oldPrice != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 3),
                    child: Text(
                      oldPrice!,
                      style: T.bodySm.copyWith(color: c.fg3, decoration: TextDecoration.lineThrough, decorationColor: c.fg3),
                    ),
                  ),
              ],
            ),
            if (dealPill == null) ...[const SizedBox(height: 6), StockBadge(product.stock)],
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {required this.bg, required this.fg});
  final String text;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(R.full)),
    child: Text(text, style: T.labelSm.copyWith(color: fg)),
  );
}

/// Horizontal list of 148dp product cards.
class ProductRail extends StatelessWidget {
  const ProductRail({super.key, required this.products, required this.onOpen});
  final List<Product> products;
  final void Function(Product) onOpen;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 272,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: products.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) => SizedBox(
        width: 148,
        child: ProductCard(product: products[i], onTap: () => onOpen(products[i])),
      ),
    ),
  );
}

/// Two-column grid of product cards that fits inside a scroll view.
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.products, required this.onOpen, this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 24)});
  final List<Product> products;
  final void Function(Product) onOpen;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = (box.maxWidth - 12) / 2;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (i, p) in products.indexed)
                SizedBox(
                  width: w,
                  child: RiseIn(
                    delay: Duration(milliseconds: 30 * (i % 6)),
                    child: ProductCard(product: p, onTap: () => onOpen(p)),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Cards rise 8dp on entry (motion spec).
class RiseIn extends StatefulWidget {
  const RiseIn({super.key, required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;
  @override
  State<RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<RiseIn> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: Motion.medium);
  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _a.forward();
    });
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _a, curve: Motion.standard);
    return FadeTransition(
      opacity: curve,
      child: AnimatedBuilder(
        animation: curve,
        builder: (_, child) => Transform.translate(offset: Offset(0, 8 * (1 - curve.value)), child: child),
        child: widget.child,
      ),
    );
  }
}

/// Six code boxes over an invisible text field (paste works).
class OtpInput extends StatefulWidget {
  const OtpInput({super.key, required this.controller, required this.onCompleted, this.error = false, this.enabled = true, this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onCompleted;
  final ValueChanged<String>? onChanged;
  final bool error, enabled;
  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> {
  final _focus = FocusNode();
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_tick);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled) _focus.requestFocus();
    });
  }

  void _tick() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_tick);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final code = widget.controller.text;
    return GestureDetector(
      onTap: () => _focus.requestFocus(),
      child: Stack(
        children: [
          Row(
            children: [
              for (var i = 0; i < 6; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: AnimatedContainer(
                    duration: Motion.short,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(R.lg),
                      border: Border.all(
                        color: widget.error && code.isEmpty
                            ? c.error
                            : (i == code.length && _focus.hasFocus)
                            ? c.primary
                            : (i < code.length ? c.borderStrong : c.border),
                        width: (widget.error && code.isEmpty) || (i == code.length && _focus.hasFocus) ? 2 : 1,
                      ),
                    ),
                    child: Text(
                      i < code.length ? code[i] : '',
                      style: TextStyle(fontFamily: T.mono, fontWeight: FontWeight.w600, fontSize: 22, color: c.fg1),
                    ),
                  ),
                ),
              ],
            ],
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                maxLength: 6,
                showCursor: false,
                decoration: const InputDecoration(counterText: '', border: InputBorder.none),
                onChanged: (v) {
                  final digits = v.replaceAll(RegExp(r'\D'), '');
                  if (digits != v) {
                    widget.controller.value = TextEditingValue(
                      text: digits,
                      selection: TextSelection.collapsed(offset: digits.length),
                    );
                  }
                  widget.onChanged?.call(digits);
                  if (digits.length == 6) widget.onCompleted(digits);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
