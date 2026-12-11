import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/staff_backend.dart';
import '../../state/app_state.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'orders_screens.dart';
import 'staff_common.dart';
import 'staff_state.dart';

class _Line {
  _Line(this.product, this.plan, this.price, this.cost, this.qty);
  final Product product;
  final Plan plan;
  final TextEditingController price, cost;
  int qty;
  num get unit => num.tryParse(price.text) ?? 0;
  OrderItem toItem() => OrderItem(
    productId: product.id,
    name: product.plans.length > 1 || plan.name != 'Standard' ? '${product.name} - ${plan.name}' : product.name,
    price: unit,
    qty: qty,
    raw: {'cost': num.tryParse(cost.text) ?? 0, 'duration': plan.name, 'type': product.ownership.isEmpty ? 'Private' : product.ownership, 'productId': product.id},
  );
}

/// AD-18 New manual order (WhatsApp / Facebook orders in under a minute).
class ManualOrderScreen extends ConsumerStatefulWidget {
  const ManualOrderScreen({super.key});
  @override
  ConsumerState<ManualOrderScreen> createState() => _ManualOrderScreenState();
}

class _ManualOrderScreenState extends ConsumerState<ManualOrderScreen> {
  final _name = TextEditingController(), _wa = TextEditingController(), _email = TextEditingController(), _override = TextEditingController();
  String _source = 'WhatsApp', _method = 'bank_transfer', _status = 'paid';
  final _lines = <_Line>[];
  String? _slipPath, _slipName;
  bool _busy = false;
  final _err = <String, String>{};

  num get _subtotal => _lines.fold<num>(0, (a, l) => a + l.unit * l.qty);
  num get _total => num.tryParse(_override.text) ?? _subtotal;

  void _lookup() {
    final d = waDigits(_wa.text);
    if (d.length < 9) return snack(context, 'Enter the full WhatsApp number first');
    final list = ref.read(staffCustomersProvider).value ?? const <Customer>[];
    final cu = list.where((c) => waDigits(c.whatsapp) == d).firstOrNull;
    if (cu == null) return snack(context, 'No customer with that number yet');
    setState(() {
      _name.text = cu.name;
      _email.text = cu.email;
    });
    snack(context, 'Filled from ${cu.name}');
  }

  Future<void> _addProduct() async {
    final r = await showProductPicker(context);
    if (r == null) return;
    setState(() => _lines.add(_Line(r.$1, r.$2, TextEditingController(text: '${r.$3.round()}'), TextEditingController(text: '${r.$2.cost.round()}'), r.$4)));
  }

