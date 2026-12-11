import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/staff_backend.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'orders_screens.dart';
import 'staff_common.dart';
import 'staff_state.dart';

String priceRange(Product p) => p.hasManyPlans && p.minPrice != p.maxPrice ? 'Rs. ${p.minPrice.round()} – ${rs(p.maxPrice).substring(4)}' : rs(p.minPrice);

/// AD-21 Products list (admin) and MG-19 Product catalogue (read-only).
class StaffProductsScreen extends ConsumerStatefulWidget {
  const StaffProductsScreen({super.key, this.readOnly = false, this.asTab = true});
  final bool readOnly, asTab;
  @override
  ConsumerState<StaffProductsScreen> createState() => _StaffProductsScreenState();
}

class _StaffProductsScreenState extends ConsumerState<StaffProductsScreen> {
  final _q = TextEditingController();
  String _cat = 'All', _f = 'All';

  Future<void> _setVisible(Product p, bool v) async {
    try {
      await ref.read(staffRepoProvider).saveProduct(p.id, {'status': v ? 'active' : 'draft'});
      ref.invalidate(staffProductsProvider);
      if (!v && mounted) {
        snack(context, '${p.name} hidden from the store', action: 'Undo', onAction: () => _setVisible(p, true));
      }
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    }
  }

  Future<void> _delete(Product p) async {
    if (!await showPDialog(
      context,
      icon: L.trash2,
      title: 'Delete ${p.name}?',
      body: "It disappears from the store and can't be restored. Past orders keep their details.",
      okLabel: 'Delete',
      danger: true,
    )) {
      return;
    }
    try {
      await ref.read(staffRepoProvider).deleteProduct(p.id);
      ref.invalidate(staffProductsProvider);
      if (mounted) snack(context, 'Product deleted');
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ro = widget.readOnly;
    final async = ref.watch(staffProductsProvider);
    final all = async.value ?? const <Product>[];
    final cats = [
      'All',
      ...{
        for (final p in all)
          if (p.category.isNotEmpty) p.category,
      },
    ];
    final q = _q.text.trim().toLowerCase();
    final list = all.where((p) {
      if (_cat != 'All' && p.category != _cat) return false;
      if (q.isNotEmpty && !p.name.toLowerCase().contains(q)) return false;
      return switch (_f) {
        'Visible' => p.visible,
        'Hidden' => !p.visible,
        'Out of stock' => p.stock == 0,
        _ => true,
      };
    }).toList();
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.asTab) PageTitle(ro ? 'Product catalogue' : 'Products', count: '${all.length}', padding: const EdgeInsets.fromLTRB(16, 12, 16, 10)) else TopBar(title: 'Product catalogue'),
        if (ro)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: AlertBanner('Products are managed by the owner. Restock from Inventory.', kind: BannerKind.info, icon: L.info),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: StaffSearch(controller: _q, hint: 'Search products', onChanged: (_) => setState(() {})),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: ChipRow(
            children: [for (final k in cats) PChip(k, selected: _cat == k, onTap: () => setState(() => _cat = k))],
          ),
        ),
        if (!ro)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ChipRow(
              children: [
                for (final f in const ['All', 'Visible', 'Hidden', 'Out of stock']) PChip(f, selected: _f == f, onTap: () => setState(() => _f = f)),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: RefreshIndicator(
            color: c.primary,
            onRefresh: () async => ref.invalidate(staffProductsProvider),
            child: async.isLoading && !async.hasValue
                ? ListView(
                    children: const [
                      Skeleton(heights: [72, 72, 72, 72]),
                    ],
                  )
                : async.hasError && !async.hasValue
                ? ListView(
                    children: [ErrorRetry(error: async.error!, onRetry: () => ref.invalidate(staffProductsProvider))],
                  )
                : list.isEmpty
                ? ListView(
                    children: [
                      EmptyState(
                        icon: L.package,
                        title: all.isEmpty ? 'No products yet' : 'No products match',
                        body: all.isEmpty ? 'Add your first product to start selling.' : 'Try another search or filter.',
                        action: all.isEmpty && !ro ? 'Add product' : null,
                        onAction: () => context.push('/staff/product/new'),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final p = list[i];
                      return InkWell(
                        onTap: () => showQuickView(context, p),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 76),
                          padding: EdgeInsets.fromLTRB(16, 8, ro ? 16 : 4, 8),
                          decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: c.border)),
                          ),
                          child: Row(
                            children: [
                              Opacity(
                                opacity: p.visible ? 1 : .5,
                                child: ProductArt(product: p, size: 52, fontSize: 14),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: T.titleSm.copyWith(color: c.fg1),
                                    ),
                                    Text('${p.category} · ${priceRange(p)}', style: T.bodySm.copyWith(color: c.fg2)),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        StockBadge(p.stock),
                                        if (!p.visible) ...[const SizedBox(width: 6), Tag('Inactive', tone: c.refunded)],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (!ro) ...[
                                Semantics(
                                  label: p.visible ? 'Visible in store' : 'Hidden',
                                  child: Switch(value: p.visible, activeThumbColor: c.onPrimary, activeTrackColor: c.primary, onChanged: (v) => _setVisible(p, v)),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'More',
                                  icon: Icon(L.ellipsisVertical, color: c.fg2),
                                  color: c.surface,
                                  onSelected: (v) => switch (v) {
                                    'view' => showQuickView(context, p),
                                    'edit' => context.push('/staff/product/${p.id}/edit'),
                                    _ => _delete(p),
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'view', child: Text('Quick view')),
                                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: c.bg,
      floatingActionButton: ro ? null : AddFab(label: 'Add product', text: 'Add product', onTap: () => context.push('/staff/product/new')),
      body: SafeArea(bottom: false, child: body),
    );
  }
}

/// AD-22 / MG-20 Product quick view.
Future<void> showQuickView(BuildContext context, Product p) => showPSheet(context, builder: (_) => _QuickView(product: p));

class _QuickView extends ConsumerWidget {
  const _QuickView({required this.product});
  final Product product;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final admin = ref.watch(isAdminProvider);
    final p = product;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 150,
            child: PageView(
              children: [
                for (var i = 0; i < (p.images.isEmpty ? 1 : p.images.length); i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ProductArt(product: p, imageIndex: i, fontSize: 48),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(p.name, style: T.titleLg.copyWith(color: c.fg1)),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(p.category, style: T.bodyMd.copyWith(color: c.fg2)),
              const SizedBox(width: 8),
              p.visible ? PBadge('Visible', c.completed, height: 22) : PBadge('Inactive', c.refunded, height: 22),
              const SizedBox(width: 6),
              StockBadge(p.stock),
            ],
          ),
          const SizedBox(height: 14),
          PCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                kv(context, 'Price', priceRange(p), bold: true),
                if (admin) kv(context, 'Cost', rs(p.costPrice)),
                if (admin) kv(context, 'Margin', '${p.margin.round()}%', color: p.margin >= 0 ? c.success : c.error),
                kv(context, 'Total stock', '${p.stock}'),
              ],
            ),
          ),
          if (p.hasVariations) ...[
            const SizedBox(height: 14),
            Text('Variations', style: T.titleSm.copyWith(color: c.fg1)),
            const SizedBox(height: 6),
            for (final v in p.plans)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.border)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(v.name, style: T.bodyMd.copyWith(color: c.fg1)),
                    ),
                    Text(rs(v.price), style: T.labelLg.copyWith(color: c.fg1)),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 72,
                      child: Text(
                        v.stock == null ? 'shared' : '${v.stock} left',
                        textAlign: TextAlign.right,
                        style: T.bodySm.copyWith(color: c.fg2),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (p.description.isNotEmpty) ...[const SizedBox(height: 14), Text(p.description, style: T.bodyMd.copyWith(color: c.fg2))],
          const SizedBox(height: 20),
          if (admin) ...[
            Btn(
              'Edit product',
              icon: L.pencil,
              glow: false,
              onTap: () {
                Navigator.pop(context);
                context.push('/staff/product/${p.id}/edit');
              },
            ),
            const SizedBox(height: 8),
            Btn(
              'View in store',
              kind: BtnKind.outline,
              icon: L.externalLink,
              onTap: () => launchUrl(Uri.parse('https://premifylk.com/products/${p.id}'), mode: LaunchMode.externalApplication),
            ),
          ] else
            Btn(
              'Restock',
              icon: L.boxes,
              glow: false,
              onTap: () {
                Navigator.pop(context);
                showRestock(context, p);
              },
            ),
        ],
      ),
    );
  }
}

