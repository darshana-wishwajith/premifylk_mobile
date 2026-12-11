import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/data_providers.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import 'shop_common.dart';

class ShopFilter {
  const ShopFilter({this.category = 'All', this.min, this.max, this.sort = SortBy.popular});
  final String category;
  final int? min, max;
  final SortBy sort;
  ShopFilter copy({String? category, int? min, int? max, SortBy? sort, bool clearRange = false}) =>
      ShopFilter(category: category ?? this.category, min: clearRange ? null : (min ?? this.min), max: clearRange ? null : (max ?? this.max), sort: sort ?? this.sort);
  int get count => (category != 'All' ? 1 : 0) + (min != null || max != null ? 1 : 0);

  List<Product> apply(List<Product> all, String q) {
    final lo = min ?? 0, hi = max ?? 1 << 30;
    return sortProducts(all.where((p) => (category == 'All' || p.category == category) && matches(p, q) && p.minPrice >= lo && p.minPrice <= hi).toList(), sort);
  }
}

/// CU-15 Shop.
class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key, this.category});
  final String? category;
  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  final _q = TextEditingController();
  late ShopFilter _f = ShopFilter(category: widget.category ?? 'All');

  @override
  void didUpdateWidget(ShopScreen old) {
    super.didUpdateWidget(old);
    if (widget.category != null && widget.category != old.category) _f = _f.copy(category: widget.category);
  }

  Future<void> _openFilter(List<Product> all) async {
    final r = await showFilterSheet(context, all: all, query: _q.text, current: _f);
    if (r != null) setState(() => _f = r);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final products = ref.watch(productsProvider);
    final all = products.value ?? const <Product>[];
    final results = _f.apply(all, _q.text.trim());
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          ref.invalidate(productsProvider);
          try {
            await ref.read(productsProvider.future);
          } catch (_) {}
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Text('Shop', style: T.headlineSm.copyWith(color: c.fg1)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SearchPill(controller: _q, onChanged: (_) => setState(() {}), hint: 'Search products'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  _OutlinePill(icon: L.slidersHorizontal, label: 'Filter', count: _f.count, onTap: () => _openFilter(all)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _OutlinePill(label: _f.sort.label, trailing: L.chevronDown, onTap: () => _openFilter(all)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('${results.length} ${results.length == 1 ? 'result' : 'results'}', style: T.bodySm.copyWith(color: c.fg2)),
                ],
              ),
            ),
            if (_f.count > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (_f.category != 'All') _ActiveChip(_f.category, () => setState(() => _f = _f.copy(category: 'All'))),
                    if (_f.min != null || _f.max != null) _ActiveChip('${rs(_f.min ?? 0)} – ${rs(_f.max ?? 100000)}', () => setState(() => _f = _f.copy(clearRange: true))),
                  ],
                ),
              ),
            if (products.isLoading && all.isEmpty)
              const Loading()
            else if (products.hasError && all.isEmpty)
              ErrorRetry(error: products.error!, onRetry: () => ref.invalidate(productsProvider))
            else if (results.isEmpty)
              EmptyState(
                icon: L.search,
                title: 'No products match',
                body: 'Try another search or clear your filters.',
                action: 'Clear filters',
                onAction: () => setState(() {
                  _f = const ShopFilter();
                  _q.clear();
                }),
              )
            else ...[
              ProductGrid(products: results, onOpen: (p) => openProduct(context, p)),
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Center(
                  child: Text("You've seen everything", style: T.bodySm.copyWith(color: c.fg3)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SearchPill extends StatelessWidget {
  const SearchPill({super.key, required this.controller, this.onChanged, this.hint = 'Search', this.autofocus = false, this.ring = false, this.onSubmitted, this.focusNode});
  final TextEditingController controller;
  final ValueChanged<String>? onChanged, onSubmitted;
  final String hint;
  final bool autofocus, ring;
  final FocusNode? focusNode;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(R.full),
        border: ring ? Border.all(color: c.primary, width: 2) : null,
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Icon(L.search, size: 20, color: c.fg2),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: autofocus,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
              style: T.bodyLg.copyWith(color: c.fg1),
              cursorColor: c.primary,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: T.bodyLg.copyWith(color: c.fg2),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            IconBtn(
              L.x,
              label: 'Clear search',
              size: 18,
              color: c.fg2,
              onTap: () {
                controller.clear();
                onChanged?.call('');
              },
            ),
        ],
      ),
    );
  }
}

class _OutlinePill extends StatelessWidget {
  const _OutlinePill({this.icon, required this.label, this.trailing, this.count = 0, required this.onTap});
  final IconData? icon, trailing;
  final String label;
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: 40,
        padding: EdgeInsets.only(left: 14, right: trailing != null ? 12 : 14),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(R.full),
          border: Border.all(color: c.borderStrong),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: c.fg1), const SizedBox(width: 8)],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: T.labelLg.copyWith(color: c.fg1),
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(R.full)),
                child: Text(
                  '$count',
                  style: T.labelSm.copyWith(color: c.onPrimary, fontWeight: FontWeight.w600, height: 1),
                ),
              ),
            ],
            if (trailing != null) ...[const SizedBox(width: 6), Icon(trailing, size: 16, color: c.fg1)],
          ],
        ),
      ),
    );
  }
}

