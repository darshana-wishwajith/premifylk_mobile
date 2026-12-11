import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/staff_backend.dart';
import '../../state/data_providers.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'staff_common.dart';
import 'staff_state.dart';

class _Img {
  _Img({this.id, this.path});
  String? id;
  final String? path;
  double progress = 0;
  bool failed = false;
}

/// AD-23 Add product / AD-24 Edit product (+ AD-25 variations, AD-26 images).
class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, this.id});
  final String? id;
  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  Product? _p;
  bool _loaded = false, _busy = false, _dirty = false, _visible = true;
  final _name = TextEditingController(), _desc = TextEditingController(), _price = TextEditingController(), _cost = TextEditingController(), _stock = TextEditingController(text: '0');
  final _duration = TextEditingController();
  String _category = '', _type = 'account', _ownership = 'Private';
  final _imgs = <_Img>[];
  var _plans = <Plan>[];
  final _errors = <String, String>{};

  void _load(Product p) {
    _p = p;
    _name.text = p.name;
    _desc.text = p.description;
    _price.text = '${p.price.round()}';
    _cost.text = p.costPrice == 0 ? '' : '${p.costPrice.round()}';
    _stock.text = '${p.stock}';
    _duration.text = p.duration;
    _category = p.category;
    _type = p.subscriptionType.isEmpty ? 'account' : p.subscriptionType;
    _ownership = p.ownership.toLowerCase().contains('shared') ? 'Shared' : 'Private';
    _visible = p.visible;
    _imgs
      ..clear()
      ..addAll(p.images.map((i) => _Img(id: i)));
    _plans = p.hasVariations ? [...p.plans] : [];
  }

  void _touch() => setState(() => _dirty = true);

  num get _priceN => num.tryParse(_price.text) ?? 0;
  num get _costN => num.tryParse(_cost.text) ?? 0;
  num get _margin => _priceN == 0 ? 0 : (_priceN - _costN) / _priceN * 100;

  Future<void> _addImages() async {
    final src = await showPSheet<ImageSource>(
      context,
      title: 'Add images',
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MenuRow(icon: L.camera, label: 'Take a photo', first: true, onTap: () => Navigator.pop(ctx, ImageSource.camera)),
            MenuRow(icon: L.image, label: 'Choose from gallery', onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
          ],
        ),
      ),
    );
    if (src == null) return;
    final picks = src == ImageSource.camera
        ? [await ImagePicker().pickImage(source: src, maxWidth: 1600, imageQuality: 85)].whereType<XFile>().toList()
        : await ImagePicker().pickMultiImage(maxWidth: 1600, imageQuality: 85);
    for (final x in picks) {
      if (await x.length() > 5 * 1024 * 1024) {
        if (mounted) snack(context, '${x.name} is larger than 5 MB. Pick a smaller image.');
        continue;
      }
      final img = _Img(path: x.path);
      setState(() {
        _imgs.add(img);
        _dirty = true;
      });
      _upload(img, x);
    }
  }

  Future<void> _upload(_Img img, XFile x) async {
    setState(() => img.failed = false);
    try {
      img.id = await ref
          .read(staffRepoProvider)
          .uploadProductImage(
            x.path,
            x.name,
            onProgress: (p) {
              if (mounted) setState(() => img.progress = p);
            },
          );
      if (mounted) setState(() {});
    } on AppError {
      if (mounted) setState(() => img.failed = true);
    }
  }

  Future<void> _editVariation([int? i]) async {
    final r = await showVariationEditor(context, i == null ? null : _plans[i]);
    if (r == null) return;
    setState(() {
      if (r.$2) {
        _plans.removeAt(i!);
      } else if (i == null) {
        _plans.add(r.$1);
      } else {
        _plans[i] = r.$1;
      }
      _dirty = true;
    });
  }

  Future<void> _save() async {
    _errors.clear();
    if (_name.text.trim().isEmpty) _errors['name'] = 'Add a product name';
    if (_category.isEmpty) _errors['category'] = 'Pick a category';
    if (_plans.isEmpty && _priceN <= 0) _errors['price'] = 'Add a price above 0';
    if (_plans.isEmpty && int.tryParse(_stock.text) == null) _errors['stock'] = 'Enter a whole number';
    if (_imgs.any((i) => i.id == null && !i.failed)) _errors['images'] = 'Wait for images to finish uploading';
    if (_errors.isNotEmpty) return setState(() {});
    final price = _plans.isEmpty ? _priceN : _plans.map((p) => p.price).reduce((a, b) => a < b ? a : b);
    final cost = _plans.isEmpty ? _costN : (_plans.firstWhere((p) => p.price == price).cost);
    final stock = _plans.isNotEmpty && _plans.every((p) => p.stock != null) ? _plans.fold<int>(0, (a, p) => a + p.stock!) : (int.tryParse(_stock.text) ?? 0);
    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'slug': _name.text.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), ''),
      'category': _category,
      'description': _desc.text.trim(),
      'price': price,
      'costPrice': cost,
      'margin': price == 0 ? 0 : ((price - cost) / price * 100).round(),
      'stock': stock,
      'images': [
        for (final i in _imgs)
          if (i.id != null) i.id!,
      ],
      'status': _visible ? 'active' : 'draft',
      'subscriptionType': _type,
      'subscriptionDuration': _duration.text.trim(),
      'ownership': _ownership,
      'variations': _plans.isEmpty ? '' : jsonEncode([for (final p in _plans) p.toJson()]),
    };
    setState(() => _busy = true);
    try {
      await ref.read(staffRepoProvider).saveProduct(_p?.id, data);
      ref.invalidate(staffProductsProvider);
      ref.invalidate(productsProvider);
      _dirty = false;
      if (mounted) {
        snack(context, _p == null ? 'Product added' : 'Product saved');
        context.pop();
      }
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (!await showPDialog(context, icon: L.trash2, title: 'Delete ${_p!.name}?', body: "It disappears from the store and can't be restored.", okLabel: 'Delete', danger: true)) return;
    try {
      await ref.read(staffRepoProvider).deleteProduct(_p!.id);
      ref.invalidate(staffProductsProvider);
      _dirty = false;
      if (mounted) {
        snack(context, 'Product deleted');
        context.pop();
      }
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (!_loaded && widget.id != null) {
      final list = ref.watch(staffProductsProvider).value;
      final p = list?.where((x) => x.id == widget.id).firstOrNull;
      if (p == null) {
        return Screen(
          child: Column(
            children: [
              const TopBar(title: 'Edit product'),
              Expanded(
                child: list == null ? const Loading() : const EmptyState(icon: L.package, title: 'Product not found', body: 'It may have been deleted.'),
              ),
            ],
          ),
        );
      }
      _load(p);
      _loaded = true;
    }
    final cats = {
      ...(ref.watch(staffProductsProvider).value ?? const <Product>[]).map((p) => p.category),
      ...(ref.watch(categoriesProvider).value ?? const <Category>[]).map((c) => c.name),
    }.where((s) => s.isNotEmpty).toList()..sort();
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await showPDialog(
              context,
              icon: L.circleAlert,
              title: 'Discard changes?',
              body: "Your edits to this product won't be saved.",
              okLabel: 'Discard',
              danger: true,
              cancelLabel: 'Keep editing',
            ) &&
            context.mounted) {
          _dirty = false;
          context.pop();
        }
      },
      child: Screen(
        bottom: StickyBar(
          child: Btn('Save product', loading: _busy, onTap: _save),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TopBar(title: _p == null ? 'Add product' : 'Edit product'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  if (_p != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text('Created ${dayMonthYear(_p!.createdAt)}${_p!.updatedAt == null ? '' : ' · Updated ${dayMonthYear(_p!.updatedAt!)}'}', style: T.bodySm.copyWith(color: c.fg3)),
                    ),
                  SectionCard(
                    title: 'Images',
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final (i, img) in _imgs.indexed)
                            _ImageTile(
                              img: img,
                              cover: i == 0,
                              onRemove: () => setState(() {
                                _imgs.removeAt(i);
                                _dirty = true;
                              }),
                              onMakeCover: i == 0
                                  ? null
                                  : () => setState(() {
                                      _imgs.insert(0, _imgs.removeAt(i));
                                      _dirty = true;
                                    }),
                            ),
                          InkWell(
                            onTap: _addImages,
                            borderRadius: BorderRadius.circular(R.md),
                            child: Container(
                              width: 92,
                              height: 92,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(R.md),
                                border: Border.all(color: c.borderStrong),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(L.imagePlus, color: c.fg2),
                                  const SizedBox(height: 4),
                                  Text('Add images', style: T.labelSm.copyWith(color: c.fg2)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(_errors['images'] ?? 'Images only, up to 5 MB each. Tap an image to make it the cover.', style: T.bodySm.copyWith(color: _errors['images'] != null ? c.error : c.fg3)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SectionCard(
                    title: 'Basics',
                    children: [
                      PField(label: 'Name', controller: _name, error: _errors['name'], onChanged: (_) => _touch()),
                      const SizedBox(height: 14),
                      _Dropdown(
                        label: 'Category',
                        value: _category.isEmpty ? null : _category,
                        options: {...cats, if (_category.isNotEmpty) _category}.toList(),
                        error: _errors['category'],
                        onChanged: (v) => setState(() {
                          _category = v;
                          _dirty = true;
                        }),
                        allowNew: true,
                      ),
                      const SizedBox(height: 14),
                      PField(
                        label: 'Description',
                        controller: _desc,
                        maxLines: 5,
                        formatters: [LengthLimitingTextInputFormatter(5000)],
                        helper: '${_desc.text.length} / 5,000',
                        onChanged: (_) => _touch(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_plans.isEmpty) ...[
                    SectionCard(
                      title: 'Pricing',
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: PField(
                                label: 'Price (Rs.)',
                                controller: _price,
                                keyboard: TextInputType.number,
                                formatters: [FilteringTextInputFormatter.digitsOnly],
                                error: _errors['price'],
                                onChanged: (_) => _touch(),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: PField(label: 'Cost (Rs.)', controller: _cost, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly], onChanged: (_) => _touch()),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        kv(context, 'Margin', '${_margin.round()}%', bold: true, color: _margin >= 0 ? c.success : c.error),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SectionCard(
                      title: 'Stock',
                      children: [
                        PField(
                          label: 'Quantity',
                          controller: _stock,
                          keyboard: TextInputType.number,
                          formatters: [FilteringTextInputFormatter.digitsOnly],
                          error: _errors['stock'],
                          onChanged: (_) => _touch(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  SectionCard(
                    title: 'Subscription',
                    children: [
                      _Dropdown(
                        label: 'Type',
                        value: _type,
                        options: const ['account', 'license_key', 'invite', 'gift_card'],
                        onChanged: (v) => setState(() {
                          _type = v;
                          _dirty = true;
                        }),
                      ),
                      const SizedBox(height: 14),
                      PField(label: 'Duration', controller: _duration, hint: 'e.g. 1 Month', onChanged: (_) => _touch()),
                      const SizedBox(height: 14),
                      Text('Ownership', style: T.labelLg.copyWith(color: c.fg2)),
                      const SizedBox(height: 6),
                      Segmented<String>(
                        options: const ['Shared', 'Private'],
                        value: _ownership,
                        onChanged: (v) => setState(() {
                          _ownership = v;
                          _dirty = true;
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SectionCard(
                    title: 'Variations',
                    trailing: LinkBtn('Add variation', height: 36, onTap: () => _editVariation()),
                    children: [
                      if (_plans.isEmpty) Text('No variations. Add one for plans like 1 Month / 1 Year with their own prices.', style: T.bodySm.copyWith(color: c.fg2)),
                      for (final (i, v) in _plans.indexed)
                        InkWell(
                          onTap: () => _editVariation(i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(v.name, style: T.labelLg.copyWith(color: c.fg1)),
                                ),
                                Text(rs(v.price), style: T.labelLg.copyWith(color: c.fg1)),
                                const SizedBox(width: 12),
                                Text(v.stock == null ? '—' : '${v.stock}', style: T.bodySm.copyWith(color: c.fg2)),
                                Icon(L.chevronRight, size: 18, color: c.fg3),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  PCard(
                    padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _visible,
                      activeThumbColor: c.onPrimary,
                      activeTrackColor: c.primary,
                      onChanged: (v) => setState(() {
                        _visible = v;
                        _dirty = true;
                      }),
                      title: Text('Show in store', style: T.bodyLg.copyWith(color: c.fg1)),
                      subtitle: Text(_visible ? 'Customers can see and buy it' : 'Hidden from customers', style: T.bodySm.copyWith(color: c.fg2)),
                    ),
                  ),
                  if (_p != null) ...[
                    const SizedBox(height: 12),
                    PCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Danger zone', style: T.titleSm.copyWith(color: c.error)),
                          const SizedBox(height: 4),
                          Text("Deleting removes the product from the store. Past orders keep their details.", style: T.bodySm.copyWith(color: c.fg2)),
                          const SizedBox(height: 12),
                          Btn('Delete product', kind: BtnKind.dangerText, icon: L.trash2, height: 48, onTap: _delete),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImageTile extends StatelessWidget {
  const _ImageTile({required this.img, required this.cover, required this.onRemove, this.onMakeCover});
  final _Img img;
  final bool cover;
  final VoidCallback onRemove;
  final VoidCallback? onMakeCover;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final url = img.id == null ? null : productImageUrl(img.id!);
    return GestureDetector(
      onTap: onMakeCover,
      child: SizedBox(
        width: 92,
        height: 92,
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(R.md),
              child: SizedBox.expand(
                child: img.path != null
                    ? Image.file(File(img.path!), fit: BoxFit.cover)
                    : (url != null
                          ? Image.network(
                              url,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(color: c.surface2),
                            )
                          : Container(color: c.surface2)),
              ),
            ),
            if (cover) Positioned(left: 4, top: 4, child: Tag('Cover', tone: Tone(c.onPrimary, c.primary))),
            Positioned(
              right: 2,
              top: 2,
              child: IconBtn(L.x, label: 'Remove image', dimension: 28, size: 14, bg: c.surface, onTap: onRemove),
            ),
            if (img.id == null && !img.failed)
              Positioned(
                left: 6,
                right: 6,
                bottom: 6,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(value: img.progress == 0 ? null : img.progress, minHeight: 4, color: c.primary, backgroundColor: c.surface3),
                ),
              ),
            if (img.failed)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(color: c.scrim, borderRadius: BorderRadius.circular(R.md)),
                  alignment: Alignment.center,
                  child: Text('Failed', style: T.labelMd.copyWith(color: Palette.neutral0)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Dropdown extends StatelessWidget {
  const _Dropdown({required this.label, required this.value, required this.options, required this.onChanged, this.error, this.allowNew = false});
  final String label;
  final String? value, error;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final bool allowNew;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: T.labelLg.copyWith(color: c.fg2)),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(R.lg),
          onTap: () async {
            final v = await showPSheet<String>(
              context,
              title: label,
              builder: (ctx) => ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  for (final o in options)
                    ListTile(
                      title: Text(o, style: T.bodyLg.copyWith(color: ctx.c.fg1)),
                      trailing: o == value ? Icon(L.check, color: ctx.c.primary) : null,
                      onTap: () => Navigator.pop(ctx, o),
                    ),
                  if (allowNew)
                    ListTile(
                      leading: Icon(L.plus, color: ctx.c.fg2),
                      title: Text('New category', style: T.bodyLg.copyWith(color: ctx.c.fg1)),
                      onTap: () async {
                        final t = TextEditingController();
                        final ok = await showDialog<bool>(
                          context: ctx,
                          builder: (d) => AlertDialog(
                            title: const Text('New category'),
                            content: TextField(controller: t, autofocus: true),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                              TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Add')),
                            ],
                          ),
                        );
                        if (ok == true && t.text.trim().isNotEmpty && ctx.mounted) Navigator.pop(ctx, t.text.trim());
                      },
                    ),
                ],
              ),
            );
            if (v != null) onChanged(v);
          },
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(R.lg),
              border: Border.all(color: error != null ? c.error : c.borderStrong, width: error != null ? 2 : 1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(value ?? 'Choose', style: T.bodyLg.copyWith(color: value == null ? c.fg3 : c.fg1)),
                ),
                Icon(L.chevronDown, size: 18, color: c.fg2),
              ],
            ),
          ),
        ),
        if (error != null) ...[const SizedBox(height: 6), Text(error!, style: T.bodySm.copyWith(color: c.error))],
      ],
    );
  }
}

/// AD-25 Variation editor. Returns (plan, deleted).
Future<(Plan, bool)?> showVariationEditor(BuildContext context, Plan? v) => showPSheet<(Plan, bool)>(
  context,
  title: v == null ? 'Add variation' : 'Edit variation',
  builder: (_) => _VariationEditor(plan: v),
);

class _VariationEditor extends StatefulWidget {
  const _VariationEditor({this.plan});
  final Plan? plan;
  @override
  State<_VariationEditor> createState() => _VariationEditorState();
}

class _VariationEditorState extends State<_VariationEditor> {
  late final _name = TextEditingController(text: widget.plan?.name ?? '');
  late final _price = TextEditingController(text: widget.plan == null ? '' : '${widget.plan!.price.round()}');
  late final _cost = TextEditingController(text: widget.plan == null || widget.plan!.cost == 0 ? '' : '${widget.plan!.cost.round()}');
  late final _stock = TextEditingController(text: widget.plan?.stock?.toString() ?? '');
  late final _duration = TextEditingController(text: '${widget.plan?.raw['duration'] ?? ''}');
  late final _desc = TextEditingController(text: '${widget.plan?.raw['description'] ?? ''}');
  late String _type = '${widget.plan?.raw['subscriptionType'] ?? 'Private'}';
  String? _err;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final p = num.tryParse(_price.text) ?? 0, k = num.tryParse(_cost.text) ?? 0;
    final m = p == 0 ? 0 : (p - k) / p * 100;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PField(label: 'Name', controller: _name, hint: '1 Year'),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PField(label: 'Price (Rs.)', controller: _price, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly], onChanged: (_) => setState(() {})),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PField(label: 'Cost (Rs.)', controller: _cost, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly], onChanged: (_) => setState(() {})),
              ),
            ],
          ),
          const SizedBox(height: 8),
          kv(context, 'Margin', '${m.round()}%', bold: true, color: m >= 0 ? c.success : c.error),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: PField(label: 'Stock', labelTrailing: '(optional)', controller: _stock, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PField(label: 'Duration', controller: _duration, hint: '1 Year'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text('Type', style: T.labelLg.copyWith(color: c.fg2)),
          const SizedBox(height: 6),
          Segmented<String>(options: const ['Shared', 'Private'], value: _type == 'Shared' ? 'Shared' : 'Private', onChanged: (v) => setState(() => _type = v)),
          const SizedBox(height: 14),
          PField(label: 'Description', labelTrailing: '(optional)', controller: _desc, maxLines: 2),
          if (_err != null) ...[const SizedBox(height: 12), AlertBanner(_err!)],
          const SizedBox(height: 20),
          Btn(
            'Save variation',
            glow: false,
            onTap: () {
              if (_name.text.trim().isEmpty || p <= 0) return setState(() => _err = 'Add a name and a price above 0.');
              Navigator.pop(context, (
                Plan(
                  id: widget.plan?.id ?? 'v${DateTime.now().millisecondsSinceEpoch}',
                  name: _name.text.trim(),
                  price: p,
                  cost: k,
                  stock: int.tryParse(_stock.text),
                  raw: {...?widget.plan?.raw, 'duration': _duration.text.trim(), 'subscriptionType': _type, 'description': _desc.text.trim()},
                ),
                false,
              ));
            },
          ),
          if (widget.plan != null) ...[const SizedBox(height: 8), Btn('Delete', kind: BtnKind.dangerText, icon: L.trash2, height: 48, onTap: () => Navigator.pop(context, (widget.plan!, true)))],
        ],
      ),
    );
  }
}
