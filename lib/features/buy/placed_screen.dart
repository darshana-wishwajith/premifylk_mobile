import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/ui.dart';
import '../shell.dart';

/// CU-30 Order placed.
class PlacedScreen extends ConsumerWidget {
  const PlacedScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final user = ref.watch(userProvider);
    final order = ref.watch(orderProvider(orderId)).value;
    final wa = order?.customerWhatsapp ?? user?.whatsapp ?? '';
    final steps = [
      ('We verify your payment', 'Usually within 30 minutes, 8am–10pm'),
      ('We activate your subscription', "You'll see the status change in My orders"),
      ('Details sent to email and WhatsApp', '${user?.email ?? ''}${wa.isEmpty ? '' : ' · +94 ${waPretty(wa)}'}'),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/home');
      },
      child: Screen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
                children: [
                  const Center(child: _Burst()),
                  const SizedBox(height: 16),
                  Text(
                    'Order placed!',
                    textAlign: TextAlign.center,
                    style: T.headlineSm.copyWith(color: c.fg1),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Thanks, ${user?.firstName ?? 'there'}. We've received your slip.",
                    textAlign: TextAlign.center,
                    style: T.bodyMd.copyWith(color: c.fg2),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Pressable(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: orderNo(orderId)));
                        snack(context, 'Order number copied');
                      },
                      semanticLabel: 'Copy order number',
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(R.full),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('#${orderNo(orderId)}', style: T.monoMd.copyWith(color: c.fg1)),
                            const SizedBox(width: 8),
                            Icon(L.copy, size: 14, color: c.fg2),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  PCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('What happens next', style: T.titleSm.copyWith(color: c.fg1)),
                        const SizedBox(height: 12),
                        for (final (i, (t, s)) in steps.indexed)
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Column(
                                  children: [
                                    Container(
                                      width: 28,
                                      height: 28,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(shape: BoxShape.circle, color: i == 0 ? c.primary : c.surface2),
                                      child: Text('${i + 1}', style: T.labelMd.copyWith(color: i == 0 ? c.onPrimary : c.fg2)),
                                    ),
                                    if (i < 2)
                                      Expanded(
                                        child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 4), constraints: const BoxConstraints(minHeight: 16), color: c.border),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 4, bottom: 14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(t, style: T.labelLg.copyWith(color: c.fg1)),
                                        Text(s, style: T.bodySm.copyWith(color: c.fg2)),
                                      ],
                                    ),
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Btn(
                    'Track my order',
                    onTap: () {
                      context.go('/orders');
                      context.push('/order/$orderId');
                    },
                  ),
                  const SizedBox(height: 4),
                  Btn('Continue shopping', kind: BtnKind.text, height: 48, onTap: () => context.go('/home')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Success check with amber confetti.
class _Burst extends StatefulWidget {
  const _Burst();
  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..forward();
  static const _bits = [
    (18.0, 20.0, 8.0, 14.0, Palette.amber300, .35, 0),
    (40.0, 70.0, 6.0, 10.0, Palette.amber500, -.52, 60),
    (62.0, 8.0, 10.0, 6.0, Palette.amber400, .78, 120),
    (150.0, 14.0, 8.0, 12.0, Palette.amber500, -.26, 40),
    (172.0, 60.0, 6.0, 10.0, Palette.amber300, 1.05, 100),
    (136.0, 90.0, 10.0, 6.0, Palette.amber600, .17, 160),
    (28.0, 100.0, 6.0, 6.0, Palette.amber400, 0.0, 200),
    (180.0, 100.0, 8.0, 8.0, Palette.amber200, .52, 80),
    (96.0, 0.0, 6.0, 10.0, Palette.amber300, -.78, 140),
    (110.0, 108.0, 8.0, 6.0, Palette.amber500, .44, 180),
  ];

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      width: 200,
      height: 120,
      child: AnimatedBuilder(
        animation: _a,
        builder: (_, _) {
          final t = _a.value * 800;
          return Stack(
            alignment: Alignment.center,
            children: [
              for (final (x, y, w, h, col, r, d) in _bits)
                Builder(
                  builder: (_) {
                    final v = Motion.emphasized.transform(((t - d) / 600).clamp(0, 1));
                    return Positioned(
                      left: x,
                      top: y + 12 * (1 - v),
                      child: Opacity(
                        opacity: (v / .6).clamp(0, 1),
                        child: Transform.rotate(
                          angle: r * v,
                          child: Transform.scale(
                            scale: .4 + .6 * v,
                            child: Container(
                              width: w,
                              height: h,
                              decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(2)),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              Transform.scale(
                scale: .6 + .4 * Motion.emphasized.transform((t / 400).clamp(0, 1)),
                child: Well(L.check, size: 96, iconSize: 48, bg: c.successContainer, fg: c.success),
              ),
            ],
          );
        },
      ),
    );
  }
}