class _ActiveChip extends StatelessWidget {
  const _ActiveChip(this.label, this.onClear);
  final String label;
  final VoidCallback onClear;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: 'Remove filter $label',
      excludeSemantics: true,
      child: Pressable(
        onTap: onClear,
        child: Container(
          height: 32,
          padding: const EdgeInsets.only(left: 12, right: 8),
          decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(R.full)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: T.labelMd.copyWith(color: c.onPrimaryContainer)),
              const SizedBox(width: 6),
              Icon(L.x, size: 14, color: c.onPrimaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}

/// CU-16 Filter & sort sheet.
Future<ShopFilter?> showFilterSheet(BuildContext context, {required List<Product> all, required String query, required ShopFilter current}) {
  return showPSheet<ShopFilter>(
    context,
    title: 'Filters',
    builder: (ctx) => _FilterSheet(all: all, query: query, current: current),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.all, required this.query, required this.current});
  final List<Product> all;
  final String query;
  final ShopFilter current;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ShopFilter f = widget.current;
  late final _min = TextEditingController(text: f.min?.toString() ?? '');
  late final _max = TextEditingController(text: f.max?.toString() ?? '');

  int? _parse(String v) => int.tryParse(v.replaceAll(RegExp(r'\D'), ''));

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final cats = [
      'All',
      ...{
        for (final p in widget.all)
          if (p.category.isNotEmpty) p.category,
      },
    ];
    final n = f.apply(widget.all, widget.query).length;
    final topPrice = widget.all.isEmpty ? 100000 : widget.all.map((p) => p.minPrice).reduce((a, b) => a > b ? a : b).toDouble();
    final lo = ((f.min ?? 0) / topPrice).clamp(0.0, 1.0), hi = ((f.max ?? topPrice) / topPrice).clamp(0.0, 1.0);
    TextStyle overline() => T.labelMd.copyWith(color: c.fg2, letterSpacing: .72);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text('CATEGORY', style: overline()),
                ),
                for (final cat in cats)
                  Semantics(
                    selected: f.category == cat,
                    child: InkWell(
                      onTap: () => setState(() => f = f.copy(category: cat)),
                      child: SizedBox(
                        height: 48,
                        child: Row(
                          children: [
                            RadioDot(selected: f.category == cat),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(cat, style: T.bodyLg.copyWith(color: c.fg1)),
                            ),
                            Text('${cat == 'All' ? widget.all.length : widget.all.where((p) => p.category == cat).length}', style: T.bodySm.copyWith(color: c.fg3)),
                          ],
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 20, bottom: 4),
                  child: Text('PRICE RANGE', style: overline()),
                ),
                SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: c.primary,
                    inactiveTrackColor: c.surface3,
                    thumbColor: c.surface,
                    overlayColor: c.primary.withValues(alpha: .12),
                    trackHeight: 4,
                    rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 10, elevation: 1),
                  ),
                  child: RangeSlider(
                    values: RangeValues(lo, hi),
                    onChanged: (v) {
                      final a = (v.start * topPrice / 100).round() * 100, b = (v.end * topPrice / 100).round() * 100;
                      setState(() {
                        f = f.copy(min: a == 0 ? null : a, max: v.end >= .999 ? null : b, clearRange: false);
                        if (a == 0) f = ShopFilter(category: f.category, min: null, max: f.max, sort: f.sort);
                        if (v.end >= .999) f = ShopFilter(category: f.category, min: f.min, max: null, sort: f.sort);
                        _min.text = f.min?.toString() ?? '';
                        _max.text = f.max?.toString() ?? '';
                      });
                    },
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: _NumField(
                        label: 'Min (Rs.)',
                        hint: '0',
                        controller: _min,
                        onChanged: (v) => setState(() => f = ShopFilter(category: f.category, min: _parse(v), max: f.max, sort: f.sort)),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                      child: Text('–', style: TextStyle(color: c.fg3)),
                    ),
                    Expanded(
                      child: _NumField(
                        label: 'Max (Rs.)',
                        hint: '100,000',
                        controller: _max,
                        onChanged: (v) => setState(() => f = ShopFilter(category: f.category, min: f.min, max: _parse(v), sort: f.sort)),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 20, bottom: 8),
                  child: Text('SORT BY', style: overline()),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in SortBy.values)
                      PChip(
                        s.label,
                        selected: f.sort == s,
                        height: 40,
                        onTap: () => setState(() => f = f.copy(sort: s)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.border)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Row(
            children: [
              Btn(
                'Reset',
                kind: BtnKind.text,
                height: 48,
                expand: false,
                onTap: () => setState(() {
                  f = const ShopFilter();
                  _min.clear();
                  _max.clear();
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Btn('Show $n ${n == 1 ? 'result' : 'results'}', height: 48, glow: false, textStyle: T.cta, onTap: () => Navigator.pop(context, f)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NumField extends StatelessWidget {
  const _NumField({required this.label, required this.hint, required this.controller, required this.onChanged});
  final String label, hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: T.labelMd.copyWith(color: c.fg2)),
        const SizedBox(height: 4),
        PField(controller: controller, hint: hint, keyboard: TextInputType.number, height: 48, onChanged: onChanged, formatters: [FilteringTextInputFormatter.digitsOnly]),
      ],
    );
  }
}
