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
import 'shop_screen.dart';

/// CU-14 Search: recent searches, popular, live results with category chips.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initial = ''});
  final String initial;
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final _q = TextEditingController(text: widget.initial);
  String _cat = 'All';

  void _use(String q) {
    _q.text = q;
    _q.selection = TextSelection.collapsed(offset: q.length);
    ref.read(recentSearchProvider.notifier).add(q);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final all = ref.watch(productsProvider).value ?? const <Product>[];
    final recent = ref.watch(recentSearchProvider);
    final q = _q.text.trim().toLowerCase();
    final matching = all.where((p) => '${p.name} ${p.category}'.toLowerCase().contains(q)).toList();
    final results = matching.where((p) => _cat == 'All' || p.category == _cat).toList();
    final cats = [
      'All',
      ...{for (final p in matching) p.category},
    ];
    final popular = (all.toList()..sort((a, b) => b.reviewCount.compareTo(a.reviewCount))).take(5).map((p) => p.name).toList();

    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.only(left: 4, right: 12),
              child: Row(
                children: [
                  IconBtn(L.arrowLeft, label: 'Back', onTap: () => context.pop()),
                  const SizedBox(width: 4),
                  Expanded(
                    child: SearchPill(
                      controller: _q,
                      autofocus: true,
                      ring: true,
                      hint: 'Search products',
                      onChanged: (_) => setState(() => _cat = 'All'),
                      onSubmitted: (v) => ref.read(recentSearchProvider.notifier).add(v),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (q.isEmpty) ...[
                  if (recent.isNotEmpty) ...[
                    SectionHeader(
                      'Recent searches',
                      style: T.titleSm,
                      action: 'Clear all',
                      onAction: () => ref.read(recentSearchProvider.notifier).clear(),
                      padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final r in recent)
                            Container(
                              height: 36,
                              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.full)),
                              clipBehavior: Clip.antiAlias,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: () => _use(r),
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 14, right: 4),
                                      child: Row(
                                        children: [
                                          Icon(L.clock, size: 14, color: c.fg3),
                                          const SizedBox(width: 6),
                                          Text(r, style: T.labelLg.copyWith(color: c.fg1)),
                                        ],
                                      ),
                                    ),
                                  ),
                                  IconBtn(L.x, label: 'Remove $r', size: 14, dimension: 36, color: c.fg2, onTap: () => ref.read(recentSearchProvider.notifier).remove(r)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
                    child: Text('Popular right now', style: T.titleSm.copyWith(color: c.fg1)),
                  ),
                  for (final p in popular)
                    InkWell(
                      onTap: () => _use(p.toLowerCase()),
                      child: SizedBox(
                        height: 52,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              Icon(L.trendingUp, size: 18, color: c.fg3),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(p, style: T.bodyLg.copyWith(color: c.fg1)),
                              ),
                              Icon(L.arrowUpLeft, size: 16, color: c.fg3),
                            ],
                          ),
                        ),
                      ),
                    ),
                ] else if (matching.isEmpty)
                  EmptyState(
                    icon: L.search,
                    title: 'No results for "${_q.text.trim()}"',
                    body: 'Check the spelling, or ask us to stock it.',
                    action: 'Request this product',
                    outlineAction: true,
                    onAction: () => context.push(Uri(path: '/request', queryParameters: {'q': _q.text.trim()}).toString()),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: ChipRow(
                      children: [for (final cat in cats) PChip(cat, selected: _cat == cat, onTap: () => setState(() => _cat = cat))],
                    ),
                  ),
                  for (final p in results)
                    InkWell(
                      onTap: () {
                        ref.read(recentSearchProvider.notifier).add(_q.text);
                        context.push('/product/${p.id}');
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 72),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Row(
                            children: [
                              ProductArt(product: p, size: 56, fontSize: 15),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(p.name, style: T.titleSm.copyWith(color: c.fg1)),
                                    const SizedBox(height: 2),
                                    Text('${p.hasManyPlans ? 'From ' : ''}${rs(p.minPrice)}', style: T.bodySm.copyWith(color: c.fg2)),
                                  ],
                                ),
                              ),
                              StockBadge(p.stock),
                            ],
                          ),
                        ),
                      ),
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