/// AD-27 / MG-17 Inventory.
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key, this.asTab = false, this.restockId});
  final bool asTab;
  final String? restockId;
  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  final _q = TextEditingController();
  String? _f;
  final _saved = <String>{};
  final _edits = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    if (widget.restockId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final list = await ref.read(staffProductsProvider.future);
        final p = list.where((x) => x.id == widget.restockId).firstOrNull;
        if (p != null && mounted) showRestock(context, p);
      });
    }
  }

  Future<void> _saveInline(Product p) async {
    final v = int.tryParse(_edits[p.id]?.text ?? '');
    if (v == null || v < 0) return snack(context, 'Enter a whole number, 0 or more');
    try {
      await ref.read(staffRepoProvider).setStock(p, v);
      ref.invalidate(staffProductsProvider);
      setState(() => _saved.add(p.id));
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _saved.remove(p.id));
      });
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final admin = ref.watch(isAdminProvider);
    final async = ref.watch(staffProductsProvider);
    final all = async.value ?? const <Product>[];
    final lowN = all.where((p) => p.stock > 0 && p.stock <= lowStockAt).length;
    final outN = all.where((p) => p.stock == 0).length;
    final f = _f ?? (lowN + outN > 0 ? 'Low' : 'All');
    final q = _q.text.trim().toLowerCase();
    final list =
        all
            .where(
              (p) =>
                  (q.isEmpty || p.name.toLowerCase().contains(q)) &&
                  switch (f) {
                    'Low' => p.stock <= lowStockAt,
                    'Out' => p.stock == 0,
                    _ => true,
                  },
            )
            .toList()
          ..sort((a, b) => a.stock.compareTo(b.stock));
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: c.primary,
          onRefresh: () async => ref.invalidate(staffProductsProvider),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (widget.asTab) const PageTitle('Inventory', padding: EdgeInsets.fromLTRB(16, 12, 16, 10)) else const TopBar(title: 'Inventory'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: StatGrid(
                  children: [
                    StatCard(icon: L.circleX, label: 'Out of stock', value: '$outN', valueColor: outN > 0 ? c.error : null, onTap: () => setState(() => _f = 'Out')),
                    StatCard(icon: L.triangleAlert, label: 'Low stock', value: '$lowN', valueColor: lowN > 0 ? c.pending.fg : null, onTap: () => setState(() => _f = 'Low')),
                    StatCard(icon: L.package, label: 'Products', value: '${all.length}'),
                    StatCard(icon: L.boxes, label: 'Units available', value: '${all.fold<int>(0, (a, p) => a + p.stock)}'),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: ChipRow(
                  children: [
                    for (final k in const ['All', 'Low', 'Out']) PChip(k, selected: f == k, onTap: () => setState(() => _f = k)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: StaffSearch(controller: _q, hint: 'Search products', onChanged: (_) => setState(() {})),
              ),
              if (async.isLoading && !async.hasValue)
                const Skeleton(heights: [64, 64, 64])
              else if (list.isEmpty)
                EmptyState(icon: L.circleCheck, title: f == 'All' ? 'No products' : 'Stock looks good', body: f == 'All' ? 'Products appear here once added.' : 'Nothing is low or out of stock.')
              else
                for (final p in list)
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: c.border)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.titleSm.copyWith(color: c.fg1),
                              ),
                              if (p.hasVariations)
                                Text(
                                  p.plans.map((v) => v.stock == null ? v.name : '${v.name}: ${v.stock}').join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.bodySm.copyWith(color: c.fg2),
                                ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text(p.category, style: T.bodySm.copyWith(color: c.fg3)),
                                  const SizedBox(width: 6),
                                  StockBadge(p.stock),
                                  if (!p.visible) ...[const SizedBox(width: 6), Tag('Inactive', tone: c.refunded)],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (admin && !p.hasVariations) ...[
                          SizedBox(
                            width: 64,
                            child: PField(
                              controller: _edits.putIfAbsent(p.id, () => TextEditingController(text: '${p.stock}')),
                              height: 44,
                              keyboard: TextInputType.number,
                              formatters: [FilteringTextInputFormatter.digitsOnly],
                            ),
                          ),
                          const SizedBox(width: 6),
                          _saved.contains(p.id)
                              ? SizedBox(
                                  width: 64,
                                  height: 44,
                                  child: Icon(L.circleCheck, color: c.success, semanticLabel: 'Saved'),
                                )
                              : Btn('Save', kind: BtnKind.dark, height: 44, expand: false, padding: 12, radius: R.md, onTap: () => _saveInline(p)),
                        ] else
                          Btn('Restock', kind: BtnKind.outline, height: 40, expand: false, padding: 14, radius: R.full, textStyle: T.labelLg, onTap: () => showRestock(context, p)),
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

/// MG-18 Restock sheet (per variation when variations track stock).
Future<void> showRestock(BuildContext context, Product p) => showPSheet(
  context,
  title: 'Restock',
  builder: (_) => _Restock(product: p),
);

class _Restock extends ConsumerStatefulWidget {
  const _Restock({required this.product});
  final Product product;
  @override
  ConsumerState<_Restock> createState() => _RestockState();
}

class _RestockState extends ConsumerState<_Restock> {
  late final _total = TextEditingController(text: '${widget.product.stock}');
  late final _vars = [for (final v in widget.product.plans) TextEditingController(text: '${v.stock ?? 0}')];
  bool _busy = false;
  String? _err;

  bool get _perVariation => widget.product.hasVariations && widget.product.plans.any((v) => v.stock != null);

  void _bump(TextEditingController t, int d) => setState(() => t.text = '${((int.tryParse(t.text) ?? 0) + d).clamp(0, 99999)}');

  Future<void> _save() async {
    final p = widget.product;
    int? total;
    List<Plan>? plans;
    if (_perVariation) {
      final vals = [for (final t in _vars) int.tryParse(t.text)];
      if (vals.any((v) => v == null || v < 0)) return setState(() => _err = 'Enter whole numbers, 0 or more.');
      plans = [for (final (i, v) in p.plans.indexed) Plan(id: v.id, name: v.name, price: v.price, cost: v.cost, stock: vals[i], raw: v.raw)];
      total = vals.fold<int>(0, (a, v) => a + v!);
    } else {
      total = int.tryParse(_total.text);
      if (total == null || total < 0) return setState(() => _err = 'Enter a whole number, 0 or more.');
    }
    setState(() => _busy = true);
    try {
      await ref.read(staffRepoProvider).setStock(p, total, plans: plans);
      ref.invalidate(staffProductsProvider);
      if (mounted) {
        Navigator.pop(context);
        snack(context, 'Stock saved · ${p.name}: $total');
      }
    } on AppError catch (e) {
      if (mounted) setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(TextEditingController t, String label) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: T.labelLg.copyWith(color: c.fg2)),
        const SizedBox(height: 6),
        Row(
          children: [
            IconBtn(L.minus, label: 'Decrease', bg: c.surface2, onTap: () => _bump(t, -1)),
            const SizedBox(width: 8),
            Expanded(
              child: PField(controller: t, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly], onChanged: (_) => setState(() => _err = null)),
            ),
            const SizedBox(width: 8),
            IconBtn(L.plus, label: 'Increase', bg: c.surface2, onTap: () => _bump(t, 1)),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final d in const [5, 10, 25]) PChip('+$d', selected: false, onTap: () => _bump(t, d)),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final p = widget.product;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(p.name, style: T.titleMd.copyWith(color: c.fg1)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.lg)),
            child: Row(
              children: [
                Text('Current stock', style: T.bodyMd.copyWith(color: c.fg2)),
                const Spacer(),
                Text('${p.stock}', style: T.priceXl.copyWith(color: p.stock == 0 ? c.error : c.fg1)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_perVariation)
            for (final (i, v) in p.plans.indexed) Padding(padding: const EdgeInsets.only(bottom: 16), child: _field(_vars[i], v.name))
          else
            _field(_total, 'New stock'),
          if (_err != null) ...[const SizedBox(height: 12), AlertBanner(_err!)],
          const SizedBox(height: 20),
          Btn('Save stock', loading: _busy, glow: false, onTap: _save),
        ],
      ),
    );
  }
}

/// MG-19 as a pushed route from More.
class CatalogueRoute extends StatelessWidget {
  const CatalogueRoute({super.key});
  @override
  Widget build(BuildContext context) => const StaffProductsScreen(readOnly: true, asTab: false);
}

/// Inventory as a pushed route (admin More menu, dashboard).
class InventoryRoute extends StatelessWidget {
  const InventoryRoute({super.key, this.restockId});
  final String? restockId;
  @override
  Widget build(BuildContext context) => Screen(child: InventoryScreen(restockId: restockId));
}
