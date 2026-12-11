import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'cart_screen.dart';

const _maxSlipBytes = 10 * 1024 * 1024;

class _Slip {
  _Slip({required this.name, required this.path, required this.bytes, required this.pdf});
  final String name, path;
  final int bytes;
  final bool pdf;
  String? fileId;
  double progress = 0;
  bool get uploading => fileId == null;
  String get size => bytes >= 1024 * 1024 ? '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB' : '${(bytes / 1024).round()} KB';
}

/// CU-27 Checkout · details and CU-28 Checkout · payment (3 short steps).
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});
  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  int _step = 0;
  late final _name = TextEditingController(text: ref.read(userProvider)?.name ?? '');
  late final _wa = TextEditingController(text: waPretty(ref.read(userProvider)?.whatsapp ?? ''));
  bool _prefilled = false;
  bool _sumOpen = false, _placing = false;
  _Slip? _slip;
  String? _slipErr;

  @override
  void dispose() {
    final s = _slip;
    // An uploaded slip that never became an order is cleaned up.
    if (s?.fileId != null && !_placing) ref.read(orderRepoProvider).deleteSlip(s!.fileId!);
    super.dispose();
  }

  void _copy(String what, String value) {
    Clipboard.setData(ClipboardData(text: value));
    snack(context, '$what copied', bottom: 92);
  }

  Future<void> _pick(String kind) async {
    Navigator.pop(context);
    String? path, name;
    int bytes = 0;
    try {
      if (kind == 'pdf') {
        final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf']);
        if (files.isEmpty || files.first.path == null) return;
        (path, name, bytes) = (files.first.path, files.first.name, await files.first.xFile.length());
      } else {
        final x = await ImagePicker().pickImage(source: kind == 'camera' ? ImageSource.camera : ImageSource.gallery, imageQuality: 85, maxWidth: 2400);
        if (x == null) return;
        (path, name, bytes) = (x.path, x.name, await x.length());
      }
    } catch (_) {
      return setState(() => _slipErr = "We couldn't open that file. Try another photo or a PDF.");
    }
    final ext = name.split('.').last.toLowerCase();
    if (!const ['jpg', 'jpeg', 'png', 'webp', 'heic', 'pdf'].contains(ext)) {
      return setState(() => _slipErr = "That file type isn't supported. Use a photo, image or PDF.");
    }
    if (bytes > _maxSlipBytes) {
      return setState(() => _slipErr = 'That file is larger than 10 MB. Try a smaller photo or a PDF.');
    }
    final slip = _Slip(name: name, path: path!, bytes: bytes, pdf: ext == 'pdf');
    setState(() {
      _slip = slip;
      _slipErr = null;
    });
    try {
      final id = await ref
          .read(orderRepoProvider)
          .uploadSlip(
            userId: ref.read(userProvider)!.id,
            path: slip.path,
            filename: slip.name,
            onProgress: (p) {
              if (mounted && _slip == slip) setState(() => slip.progress = p);
            },
          );
      if (!mounted || _slip != slip) {
        ref.read(orderRepoProvider).deleteSlip(id);
        return;
      }
      setState(() => slip.fileId = id);
      snack(context, 'Slip uploaded', bottom: 92);
    } on AppError catch (e) {
      if (mounted && _slip == slip) {
        setState(() {
          _slip = null;
          _slipErr = '${e.message} Tap to try again.';
        });
      }
    }
  }

  void _removeSlip() {
    final id = _slip?.fileId;
    if (id != null) ref.read(orderRepoProvider).deleteSlip(id);
    setState(() => _slip = null);
  }

  Future<void> _place(List<ResolvedLine> lines) async {
    final user = ref.read(userProvider);
    if (user == null || _slip?.fileId == null) return;
    setState(() => _placing = true);
    try {
      final order = await ref.read(orderRepoProvider).placeOrder(user: user, name: _name.text, whatsapp: waE164(_wa.text), items: [for (final l in lines) l.toItem()], slipId: _slip!.fileId!);
      if (user.whatsapp != waE164(_wa.text)) {
        try {
          ref.read(sessionProvider.notifier).set(await ref.read(authRepoProvider).updateProfile(name: user.name, whatsapp: waE164(_wa.text), prefs: user.prefs));
        } catch (_) {}
      }
      ref.read(cartProvider.notifier).clear();
      ref.invalidate(myOrdersProvider);
      if (mounted) context.go('/placed/${order.id}');
    } on AppError catch (e) {
      if (mounted) {
        setState(() => _placing = false);
        snack(context, e.message, bottom: 92);
      }
    }
  }

  void _openUpload() {
    showPSheet(
      context,
      title: 'Add payment slip',
      builder: (ctx) {
        final c = ctx.c;
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (kind, icon, t, s) in const [
                ('camera', L.camera, 'Take a photo', 'Photograph the paper slip'),
                ('gallery', L.image, 'Choose from gallery', 'Screenshot from your banking app'),
                ('pdf', L.fileText, 'Upload PDF', "Your bank's e-receipt"),
              ])
                InkWell(
                  borderRadius: BorderRadius.circular(R.lg),
                  onTap: () => _pick(kind),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 64),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          Well(icon, size: 44, iconSize: 20, fg: c.fg1),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t, style: T.titleSm.copyWith(color: c.fg1)),
                                Text(s, style: T.bodySm.copyWith(color: c.fg2)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final user = ref.watch(userProvider);
    if (user != null && !_prefilled) {
      _prefilled = true;
      if (_name.text.isEmpty) _name.text = user.name;
      if (_wa.text.isEmpty) _wa.text = waPretty(user.whatsapp);
    }
    final lines = ref.watch(resolvedCartProvider).where((l) => !l.unavailable).toList();
    final total = lines.fold<num>(0, (a, l) => a + l.total);
    final qty = lines.fold<int>(0, (a, l) => a + l.qty);
    final waOk = waValid(_wa.text);
    final waBad = waInvalid(_wa.text);

    final (String label, VoidCallback? act, String? hint) = _step == 0
        ? ('Continue to payment', waOk && _name.text.trim().isNotEmpty ? () => setState(() => _step = 1) : null, !waOk ? 'Add a valid WhatsApp number to continue' : null)
        : (
            _placing ? 'Placing order…' : 'Place order · ${rs(total)}',
            _slip?.fileId != null && !_placing ? () => _place(lines) : null,
            _slip == null ? 'Upload your payment slip to place the order' : (_slip!.uploading ? 'Uploading slip…' : null),
          );

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step == 1) setState(() => _step = 0);
      },
      child: Screen(
        bottom: StickyBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Btn(label, loading: _placing, onTap: act),
              if (hint != null) ...[
                const SizedBox(height: 6),
                Text(
                  hint,
                  textAlign: TextAlign.center,
                  style: T.bodySm.copyWith(color: c.fg2),
                ),
              ],
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TopBar(title: 'Checkout', onBack: () => _step == 1 ? setState(() => _step = 0) : context.pop()),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _Steps(active: _step),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  if (_step == 0) ...[
                    PCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Who is this order for?', style: T.titleSm.copyWith(color: c.fg1)),
                          const SizedBox(height: 16),
                          PField(label: 'Full name', controller: _name, autofill: const [AutofillHints.name], onChanged: (_) => setState(() {})),
                          const SizedBox(height: 16),
                          LockedField(label: 'Account email', value: user?.email ?? ''),
                          const SizedBox(height: 16),
                          PField(
                            label: 'WhatsApp number',
                            prefix: '+94',
                            controller: _wa,
                            keyboard: TextInputType.phone,
                            autofill: const [AutofillHints.telephoneNumberNational],
                            onChanged: (_) => setState(() {}),
                            error: waBad ? 'Enter a 9-digit mobile number starting with 7' : null,
                            helper: waOk ? "We'll send your login details here" : 'We send your login details here, e.g. 77 123 4567',
                            helperColor: waOk ? c.success : null,
                            suffix: waOk
                                ? Padding(
                                    padding: const EdgeInsets.only(right: 14),
                                    child: Icon(L.check, size: 18, color: c.success),
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    PCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          InkWell(
                            onTap: () => setState(() => _sumOpen = !_sumOpen),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 56),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text.rich(
                                        TextSpan(
                                          text: 'Order summary',
                                          style: T.titleSm.copyWith(color: c.fg1),
                                          children: [
                                            TextSpan(
                                              text: ' · $qty items',
                                              style: T.bodySm.copyWith(color: c.fg2),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Text(rs(total), style: T.titleSm.copyWith(color: c.fg1)),
                                    const SizedBox(width: 12),
                                    AnimatedRotation(
                                      turns: _sumOpen ? .5 : 0,
                                      duration: Motion.medium,
                                      child: Icon(L.chevronDown, size: 18, color: c.fg2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          AnimatedSize(
                            duration: Motion.medium,
                            child: !_sumOpen
                                ? const SizedBox(width: double.infinity)
                                : Padding(
                                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                    child: Column(
                                      children: [
                                        for (final l in lines)
                                          Padding(
                                            padding: const EdgeInsets.only(bottom: 10),
                                            child: Row(
                                              children: [
                                                ProductArt(product: l.product!, size: 36, radius: R.sm, fontSize: 11),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Text.rich(
                                                    TextSpan(
                                                      text: l.product!.name,
                                                      style: T.bodyMd.copyWith(color: c.fg1),
                                                      children: [
                                                        TextSpan(
                                                          text: ' · ${l.plan!.name} × ${l.qty}',
                                                          style: TextStyle(color: c.fg2),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                Text(rs(l.total), style: T.labelLg.copyWith(color: c.fg1)),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(R.xl)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Transfer exactly', style: T.labelMd.copyWith(color: c.onPrimaryContainer)),
                                Text(rs(total), style: T.priceXl.copyWith(color: c.fg1)),
                              ],
                            ),
                          ),
                          Btn('Copy', icon: L.copy, kind: BtnKind.outline, height: 40, expand: false, padding: 14, radius: R.full, onTap: () => _copy('Amount', total.round().toString())),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    PCard(
                      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 12, bottom: 4),
                            child: Text('Bank details', style: T.titleSm.copyWith(color: c.fg1)),
                          ),
                          for (final (i, (k, v, mono)) in const [
                            ('Bank', Env.bankName, false),
                            ('Branch', Env.bankBranch, false),
                            ('Account name', Env.bankAccountName, false),
                            ('Account number', Env.bankAccountNumber, true),
                          ].indexed)
                            Container(
                              constraints: const BoxConstraints(minHeight: 56),
                              decoration: BoxDecoration(
                                border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(k, style: T.bodySm.copyWith(color: c.fg2)),
                                        Text(v, style: (mono ? T.monoLg : T.labelLg).copyWith(color: c.fg1)),
                                      ],
                                    ),
                                  ),
                                  IconBtn(L.copy, label: 'Copy $k', size: 18, color: c.fg2, onTap: () => _copy(k, v)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text('Payment slip', style: T.titleSm.copyWith(color: c.fg1)),
                    const SizedBox(height: 12),
                    if (_slip == null)
                      Pressable(
                        onTap: _openUpload,
                        semanticLabel: 'Upload payment slip',
                        child: CustomPaint(
                          painter: _DashedBorder(color: c.borderStrong, radius: R.xl),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 132),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(R.xl)),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Well(L.upload, size: 48, iconSize: 22, bg: c.primaryContainer, fg: c.onPrimaryContainer),
                                const SizedBox(height: 8),
                                Text('Upload payment slip', style: T.titleSm.copyWith(color: c.fg1)),
                                const SizedBox(height: 4),
                                Text('Photo, image or PDF · up to 10 MB', style: T.bodySm.copyWith(color: c.fg2)),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      PCard(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(R.md),
                                  child: SizedBox.square(
                                    dimension: 56,
                                    child: _slip!.pdf
                                        ? Well(L.fileText, size: 56, iconSize: 24, shape: BoxShape.rectangle)
                                        : Image.file(
                                            File(_slip!.path),
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) => Well(L.image, size: 56, shape: BoxShape.rectangle),
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _slip!.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: T.labelLg.copyWith(color: c.fg1),
                                      ),
                                      Text(
                                        _slip!.uploading ? 'Uploading… ${(_slip!.progress * 100).round()}%' : '${_slip!.size} · Uploaded',
                                        style: T.bodySm.copyWith(color: _slip!.uploading ? c.fg2 : c.success),
                                      ),
                                    ],
                                  ),
                                ),
                                IconBtn(L.x, label: 'Remove slip', size: 18, color: c.fg2, onTap: _placing ? null : _removeSlip),
                              ],
                            ),
                            if (_slip!.uploading) ...[
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(value: _slip!.progress == 0 ? null : _slip!.progress, minHeight: 4, color: c.primary, backgroundColor: c.surface3),
                              ),
                            ],
                          ],
                        ),
                      ),
                    if (_slipErr != null) ...[const SizedBox(height: 12), GestureDetector(onTap: _openUpload, child: AlertBanner(_slipErr!))],
                    const SizedBox(height: 12),
                    const AlertBanner('Your slip is stored privately. Only our staff can see it.', kind: BannerKind.success),
                    const SizedBox(height: 12),
                    Text.rich(
                      TextSpan(
                        style: T.bodySm.copyWith(color: c.fg2),
                        children: [
                          const TextSpan(text: 'By placing this order you agree to our '),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: GestureDetector(
                              onTap: () => context.push('/legal?doc=terms'),
                              child: Text(
                                'Terms',
                                style: T.bodySm.copyWith(color: c.onPrimaryContainer, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ),
                          const TextSpan(text: ' and '),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: GestureDetector(
                              onTap: () => context.push('/legal?doc=returns'),
                              child: Text(
                                'Return policy',
                                style: T.bodySm.copyWith(color: c.onPrimaryContainer, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ),
                          const TextSpan(text: '.'),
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

class _Steps extends StatelessWidget {
  const _Steps({required this.active});
  final int active;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    const labels = ['Details', 'Payment', 'Done'];
    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < active ? c.success : (i == active ? c.primary : Colors.transparent),
              border: i > active ? Border.all(color: c.borderStrong, width: 2) : null,
            ),
            alignment: Alignment.center,
            child: i < active
                ? const Icon(L.check, size: 14, color: Palette.neutral0)
                : Text(
                    '${i + 1}',
                    style: T.labelMd.copyWith(fontWeight: FontWeight.w600, color: i == active ? c.onPrimary : c.fg3),
                  ),
          ),
          const SizedBox(width: 8),
          Text(labels[i], style: T.labelLg.copyWith(color: i <= active ? c.fg1 : c.fg3)),
          if (i < 2)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: i < active ? c.success : c.borderStrong, borderRadius: BorderRadius.circular(2)),
              ),
            ),
        ],
      ],
    );
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder({required this.color, required this.radius});
  final Color color;
  final double radius;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 6), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
