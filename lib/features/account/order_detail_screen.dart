import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/data_providers.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'orders_screen.dart';

/// CU-33 Order detail: status timeline, items, payment, help.
class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final async = ref.watch(orderProvider(id));
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(
            titleWidget: Text(
              '#${orderNo(id)}',
              style: TextStyle(fontFamily: T.mono, fontWeight: FontWeight.w600, fontSize: 16, height: 1.5, color: c.fg1),
            ),
            actions: [
              IconBtn(
                L.copy,
                label: 'Copy order number',
                size: 20,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: orderNo(id)));
                  snack(context, 'Order number copied');
                },
              ),
            ],
          ),
          Expanded(
            child: async.when(
              loading: () => const Loading(),
              error: (e, _) => ErrorRetry(error: e, onRetry: () => ref.invalidate(orderProvider(id))),
              data: (o) => RefreshIndicator(
                color: c.primary,
                onRefresh: () async {
                  ref.invalidate(myOrdersProvider);
                  ref.invalidate(orderProvider(id));
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    PCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              StatusBadge(o.status, height: 28),
                              const Spacer(),
                              Text('Placed ${dayMonthYear(o.createdAt)}', style: T.bodySm.copyWith(color: c.fg3)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(statusHint(o), style: T.bodyMd.copyWith(color: c.fg2)),
                          const SizedBox(height: 16),
                          _Timeline(order: o),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    PCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Items', style: T.titleSm.copyWith(color: c.fg1)),
                          for (final i in o.items) ...[
                            const SizedBox(height: 14),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                OrderItemArt(item: i, size: 56, fontSize: 16),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Text(i.productName, style: T.titleSm.copyWith(color: c.fg1)),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(rs(i.total), style: T.labelLg.copyWith(color: c.fg1)),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text('${i.planName.isEmpty ? '' : '${i.planName} · '}Qty ${i.qty}', style: T.bodySm.copyWith(color: c.fg2)),
                                      if (o.status == OrderStatus.completed && o.subscriptionStart != null && o.subscriptionEnd != null)
                                        Container(
                                          margin: const EdgeInsets.only(top: 6),
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.sm)),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(L.calendar, size: 14, color: c.fg1),
                                              const SizedBox(width: 6),
                                              Text('${dayMonthYear(o.subscriptionStart!)} – ${dayMonthYear(o.subscriptionEnd!)}', style: T.labelMd.copyWith(color: c.fg1)),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    PCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Payment', style: T.titleSm.copyWith(color: c.fg1)),
                          const SizedBox(height: 10),
                          _row(context, 'Method', 'Bank transfer'),
                          const SizedBox(height: 10),
                          _row(context, 'Total paid', rs(o.amount), bold: true),
                          if (o.refundedAmount > 0) ...[const SizedBox(height: 10), _row(context, 'Refunded', '− ${rs(o.refundedAmount)}', color: c.refunded.fg, bold: true)],
                          const SizedBox(height: 14),
                          Btn('View slip', kind: BtnKind.outline, icon: L.image, height: 48, onTap: o.paymentSlipId == null ? null : () => context.push('/order/${o.id}/slip')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    PCard(
                      color: c.surface2,
                      border: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Need help with this order?', style: T.titleSm.copyWith(color: c.fg1)),
                          Text('We reply on WhatsApp within minutes, 8am–10pm.', style: T.bodySm.copyWith(color: c.fg2)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Btn('Chat with us', kind: BtnKind.dark, icon: L.messageCircle, height: 48, padding: 8, onTap: () => context.push('/chat')),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Btn('Support', kind: BtnKind.outline, icon: L.lifeBuoy, height: 48, padding: 8, onTap: () => context.push('/support')),
                              ),
                            ],
                          ),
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
  }

  Widget _row(BuildContext context, String k, String v, {Color? color, bool bold = false}) {
    final c = context.c;
    return Row(
      children: [
        Expanded(
          child: Text(k, style: T.bodyMd.copyWith(color: c.fg2)),
        ),
        Text(
          v,
          style: T.bodyMd.copyWith(color: color ?? c.fg1, fontWeight: bold ? FontWeight.w600 : null),
        ),
      ],
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.order});
  final Order order;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final o = order;
    final done = switch (o.status) {
      OrderStatus.pending || OrderStatus.cancelled => 1,
      OrderStatus.verified => 2,
      OrderStatus.processing => 3,
      OrderStatus.completed || OrderStatus.refunded => 4,
    };
    final times = [o.createdAt, o.when(OrderStatus.verified), o.when(OrderStatus.processing), o.when(OrderStatus.completed)];
    final steps = <(String, String, String)>[
      for (final (i, label) in const ['Placed', 'Payment verified', 'Processing', 'Completed'].indexed)
        (
          label,
          i < done ? 'done' : (i == done && o.status != OrderStatus.cancelled ? 'current' : 'future'),
          times[i] != null && i < done ? dayMonthTime(times[i]!) : (i == done && o.status != OrderStatus.cancelled ? 'In progress' : ''),
        ),
      if (o.status == OrderStatus.refunded)
        ('Refunded${o.refundedAmount > 0 ? ' ${rs(o.refundedAmount)}' : ''}', 'refunded', o.when(OrderStatus.refunded) != null ? dayMonthTime(o.when(OrderStatus.refunded)!) : ''),
      if (o.status == OrderStatus.cancelled) ('Cancelled', 'cancelled', o.when(OrderStatus.cancelled) != null ? dayMonthTime(o.when(OrderStatus.cancelled)!) : ''),
    ];
    return Column(
      children: [
        for (final (i, (label, kind, date)) in steps.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 20,
                  child: Column(
                    children: [
                      _Dot(kind: kind),
                      if (i < steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            constraints: const BoxConstraints(minHeight: 20),
                            color: kind == 'done' && steps[i + 1].$2 != 'future' ? c.success : c.border,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: T.labelLg.copyWith(color: kind == 'future' ? c.fg3 : c.fg1)),
                        if (date.isNotEmpty) Text(date, style: T.bodySm.copyWith(color: c.fg3)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Dot extends StatefulWidget {
  const _Dot({required this.kind});
  final String kind;
  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  @override
  void initState() {
    super.initState();
    if (widget.kind == 'current') _pulse.repeat();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final k = widget.kind;
    final bg = switch (k) {
      'done' => c.success,
      'refunded' => c.refunded.fg,
      'cancelled' => c.cancelled.fg,
      _ => c.surface,
    };
    final icon = switch (k) {
      'done' => L.check,
      'refunded' => L.arrowLeft,
      'cancelled' => L.x,
      _ => null,
    };
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, _) => Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: bg,
          border: k == 'current' ? Border.all(color: c.primary, width: 3) : (k == 'future' ? Border.all(color: c.borderStrong, width: 2) : null),
          boxShadow: k == 'current'
              ? [
                  BoxShadow(
                    color: c.primary.withValues(alpha: .5 * (1 - _pulse.value)),
                    spreadRadius: 10 * _pulse.value,
                  ),
                ]
              : null,
        ),
        child: icon == null ? null : Icon(icon, size: 12, color: c.isDark ? Palette.neutral900 : Palette.neutral0),
      ),
    );
  }
}