  Future<void> _save() async {
    _err.clear();
    if (_name.text.trim().isEmpty) _err['name'] = 'Add the customer name';
    if (_wa.text.trim().isEmpty && _email.text.trim().isEmpty) _err['contact'] = 'Add a WhatsApp number or an email';
    if (_wa.text.trim().isNotEmpty && !waValid(_wa.text)) _err['wa'] = 'Enter a 9-digit mobile number starting with 7';
    if (_email.text.trim().isNotEmpty && !isEmail(_email.text)) _err['email'] = 'Enter a valid email';
    if (_lines.isEmpty) _err['items'] = 'Add at least one product';
    for (final l in _lines) {
      final s = l.plan.stock ?? l.product.stock;
      if (l.qty > s) _err['items'] = 'Only $s of ${l.product.name} in stock';
    }
    if (_err.isNotEmpty) return setState(() {});
    setState(() => _busy = true);
    try {
      String? slip;
      if (_slipPath != null) slip = await ref.read(staffRepoProvider).uploadSlipForOrder(_slipPath!, _slipName!);
      final o = await ref
          .read(staffRepoProvider)
          .createManualOrder(
            name: _name.text,
            email: _email.text.trim().isEmpty ? '${waDigits(_wa.text)}@whatsapp.premifylk.com' : _email.text.trim(),
            whatsapp: _wa.text.trim().isEmpty ? '' : waE164(_wa.text),
            source: _source.toLowerCase(),
            paymentMethod: _method,
            status: _status,
            items: [for (final l in _lines) l.toItem()],
            amount: _total,
            slipId: slip,
            by: ref.read(userProvider)!,
          );
      ref.invalidate(staffOrdersProvider);
      if (mounted) context.pushReplacement('/staff/order-saved/${o.id}');
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      bottom: StickyBar(
        child: Btn('Confirm order · ${rs(_total)}', loading: _busy, onTap: _save),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'New manual order'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                SectionCard(
                  title: 'Customer',
                  children: [
                    Text('Source', style: T.labelLg.copyWith(color: c.fg2)),
                    const SizedBox(height: 6),
                    Segmented<String>(options: const ['WhatsApp', 'Facebook', 'Other'], value: _source, onChanged: (v) => setState(() => _source = v)),
                    const SizedBox(height: 14),
                    PField(label: 'Name', controller: _name, error: _err['name']),
                    const SizedBox(height: 14),
                    PField(
                      label: 'WhatsApp',
                      prefix: '+94',
                      controller: _wa,
                      keyboard: TextInputType.phone,
                      error: _err['wa'] ?? _err['contact'],
                      suffix: TextButton(onPressed: _lookup, child: const Text('Look up')),
                    ),
                    const SizedBox(height: 14),
                    PField(label: 'Email', labelTrailing: '(optional)', controller: _email, keyboard: TextInputType.emailAddress, error: _err['email'], helper: 'WhatsApp or email is required'),
                  ],
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Items',
                  trailing: LinkBtn('Add product', height: 36, onTap: _addProduct),
                  children: [
                    if (_lines.isEmpty) Text(_err['items'] ?? 'No products yet.', style: T.bodySm.copyWith(color: _err['items'] != null ? c.error : c.fg2)),
                    for (final (i, l) in _lines.indexed)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                ProductArt(product: l.product, size: 40, fontSize: 12, radius: R.sm),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(l.product.name, style: T.labelLg.copyWith(color: c.fg1)),
                                      Text(l.plan.name, style: T.bodySm.copyWith(color: c.fg2)),
                                    ],
                                  ),
                                ),
                                IconBtn(L.trash2, label: 'Remove ${l.product.name}', size: 18, color: c.fg2, onTap: () => setState(() => _lines.removeAt(i))),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: PField(
                                    label: 'Unit price',
                                    controller: l.price,
                                    height: 44,
                                    keyboard: TextInputType.number,
                                    formatters: [FilteringTextInputFormatter.digitsOnly],
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PField(label: 'Cost', controller: l.cost, height: 44, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Qty', style: T.labelLg.copyWith(color: c.fg2)),
                                    const SizedBox(height: 6),
                                    Container(
                                      height: 44,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(R.md),
                                        border: Border.all(color: c.borderStrong),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconBtn(L.minus, label: 'Decrease', dimension: 36, size: 16, onTap: l.qty > 1 ? () => setState(() => l.qty--) : null),
                                          Text('${l.qty}', style: T.labelLg.copyWith(color: c.fg1)),
                                          IconBtn(L.plus, label: 'Increase', dimension: 36, size: 16, onTap: l.qty < (l.plan.stock ?? l.product.stock) ? () => setState(() => l.qty++) : null),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    if (_lines.isNotEmpty && _err['items'] != null) Text(_err['items']!, style: T.bodySm.copyWith(color: c.error)),
                  ],
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Payment',
                  children: [
                    Text('Method', style: T.labelLg.copyWith(color: c.fg2)),
                    const SizedBox(height: 6),
                    Segmented<String>(
                      options: const ['bank_transfer', 'cash'],
                      value: _method,
                      labels: const {'bank_transfer': 'Bank transfer', 'cash': 'Cash'},
                      onChanged: (v) => setState(() => _method = v),
                    ),
                    const SizedBox(height: 14),
                    Text('Status', style: T.labelLg.copyWith(color: c.fg2)),
                    const SizedBox(height: 6),
                    Segmented<String>(
                      options: const ['paid', 'processing', 'pending'],
                      value: _status,
                      labels: const {'paid': 'Paid', 'processing': 'Verified', 'pending': 'Pending'},
                      onChanged: (v) => setState(() => _status = v),
                    ),
                    if (_method == 'bank_transfer') ...[
                      const SizedBox(height: 14),
                      _slipPath == null
                          ? Btn(
                              'Upload slip',
                              kind: BtnKind.outline,
                              icon: L.upload,
                              height: 48,
                              onTap: () async {
                                final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 2400);
                                if (x != null) {
                                  setState(() {
                                    _slipPath = x.path;
                                    _slipName = x.name;
                                  });
                                }
                              },
                            )
                          : Row(
                              children: [
                                Icon(L.image, color: c.success),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _slipName!,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.labelLg.copyWith(color: c.fg1),
                                  ),
                                ),
                                IconBtn(L.x, label: 'Remove slip', size: 18, onTap: () => setState(() => _slipPath = null)),
                              ],
                            ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Total',
                  children: [
                    kv(context, 'Subtotal', rs(_subtotal)),
                    const SizedBox(height: 8),
                    PField(
                      label: 'Final amount',
                      labelTrailing: '(optional, e.g. discount)',
                      controller: _override,
                      keyboard: TextInputType.number,
                      formatters: [FilteringTextInputFormatter.digitsOnly],
                      hint: '${_subtotal.round()}',
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// AD-19 Product picker. Returns (product, plan, unit price, qty).
Future<(Product, Plan, num, int)?> showProductPicker(BuildContext context) => showPSheet<(Product, Plan, num, int)>(context, title: 'Add product', builder: (_) => const _Picker());

class _Picker extends ConsumerStatefulWidget {
  const _Picker();
  @override
  ConsumerState<_Picker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_Picker> {
  final _q = TextEditingController();
  Product? _p;
  int _plan = 0, _qty = 1;
  final _price = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final all = ref.watch(staffProductsProvider).value ?? const <Product>[];
    if (_p != null) {
      final p = _p!;
      final plan = p.planAt(_plan);
      final stock = plan.stock ?? p.stock;
      final over = _qty > stock;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconBtn(L.arrowLeft, label: 'Back to list', onTap: () => setState(() => _p = null)),
                Expanded(
                  child: Text(p.name, style: T.titleMd.copyWith(color: c.fg1)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Option', style: T.labelLg.copyWith(color: c.fg2)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, pl) in p.plans.indexed)
                  PChip(
                    '${pl.name} · ${rs(pl.price)}',
                    selected: _plan == i,
                    onTap: () => setState(() {
                      _plan = i;
                      _price.text = '${pl.price.round()}';
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            PField(label: 'Unit price (Rs.)', controller: _price, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
            const SizedBox(height: 14),
            Row(
              children: [
                Text('Quantity', style: T.labelLg.copyWith(color: c.fg2)),
                const Spacer(),
                IconBtn(L.minus, label: 'Decrease', bg: c.surface2, onTap: _qty > 1 ? () => setState(() => _qty--) : null),
                SizedBox(
                  width: 40,
                  child: Text(
                    '$_qty',
                    textAlign: TextAlign.center,
                    style: T.titleSm.copyWith(color: c.fg1),
                  ),
                ),
                IconBtn(L.plus, label: 'Increase', bg: c.surface2, onTap: () => setState(() => _qty++)),
              ],
            ),
            if (over) ...[const SizedBox(height: 8), AlertBanner('Not enough stock – only $stock available.')],
            const SizedBox(height: 20),
            Btn('Add', glow: false, onTap: over ? null : () => Navigator.pop(context, (p, plan, num.tryParse(_price.text) ?? plan.price, _qty))),
          ],
        ),
      );
    }
    final q = _q.text.trim().toLowerCase();
    final list = all.where((p) => q.isEmpty || p.name.toLowerCase().contains(q)).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: StaffSearch(controller: _q, hint: 'Search products', onChanged: (_) => setState(() {})),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              for (final p in list)
                Opacity(
                  opacity: p.stock == 0 ? .5 : 1,
                  child: ListTile(
                    enabled: p.stock > 0,
                    leading: ProductArt(product: p, size: 44, fontSize: 12, radius: R.sm),
                    title: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.labelLg.copyWith(color: c.fg1),
                    ),
                    subtitle: Text(p.stock == 0 ? 'Out of stock' : '${p.stock} in stock · ${rs(p.minPrice)}', style: T.bodySm.copyWith(color: p.stock == 0 ? c.error : c.fg2)),
                    trailing: p.visible ? null : Tag('Inactive', tone: c.refunded),
                    onTap: () => setState(() {
                      _p = p;
                      _plan = 0;
                      _qty = 1;
                      _price.text = '${p.plans.first.price.round()}';
                    }),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// AD-20 Manual order saved.
class OrderSavedScreen extends ConsumerWidget {
  const OrderSavedScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final o = ref.watch(staffOrderProvider(id));
    final warnings = ref.read(staffRepoProvider).lastManualOrderWarnings;
    return Screen(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 40),
            Center(
              child: Well(L.check, size: 96, iconSize: 48, bg: c.successContainer, fg: c.success),
            ),
            const SizedBox(height: 16),
            Text(
              'Order #${orderNo(id)} created',
              textAlign: TextAlign.center,
              style: T.headlineSm.copyWith(color: c.fg1),
            ),
            const SizedBox(height: 20),
            if (o != null)
              PCard(
                child: Column(
                  children: [
                    kv(context, 'Customer', o.customerName),
                    kv(context, 'Items', o.items.map((i) => '${i.productName} ×${i.qty}').join(', ')),
                    kv(context, 'Total', rs(o.amount), bold: true),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Text('Status', style: T.bodyMd.copyWith(color: c.fg2)),
                          const Spacer(),
                          StaffStatusBadge(o.status),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (warnings.isNotEmpty) ...[
              const SizedBox(height: 12),
              AlertBanner(
                'Saved, but these fields were skipped because the database is missing them: ${warnings.join(', ')}. Run Admin → Setup on the web.',
                kind: BannerKind.pending,
                icon: L.triangleAlert,
              ),
            ],
            const Spacer(),
            Btn('View order', glow: false, onTap: () => context.pushReplacement('/staff/order/$id')),
            const SizedBox(height: 8),
            Btn(
              'Send invoice on WhatsApp',
              kind: BtnKind.outline,
              icon: L.messageCircle,
              onTap: o == null || o.customerWhatsapp.isEmpty
                  ? null
                  : () => whatsApp(
                      o.customerWhatsapp,
                      'Hi ${o.customerName}, thanks for your order #${o.number} with Premify LK.\n${o.items.map((i) => '• ${i.name} ×${i.qty} – ${rs(i.total)}').join('\n')}\nTotal: ${rs(o.amount)}',
                    ),
            ),
            const SizedBox(height: 4),
            Btn('Create another', kind: BtnKind.text, height: 48, onTap: () => context.pushReplacement('/staff/new-order')),
          ],
        ),
      ),
    );
  }
}
