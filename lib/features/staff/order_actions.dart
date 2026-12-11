import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/staff_backend.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import '../account/orders_screen.dart';
import '../shell.dart';
import 'staff_common.dart';
import 'staff_state.dart';

/// Months in a plan or duration label ("3 Months", "1 Year").
int monthsOf(String s) {
  final n = int.tryParse(RegExp(r'\d+').firstMatch(s)?.group(0) ?? '') ?? 1;
  if (RegExp('year', caseSensitive: false).hasMatch(s)) return 12 * n;
  if (RegExp('week', caseSensitive: false).hasMatch(s)) return 0;
  if (RegExp('day', caseSensitive: false).hasMatch(s)) return 0;
  return n;
}

DateTime addMonths(DateTime d, int m) => DateTime(d.year, d.month + m, d.day, d.hour, d.minute);

/// Applies a status change, logs it, and emails the customer when asked.
Future<Order?> changeStatus(BuildContext context, WidgetRef ref, Order o, OrderStatus to, {String note = '', bool notify = true, List<OrderItem>? items}) async {
  final me = ref.read(userProvider)!;
  final data = <String, dynamic>{'status': to.raw};
  if (to == OrderStatus.verified) data['paymentStatus'] = 'paid';
  if (to == OrderStatus.completed) {
    final now = DateTime.now();
    final its = [
      for (final i in items ?? o.items)
        i.startDate != null
            ? i
            : i.copyWith({
                'startDate': now.toUtc().toIso8601String(),
                'endDate': addMonths(now, monthsOf(i.duration.isEmpty ? i.planName : i.duration).clamp(1, 120)).toUtc().toIso8601String(),
                'deliveryStatus': 'delivered',
              }),
    ];
    data['items'] = jsonEncode([for (final i in its) i.toJson()]);
    data['subscriptionStart'] = (o.subscriptionStart ?? its.map((i) => i.startDate!).reduce((a, b) => a.isBefore(b) ? a : b)).toUtc().toIso8601String();
    data['subscriptionEnd'] = (o.subscriptionEnd ?? its.map((i) => i.endDate!).reduce((a, b) => a.isAfter(b) ? a : b)).toUtc().toIso8601String();
  }
  try {
    final updated = await ref.read(staffRepoProvider).updateOrder(o, data, by: me, log: 'Status changed to ${to.staffLabel}${note.trim().isEmpty ? '' : ' – ${note.trim()}'}');
    ref.invalidate(staffOrdersProvider);
    if (notify) {
      ref.read(staffRepoProvider).api('notify-status', {'orderId': o.id, 'note': note}).catchError((_) => <String, dynamic>{});
    }
    if (context.mounted) snack(context, 'Status updated to ${to.staffLabel}', bottom: 100);
    return updated;
  } on AppError catch (e) {
    if (context.mounted) snack(context, e.message, bottom: 100);
    return null;
  }
}

/// AD-11 / MG-12 Order detail.
class StaffOrderDetail extends ConsumerStatefulWidget {
  const StaffOrderDetail({super.key, required this.id});
  final String id;
  @override
  ConsumerState<StaffOrderDetail> createState() => _StaffOrderDetailState();
}

class _StaffOrderDetailState extends ConsumerState<StaffOrderDetail> {
  Order? _order;
  List<OrderItem>? _items;
  bool _busy = false, _saving = false;

  Order? get o => _order ?? ref.read(staffOrderProvider(widget.id));

  @override
  void initState() {
    super.initState();
    if (ref.read(staffOrderProvider(widget.id)) == null) {
      ref
          .read(staffRepoProvider)
          .order(widget.id)
          .then((v) {
            if (mounted) setState(() => _order = v);
          })
          .catchError((_) {});
    }
  }

  bool get _dirty => _items != null && jsonEncode([for (final i in _items!) i.toJson()]) != jsonEncode([for (final i in o!.items) i.toJson()]);

  Future<void> _saveItems() async {
    setState(() => _saving = true);
    try {
      final u = await ref
          .read(staffRepoProvider)
          .updateOrder(
            o!,
            {
              'items': jsonEncode([for (final i in _items!) i.toJson()]),
            },
            by: ref.read(userProvider)!,
            log: 'Items updated',
          );
      ref.invalidate(staffOrdersProvider);
      setState(() {
        _order = u;
        _items = null;
      });
      if (mounted) snack(context, 'Changes saved', bottom: 100);
    } on AppError catch (e) {
      if (mounted) snack(context, e.message, bottom: 100);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _to(OrderStatus s) async {
    setState(() => _busy = true);
    final u = await changeStatus(context, ref, o!, s, items: _items);
    if (mounted) {
      setState(() {
        _busy = false;
        _order = u ?? _order;
      });
    }
  }

  void _pauseToggle(int i) {
    final items = [...(_items ?? o!.items)];
    final it = items[i];
    if (it.paused) {
      final now = DateTime.now();
      items[i] = it.copyWith({
        'isPaused': false,
        'remainingDaysAtPause': null,
        'startDate': now.toUtc().toIso8601String(),
        'endDate': now.add(Duration(days: it.pausedDaysLeft)).toUtc().toIso8601String(),
      });
    } else {
      if (it.daysLeft <= 0) return snack(context, 'Cannot pause an expired subscription.', bottom: 100);
      items[i] = it.copyWith({'isPaused': true, 'remainingDaysAtPause': it.daysLeft});
    }
    setState(() => _items = items);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final admin = ref.watch(isAdminProvider);
    final live = ref.watch(staffOrderProvider(widget.id));
    final order = live ?? _order;
    if (order == null) {
      return Screen(
        child: Column(
          children: [
            TopBar(title: '#${orderNo(widget.id)}'),
            const Expanded(child: Loading()),
          ],
        ),
      );
    }
    if (live != null && _order != null && live.data[r'$updatedAt'] != _order!.data[r'$updatedAt']) _order = null;
    final items = _items ?? order.items;
    final st = order.status;
    final readOnly = const [OrderStatus.completed, OrderStatus.cancelled, OrderStatus.refunded].contains(st);
    final registered = (ref.watch(staffCustomersProvider).value ?? const <Customer>[]).any((cu) => cu.email.toLowerCase() == order.customerEmail.toLowerCase() && cu.userId.isNotEmpty);

    // Single next step.
    String label;
    VoidCallback? act;
    String? hint;
    switch (st) {
      case OrderStatus.pending:
        label = admin ? 'Mark payment verified' : 'Verify payment';
        act = order.paymentSlipId != null
            ? () => context.push('/staff/order/${order.id}/slip')
            : admin
            ? () async {
                if (await showPDialog(context, icon: L.wallet, title: 'No slip uploaded', body: 'Mark this order paid anyway (for example, paid in cash)?', okLabel: 'Mark paid')) {
                  _to(OrderStatus.verified);
                }
              }
            : null;
        hint = order.paymentSlipId == null ? 'No slip yet – ask the customer before verifying' : null;
      case OrderStatus.verified:
        label = 'Start processing';
        act = () => _to(OrderStatus.processing);
      case OrderStatus.processing:
        label = admin ? 'Complete & send details' : 'Send details & complete';
        act = order.isPaid ? () => showDeliverySheet(context, ref, order, completeAfter: true) : null;
        hint = order.isPaid ? null : 'Payment must be verified before completing';
      default:
        label = st.staffLabel;
        act = null;
    }

    return Screen(
      bottom: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.border)),
          boxShadow: Shadows.stickyBar,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hint != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Icon(L.info, size: 14, color: c.pending.fg),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(hint, style: T.bodySm.copyWith(color: c.pending.fg)),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  if (st != OrderStatus.cancelled && st != OrderStatus.pending) ...[
                    Btn('Refund / Replace', kind: BtnKind.outline, height: 52, expand: false, padding: 16, onTap: () => showRefundSheet(context, ref, order)),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Btn(label, loading: _busy, onTap: readOnly ? null : act),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(
            border: true,
            height: 56,
            titleWidget: Row(
              children: [
                Text(
                  '#${order.number}',
                  style: TextStyle(fontFamily: T.mono, fontWeight: FontWeight.w600, fontSize: 17, height: 24 / 17, color: c.fg1),
                ),
                IconBtn(L.copy, label: 'Copy order number', dimension: 44, size: 16, color: c.fg2, onTap: () => copyText(context, order.number, 'Order number')),
              ],
            ),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'More actions',
                icon: Icon(L.ellipsisVertical, color: c.fg1),
                color: c.surface,
                onSelected: (v) => switch (v) {
                  'status' => showStatusSheet(context, ref, order),
                  'deliver' => showDeliverySheet(context, ref, order),
                  'refund' => showRefundSheet(context, ref, order),
                  'history' => context.push('/staff/order/${order.id}/history'),
                  _ => null,
                },
                itemBuilder: (_) => [
                  if (!readOnly) const PopupMenuItem(value: 'status', child: Text('Change status')),
                  const PopupMenuItem(value: 'deliver', child: Text('Send delivery details')),
                  if (st != OrderStatus.pending && st != OrderStatus.cancelled) const PopupMenuItem(value: 'refund', child: Text('Refund / Replace')),
                  const PopupMenuItem(value: 'history', child: Text('Order history')),
                ],
              ),
            ],
          ),
          if (_dirty)
            Container(
              color: c.fg1,
              padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Unsaved changes', style: T.labelLg.copyWith(color: c.bg)),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _items = null),
                    child: Text('Discard', style: T.labelLg.copyWith(color: c.bg)),
                  ),
                  Btn('Save', height: 36, expand: false, padding: 14, radius: R.full, glow: false, loading: _saving, textStyle: T.labelLg, onTap: _saveItems),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: c.primary,
              onRefresh: () async => ref.invalidate(staffOrdersProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  PCard(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            StaffStatusBadge(st, height: 26),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(dayMonthTime(order.createdAt), style: T.bodySm.copyWith(color: c.fg2)),
                            ),
                            if (!readOnly)
                              Btn(
                                'Change status',
                                kind: BtnKind.outline,
                                height: 36,
                                expand: false,
                                padding: 12,
                                radius: R.full,
                                textStyle: T.labelMd,
                                onTap: () => showStatusSheet(context, ref, order),
                              ),
                          ],
                        ),
                        if (!admin) ...[const SizedBox(height: 14), _Steps(status: st)],
                        if (st == OrderStatus.refunded || st == OrderStatus.cancelled) ...[
                          const SizedBox(height: 12),
                          AlertBanner(
                            st == OrderStatus.refunded ? '${rs(order.refundedAmount)} refunded. This order is read-only.' : 'Cancelled. This order is read-only.',
                            kind: BannerKind.info,
                            icon: L.info,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  PCard(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Initials(initials(order.customerName.isEmpty ? order.customerEmail : order.customerName), size: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          order.customerName,
                                          overflow: TextOverflow.ellipsis,
                                          style: T.titleSm.copyWith(color: c.fg1),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Tag(registered ? 'Registered' : 'Guest', tone: registered ? c.completed : null),
                                    ],
                                  ),
                                  Text(
                                    order.customerEmail,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.bodySm.copyWith(color: c.fg2),
                                  ),
                                ],
                              ),
                            ),
                            SourceChip(order.sourceLabel),
                          ],
                        ),
                        if (order.customerWhatsapp.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Text(order.customerWhatsapp, style: T.monoMd.copyWith(color: c.fg1)),
                              ),
                              IconBtn(L.phone, label: 'Call customer', dimension: 44, size: 18, bg: c.surface2, onTap: () => callNumber(order.customerWhatsapp)),
                              const SizedBox(width: 8),
                              Btn(
                                'WhatsApp',
                                kind: BtnKind.dark,
                                icon: L.messageCircle,
                                height: 44,
                                expand: false,
                                padding: 14,
                                radius: R.full,
                                onTap: () => whatsApp(order.customerWhatsapp, 'Hi ${order.customerName}, about your Premify LK order #${order.number}: '),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SectionCard(
                    title: 'Payment',
                    trailing: PBadge(order.isPaid ? 'Paid' : 'Pending', order.isPaid ? c.completed : c.pending, height: 22),
                    children: [
                      kv(context, 'Method', order.paymentMethod == 'cash' ? 'Cash' : 'Bank transfer'),
                      const SizedBox(height: 8),
                      if (order.paymentSlipId != null)
                        InkWell(
                          onTap: () => context.push('/staff/order/${order.id}/slip'),
                          borderRadius: BorderRadius.circular(R.lg),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: c.surface2,
                              borderRadius: BorderRadius.circular(R.lg),
                              border: Border.all(color: c.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: Palette.neutral0,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: c.border),
                                  ),
                                  child: const Icon(L.receiptText, size: 22, color: Palette.neutral400),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Payment slip', style: T.labelLg.copyWith(color: c.fg1)),
                                      Text('Uploaded ${dayMonthTime(order.createdAt)}', style: T.bodySm.copyWith(color: c.fg2)),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Text(admin ? 'View slip' : 'Check slip', style: T.labelLg.copyWith(color: c.onPrimaryContainer)),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: c.pending.bg, borderRadius: BorderRadius.circular(R.lg)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(L.circleAlert, size: 18, color: c.pending.fg),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text('No slip uploaded yet. Waiting for the customer.', style: T.bodyMd.copyWith(color: c.pending.fg)),
                                  ),
                                ],
                              ),
                              if (order.customerWhatsapp.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Btn(
                                  'Ask customer for slip',
                                  kind: BtnKind.dark,
                                  icon: L.messageCircle,
                                  height: 40,
                                  expand: false,
                                  padding: 14,
                                  radius: R.full,
                                  onTap: () => whatsApp(
                                    order.customerWhatsapp,
                                    'Hi ${order.customerName}, please send the bank slip for your Premify LK order #${order.number} (${rs(order.amount)}). Thank you!',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SectionCard(
                    title: 'Items · ${items.length}',
                    trailing: readOnly
                        ? Row(
                            children: [
                              Icon(L.lock, size: 12, color: c.fg3),
                              const SizedBox(width: 4),
                              Text('Read-only', style: T.labelSm.copyWith(color: c.fg3)),
                            ],
                          )
                        : null,
                    children: [
                      for (final (i, it) in items.indexed)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  OrderItemArt(item: it, size: 44, fontSize: 12),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(it.productName, style: T.labelLg.copyWith(color: c.fg1)),
                                        Text([it.planName, if (it.type.isNotEmpty) it.type, '×${it.qty}'].where((s) => s.isNotEmpty).join(' · '), style: T.bodySm.copyWith(color: c.fg2)),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        rs(it.total),
                                        style: T.labelLg.copyWith(color: c.fg1, fontWeight: FontWeight.w700),
                                      ),
                                      if (admin) Text('Cost ${rs(it.cost * it.qty)}', style: T.bodySm.copyWith(color: c.fg3)),
                                    ],
                                  ),
                                ],
                              ),
                              if (it.startDate != null || it.paused) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(L.calendar, size: 14, color: c.fg2),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        it.startDate == null ? 'Not started' : '${dayMonthYear(it.startDate!)} – ${it.endDate == null ? '…' : dayMonthYear(it.endDate!)}',
                                        style: T.bodySm.copyWith(color: c.fg2),
                                      ),
                                    ),
                                    if (it.paused)
                                      Tag('Paused · ${it.pausedDaysLeft} days left', tone: c.pending)
                                    else if (it.endDate != null)
                                      Text('${it.daysLeft} days left', style: T.bodySm.copyWith(color: it.daysLeft < 7 ? c.pending.fg : c.fg2)),
                                  ],
                                ),
                              ],
                              if (st == OrderStatus.completed && it.startDate != null) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Btn(
                                      it.paused ? 'Resume' : 'Pause',
                                      icon: it.paused ? L.play : L.pause,
                                      kind: BtnKind.outline,
                                      height: 36,
                                      expand: false,
                                      padding: 12,
                                      radius: R.full,
                                      textStyle: T.labelMd,
                                      onTap: () => _pauseToggle(i),
                                    ),
                                    if (admin) ...[
                                      const SizedBox(width: 8),
                                      Btn('Edit', icon: L.pencil, kind: BtnKind.outline, height: 36, expand: false, padding: 12, radius: R.full, textStyle: T.labelMd, onTap: () => _edit(i)),
                                    ],
                                  ],
                                ),
                              ] else if (admin && !readOnly) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Btn('Edit', icon: L.pencil, kind: BtnKind.outline, height: 36, expand: false, padding: 12, radius: R.full, textStyle: T.labelMd, onTap: () => _edit(i)),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                  if (admin) ...[
                    const SizedBox(height: 12),
                    SectionCard(
                      title: 'Financial summary',
                      children: [
                        kv(context, 'Subtotal', rs(order.amount)),
                        if (order.refundedAmount > 0) kv(context, 'Refunded', '− ${rs(order.refundedAmount)}', color: c.refunded.fg),
                        kv(context, 'Net', rs(order.net), bold: true),
                        Divider(color: c.border, height: 16),
                        kv(context, 'Profit', rs(order.computedProfit), bold: true, color: order.computedProfit >= 0 ? c.success : c.error),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  SectionCard(
                    title: 'History',
                    trailing: LinkBtn('See all', height: 36, onTap: () => context.push('/staff/order/${order.id}/history')),
                    children: [
                      if (order.history.isEmpty) Text('No changes yet.', style: T.bodySm.copyWith(color: c.fg2)),
                      for (final h in order.history.reversed.take(3))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(top: 6),
                                decoration: BoxDecoration(color: c.borderStrong, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(h.message, style: T.bodyMd.copyWith(color: c.fg1)),
                                    Text('${dayMonthTime(h.at)}${h.user.isEmpty ? '' : ' · ${h.user}'}', style: T.bodySm.copyWith(color: c.fg3)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(int i) async {
    final items = [...(_items ?? o!.items)];
    final r = await showItemEditor(context, items[i]);
    if (r == null) return;
    setState(() {
      if (r.$2) {
        items.removeAt(i);
      } else {
        items[i] = r.$1;
      }
      _items = items;
    });
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.status});
  final OrderStatus status;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final done = switch (status) {
      OrderStatus.pending || OrderStatus.cancelled => 0,
      OrderStatus.verified => 1,
      OrderStatus.processing => 2,
      _ => 4,
    };
    const labels = ['Slip check', 'Verified', 'Processing', 'Completed'];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Container(height: 2, color: i == 0 ? Colors.transparent : (i <= done ? c.success : c.border))),
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < done ? c.success : (i == done ? c.primary : c.surface),
                        border: i > done ? Border.all(color: c.borderStrong, width: 2) : null,
                      ),
                      child: i < done
                          ? const Icon(L.check, size: 13, color: Palette.neutral0)
                          : (i == done
                                ? Center(
                                    child: Text('${i + 1}', style: T.labelSm.copyWith(color: c.onPrimary)),
                                  )
                                : null),
                    ),
                    Expanded(child: Container(height: 2, color: i == 3 ? Colors.transparent : (i < done ? c.success : c.border))),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: T.labelSm.copyWith(color: i <= done ? c.fg1 : c.fg3),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------ AD-12 / MG-13

Future<void> showStatusSheet(BuildContext context, WidgetRef ref, Order o) => showPSheet(
  context,
  title: 'Change status',
  builder: (_) => _StatusSheet(order: o),
);

class _StatusSheet extends ConsumerStatefulWidget {
  const _StatusSheet({required this.order});
  final Order order;
  @override
  ConsumerState<_StatusSheet> createState() => _StatusSheetState();
}

class _StatusSheetState extends ConsumerState<_StatusSheet> {
  late OrderStatus _s = widget.order.status;
  final _note = TextEditingController();
  bool _notify = true, _busy = false;

  static const meaning = {
    OrderStatus.pending: 'Waiting for slip check',
    OrderStatus.verified: 'Payment received and checked',
    OrderStatus.processing: 'Activating the subscription',
    OrderStatus.completed: 'Details delivered to the customer',
    OrderStatus.cancelled: 'Order stopped, nothing delivered',
    OrderStatus.refunded: 'Use Refund / Replace instead',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final blocked = _s == OrderStatus.completed && !widget.order.isPaid && _s != widget.order.status;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final s in OrderStatus.values)
                  Semantics(
                    selected: _s == s,
                    child: InkWell(
                      onTap: s == OrderStatus.refunded ? null : () => setState(() => _s = s),
                      child: Opacity(
                        opacity: s == OrderStatus.refunded ? .5 : 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 56),
                          child: Row(
                            children: [
                              RadioDot(selected: _s == s),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    StaffStatusBadge(s),
                                    const SizedBox(height: 2),
                                    Text(meaning[s]!, style: T.bodySm.copyWith(color: c.fg2)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_s == OrderStatus.cancelled) ...[
                  const SizedBox(height: 8),
                  const AlertBanner('Nothing is delivered. Restock from Inventory if you set aside stock for this order.', kind: BannerKind.pending, icon: L.triangleAlert),
                ],
                if (blocked) ...[const SizedBox(height: 8), const AlertBanner('Mark the payment verified before completing.')],
                const SizedBox(height: 12),
                PField(label: 'Note', labelTrailing: '(optional)', controller: _note, hint: 'Shown in the history and the email'),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _notify,
                  activeThumbColor: c.onPrimary,
                  activeTrackColor: c.primary,
                  onChanged: (v) => setState(() => _notify = v),
                  title: Text('Email the customer', style: T.bodyLg.copyWith(color: c.fg1)),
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
          child: Btn(
            'Update status',
            loading: _busy,
            glow: false,
            height: 48,
            textStyle: T.cta,
            onTap: _s == widget.order.status || blocked
                ? null
                : () async {
                    setState(() => _busy = true);
                    final ok = await changeStatus(context, ref, widget.order, _s, note: _note.text, notify: _notify);
                    if (context.mounted) {
                      setState(() => _busy = false);
                      if (ok != null) Navigator.pop(context);
                    }
                  },
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ AD-14

/// Returns (item, deleted).
Future<(OrderItem, bool)?> showItemEditor(BuildContext context, OrderItem item) => showPSheet<(OrderItem, bool)>(
  context,
  title: item.productName,
  builder: (_) => _ItemEditor(item: item),
);

class _ItemEditor extends StatefulWidget {
  const _ItemEditor({required this.item});
  final OrderItem item;
  @override
  State<_ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<_ItemEditor> {
  late String _type = widget.item.type.toLowerCase().contains('shared') ? 'Shared' : 'Private';
  late final _duration = TextEditingController(text: widget.item.duration.isEmpty ? widget.item.planName : widget.item.duration);
  late final _cost = TextEditingController(text: widget.item.cost == 0 ? '' : '${widget.item.cost.round()}');
  late DateTime? _start = widget.item.startDate;
  late DateTime? _end = widget.item.endDate;

  Future<void> _pick(bool start) async {
    final d = await showDatePicker(context: context, firstDate: DateTime(2023), lastDate: DateTime(2035), initialDate: (start ? _start : _end) ?? DateTime.now());
    if (d != null) setState(() => start ? _start = d : _end = d);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final it = widget.item;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Type', style: T.labelLg.copyWith(color: c.fg2)),
          const SizedBox(height: 6),
          Segmented<String>(options: const ['Shared', 'Private'], value: _type, onChanged: (v) => setState(() => _type = v)),
          const SizedBox(height: 14),
          PField(label: 'Duration', controller: _duration, hint: 'e.g. 1 Month'),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _DateBox(label: 'Start date', value: _start, onTap: () => _pick(true)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DateBox(label: 'End date', value: _end, onTap: () => _pick(false)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text('Status', style: T.labelLg.copyWith(color: c.fg2)),
              const Spacer(),
              it.paused ? Tag('Paused · ${it.pausedDaysLeft} days left', tone: c.pending) : Tag(it.endDate == null ? 'Not started' : 'Active · ${it.daysLeft} days left', tone: c.completed),
            ],
          ),
          const SizedBox(height: 14),
          PField(label: 'Cost (Rs.)', controller: _cost, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly]),
          const SizedBox(height: 20),
          Btn(
            'Save',
            glow: false,
            onTap: () => Navigator.pop(context, (
              it.copyWith({
                'type': _type,
                'duration': _duration.text.trim(),
                'cost': num.tryParse(_cost.text) ?? 0,
                'startDate': _start?.toUtc().toIso8601String(),
                'endDate': _end?.toUtc().toIso8601String(),
              }),
              false,
            )),
          ),
          const SizedBox(height: 8),
          Btn(
            'Delete item',
            kind: BtnKind.dangerText,
            icon: L.trash2,
            height: 48,
            onTap: () async {
              if (await showPDialog(context, icon: L.trash2, title: 'Delete this item?', body: 'It is removed from the order when you save.', okLabel: 'Delete', danger: true) && context.mounted) {
                Navigator.pop(context, (it, true));
              }
            },
          ),
        ],
      ),
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({required this.label, required this.value, required this.onTap});
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: T.labelLg.copyWith(color: c.fg2)),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(R.lg),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(R.lg),
              border: Border.all(color: c.borderStrong),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(value == null ? 'Pick date' : dayMonthYear(value!), style: T.bodyLg.copyWith(color: value == null ? c.fg3 : c.fg1)),
                ),
                Icon(L.calendar, size: 18, color: c.fg2),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ AD-15 / MG-15

Future<void> showDeliverySheet(BuildContext context, WidgetRef ref, Order o, {bool completeAfter = false}) => showPSheet(
  context,
  title: 'Send delivery details',
  builder: (_) => _DeliverySheet(order: o, completeAfter: completeAfter),
);

class _DeliverySheet extends ConsumerStatefulWidget {
  const _DeliverySheet({required this.order, required this.completeAfter});
  final Order order;
  final bool completeAfter;
  @override
  ConsumerState<_DeliverySheet> createState() => _DeliverySheetState();
}

class _DeliverySheetState extends ConsumerState<_DeliverySheet> {
  late final _subject = TextEditingController(text: 'Your order #${widget.order.number} – delivery details');
  final _msg = TextEditingController();
  bool _preview = false, _busy = false;
  String? _err;

  String get _product => widget.order.items.map((i) => i.productName).join(', ');

  Future<void> _done(String how) async {
    if (widget.completeAfter && widget.order.isPaid) {
      await changeStatus(context, ref, widget.order, OrderStatus.completed, note: 'Details sent by $how', notify: false);
    } else {
      await ref.read(staffRepoProvider).updateOrder(widget.order, {}, by: ref.read(userProvider)!, log: 'Delivery details sent by $how').catchError((_) => widget.order);
      ref.invalidate(staffOrdersProvider);
    }
  }

  Future<void> _send() async {
    if (_msg.text.trim().isEmpty) return setState(() => _err = 'Add the login details or key first.');
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await ref.read(staffRepoProvider).api('send-delivery', {'orderId': widget.order.id, 'subject': _subject.text, 'message': _msg.text, 'product': _product});
      await _done('email');
      if (mounted) {
        Navigator.pop(context);
        snack(context, 'Details sent to ${widget.order.customerEmail}', bottom: 100);
      }
    } on AppError catch (e) {
      if (mounted) setState(() => _err = "Couldn't send: ${e.message}");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LockedField(label: 'To', value: widget.order.customerEmail),
          const SizedBox(height: 14),
          PField(label: 'Subject', controller: _subject),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Tag(_product, tone: c.pending),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text('Message', style: T.labelLg.copyWith(color: c.fg2)),
              ),
              Text('Preview', style: T.labelMd.copyWith(color: c.fg2)),
              Switch(value: _preview, activeThumbColor: c.onPrimary, activeTrackColor: c.primary, onChanged: (v) => setState(() => _preview = v)),
            ],
          ),
          if (_preview)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.lg)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Hi ${widget.order.customerName},', style: T.bodyMd.copyWith(color: c.fg1)),
                  const SizedBox(height: 8),
                  Text('Here are your details:', style: T.bodyMd.copyWith(color: c.fg1)),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(R.sm),
                      border: Border.all(color: c.border),
                    ),
                    child: Text(_msg.text.isEmpty ? '…' : _msg.text, style: T.monoMd.copyWith(color: c.fg1)),
                  ),
                ],
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(R.lg),
                border: Border.all(color: c.borderStrong),
              ),
              child: TextField(
                controller: _msg,
                minLines: 5,
                maxLines: 10,
                onChanged: (_) => setState(() => _err = null),
                style: T.monoMd.copyWith(color: c.fg1, height: 1.5),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(14),
                  hintText: 'Email: …\nPassword: …\nProfile: …',
                  hintStyle: T.monoMd.copyWith(color: c.fg3, height: 1.5),
                ),
              ),
            ),
          if (_err != null) ...[const SizedBox(height: 12), AlertBanner(_err!)],
          const SizedBox(height: 16),
          Btn(widget.completeAfter ? 'Send email & complete' : 'Send email', icon: L.mail, loading: _busy, glow: false, onTap: _send),
          const SizedBox(height: 8),
          Btn(
            'Share to WhatsApp',
            kind: BtnKind.outline,
            icon: L.messageCircle,
            onTap: widget.order.customerWhatsapp.isEmpty
                ? null
                : () async {
                    await whatsApp(widget.order.customerWhatsapp, 'Hi ${widget.order.customerName}, your Premify LK order #${widget.order.number} ($_product):\n\n${_msg.text}');
                    await _done('WhatsApp');
                    if (context.mounted) Navigator.pop(context);
                  },
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ AD-16 / MG-16

Future<void> showRefundSheet(BuildContext context, WidgetRef ref, Order o) => showPSheet(
  context,
  title: 'Refund or replacement',
  builder: (_) => _RefundSheet(order: o),
);

/// Pro-rata: price ÷ total days × remaining days, per item with dates.
num proRata(Order o) {
  num t = 0;
  for (final i in o.items) {
    final s = i.startDate, e = i.endDate;
    if (s == null || e == null) {
      t += i.total;
      continue;
    }
    final total = e.difference(s).inDays.clamp(1, 100000);
    t += i.total / total * i.daysLeft.clamp(0, total);
  }
  return (t.clamp(0, o.net)).round();
}

class _RefundSheet extends ConsumerStatefulWidget {
  const _RefundSheet({required this.order});
  final Order order;
  @override
  ConsumerState<_RefundSheet> createState() => _RefundSheetState();
}

class _RefundSheetState extends ConsumerState<_RefundSheet> {
  bool _refund = true, _manual = false, _busy = false;
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  String? _err;

  num get _value => _manual ? (num.tryParse(_amount.text) ?? 0) : proRata(widget.order);

  Future<void> _go() async {
    final o = widget.order;
    if (_reason.text.trim().isEmpty) return setState(() => _err = 'Add a reason.');
    if (_refund && (_value <= 0 || _value > o.net)) return setState(() => _err = 'Amount must be between Rs. 1 and ${rs(o.net)}.');
    final ok = await showPDialog(
      context,
      icon: _refund ? L.rotateCcw : L.refreshCcw,
      title: _refund ? 'Refund ${rs(_value)}?' : 'Issue a replacement?',
      body: _refund ? 'Record a refund of ${rs(_value)} for #${o.number}. Transfer it to the customer\'s bank account.' : 'The order goes back to Processing so you can deliver new details.',
      okLabel: _refund ? 'Process refund' : 'Issue replacement',
      danger: _refund,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final me = ref.read(userProvider)!;
    try {
      if (_refund) {
        final total = o.refundedAmount + _value;
        await ref
            .read(staffRepoProvider)
            .updateOrder(
              o,
              {'refundedAmount': total, if (total >= o.amount) 'status': 'refunded'},
              by: me,
              log: 'Refund Processed: ${rs(_value)} – ${_reason.text.trim()}',
              type: 'financial',
              amount: _value,
            );
        ref.read(staffRepoProvider).api('notify-status', {'orderId': o.id, 'note': 'Refund of ${rs(_value)}: ${_reason.text.trim()}'}).catchError((_) => <String, dynamic>{});
      } else {
        await ref.read(staffRepoProvider).updateOrder(o, {'status': 'processing'}, by: me, log: 'Replacement issued – ${_reason.text.trim()}');
      }
      ref.invalidate(staffOrdersProvider);
      if (mounted) {
        Navigator.pop(context);
        snack(context, _refund ? 'Refund of ${rs(_value)} recorded' : 'Replacement issued', bottom: 100);
      }
    } on AppError catch (e) {
      if (mounted) setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tooHigh = _refund && _manual && _value > widget.order.net;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Segmented<bool>(
            options: const [true, false],
            value: _refund,
            labels: const {true: 'Refund', false: 'Replacement'},
            onChanged: (v) => setState(() {
              _refund = v;
              _err = null;
            }),
          ),
          const SizedBox(height: 16),
          if (_refund) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.lg)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Refund amount', style: T.labelMd.copyWith(color: c.fg2)),
                  Text(rs(_value), style: T.priceXl.copyWith(color: c.fg1)),
                  const SizedBox(height: 4),
                  Text(_manual ? 'Manual amount' : 'Price ÷ total days × remaining days', style: T.bodySm.copyWith(color: c.fg2)),
                ],
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _manual,
              activeThumbColor: c.onPrimary,
              activeTrackColor: c.primary,
              onChanged: (v) => setState(() => _manual = v),
              title: Text('Manual amount', style: T.bodyLg.copyWith(color: c.fg1)),
            ),
            if (_manual) ...[
              PField(
                label: 'Amount (Rs.)',
                controller: _amount,
                keyboard: TextInputType.number,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                error: tooHigh ? "Can't be more than the order total (${rs(widget.order.net)})" : null,
              ),
              const SizedBox(height: 12),
            ],
          ],
          PField(label: 'Reason', controller: _reason, hint: 'Required', onChanged: (_) => setState(() => _err = null)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in const ['Key invalid', 'Account not working', 'Customer request']) PChip(r, selected: _reason.text == r, onTap: () => setState(() => _reason.text = r)),
            ],
          ),
          if (_err != null) ...[const SizedBox(height: 12), AlertBanner(_err!)],
          const SizedBox(height: 20),
          Btn(_refund ? 'Process refund' : 'Issue replacement', kind: _refund ? BtnKind.danger : BtnKind.primary, glow: false, loading: _busy, onTap: tooHigh ? null : _go),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ AD-17

class OrderHistoryScreen extends ConsumerStatefulWidget {
  const OrderHistoryScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends ConsumerState<OrderHistoryScreen> {
  bool _fin = false;

  Future<void> _pdf(Order o) async {
    final doc = pw.Document()
      ..addPage(
        pw.MultiPage(
          build: (_) => [
            pw.Text('Order #${o.number} · history', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.Text('${o.customerName} · ${o.customerEmail}'),
            pw.SizedBox(height: 12),
            pw.TableHelper.fromTextArray(
              headers: ['When', 'Who', 'What', 'Amount'],
              data: [
                for (final h in o.history) [DateFormat('d MMM yyyy, h:mm a').format(h.at.toLocal()), h.user, h.message, h.amount == null ? '' : rs(h.amount!)],
              ],
              cellStyle: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ),
      );
    final f = File('${(await getTemporaryDirectory()).path}/order-${o.number}-history.pdf');
    await f.writeAsBytes(await doc.save());
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final o = ref.watch(staffOrderProvider(widget.id));
    final list = (o?.history ?? const <OrderEvent>[]).where((h) => _fin ? h.type == 'financial' : h.type != 'financial').toList().reversed.toList();
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(
            title: 'Order history',
            actions: [if (o != null) IconBtn(L.fileDown, label: 'Download PDF', onTap: () => _pdf(o))],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Segmented<bool>(options: const [false, true], value: _fin, labels: const {false: 'Order', true: 'Financial'}, onChanged: (v) => setState(() => _fin = v)),
          ),
          Expanded(
            child: list.isEmpty
                ? ListView(
                    children: [EmptyState(icon: L.history, title: _fin ? 'No payments or refunds yet' : 'No changes yet', body: 'Every status change and refund is recorded here.')],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final h = list[i];
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  margin: const EdgeInsets.only(top: 4),
                                  decoration: BoxDecoration(color: h.type == 'financial' ? c.refunded.fg : c.primary, shape: BoxShape.circle),
                                ),
                                if (i < list.length - 1) Expanded(child: Container(width: 2, color: c.border)),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(h.message, style: T.bodyMd.copyWith(color: c.fg1)),
                                        ),
                                        if (h.amount != null) Text(rs(h.amount!), style: T.labelLg.copyWith(color: c.fg1)),
                                      ],
                                    ),
                                    Text('${dayMonthTime(h.at)}${h.user.isEmpty ? '' : ' · ${h.user}'}', style: T.bodySm.copyWith(color: c.fg3)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ AD-13 / MG-14

final _staffSlipProvider = FutureProvider.family<(String, Uint8List), String>((ref, fileId) async {
  final repo = ref.watch(orderRepoProvider);
  final info = await repo.slipInfo(fileId);
  return (info.mimeType, Uint8List.fromList(await repo.slipBytes(fileId)));
});

class SlipCheckScreen extends ConsumerStatefulWidget {
  const SlipCheckScreen({super.key, required this.orderId});
  final String orderId;
  @override
  ConsumerState<SlipCheckScreen> createState() => _SlipCheckScreenState();
}

class _SlipCheckScreenState extends ConsumerState<SlipCheckScreen> {
  final _checks = {'Amount matches': false, 'Date is recent': false, 'Account is ours': false};
  bool _busy = false;

  Future<void> _problem(Order o) async {
    final msg = TextEditingController(
      text:
          'Hi ${o.customerName}, we could not verify the slip for order #${o.number}. Please upload a clear photo showing the amount (${rs(o.amount)}), date and our account ${Env.bankAccountNumber}.',
    );
    await showPSheet(
      context,
      title: 'Report a problem',
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PField(label: 'Message to the customer', controller: msg, maxLines: 5),
            const SizedBox(height: 16),
            Btn(
              'Send email',
              icon: L.mail,
              glow: false,
              onTap: () async {
                try {
                  await ref.read(staffRepoProvider).api('message-customer', {'to': o.customerEmail, 'subject': 'Order #${o.number}: please resend your slip', 'message': msg.text});
                  await ref.read(staffRepoProvider).updateOrder(o, {}, by: ref.read(userProvider)!, log: 'Slip problem reported to customer');
                  ref.invalidate(staffOrdersProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) snack(context, 'Message sent', bottom: 100);
                } on AppError catch (e) {
                  if (mounted) snack(context, e.message, bottom: 100);
                }
              },
            ),
            const SizedBox(height: 8),
            Btn('Send on WhatsApp', kind: BtnKind.outline, icon: L.messageCircle, onTap: o.customerWhatsapp.isEmpty ? null : () => whatsApp(o.customerWhatsapp, msg.text)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = ref.watch(staffOrderProvider(widget.orderId));
    final admin = ref.watch(isAdminProvider);
    if (o == null) return const Scaffold(backgroundColor: Palette.neutral950, body: Loading());
    final slip = o.paymentSlipId == null ? null : ref.watch(_staffSlipProvider(o.paymentSlipId!));
    final allTicked = _checks.values.every((v) => v);
    final canVerify = o.status == OrderStatus.pending && (admin || allTicked);
    return Theme(
      data: Theme.of(context).copyWith(extensions: [PremifyColors.dark]),
      child: Builder(
        builder: (context) {
          final c = context.c;
          return Scaffold(
            backgroundColor: Palette.neutral950,
            body: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 64,
                    child: Row(
                      children: [
                        const SizedBox(width: 4),
                        IconBtn(L.arrowLeft, label: 'Back', color: Palette.neutral50, onTap: () => context.pop()),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '#${o.number} · ${o.customerName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontFamily: T.mono, fontWeight: FontWeight.w600, fontSize: 15, color: Palette.neutral50),
                              ),
                              Text('Expected ${rs(o.amount)}', style: T.labelLg.copyWith(color: Palette.amber400)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: slip == null
                        ? EmptyState(
                            icon: L.receiptText,
                            title: 'No slip uploaded',
                            body: 'Message the customer to send their bank slip.',
                            action: o.customerWhatsapp.isEmpty ? null : 'Message customer',
                            onAction: () => whatsApp(o.customerWhatsapp, 'Hi ${o.customerName}, please send the bank slip for order #${o.number} (${rs(o.amount)}).'),
                          )
                        : slip.when(
                            loading: () => const Loading(),
                            error: (e, _) => ErrorRetry(error: e, onRetry: () => ref.invalidate(_staffSlipProvider(o.paymentSlipId!))),
                            data: (s) => s.$1.contains('pdf')
                                ? Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 96,
                                          height: 120,
                                          decoration: BoxDecoration(color: Palette.neutral800, borderRadius: BorderRadius.circular(8)),
                                          child: const Icon(L.fileText, size: 44, color: Palette.neutral50),
                                        ),
                                        const SizedBox(height: 12),
                                        Text('PDF slip · ${(s.$2.length / 1024).round()} KB', style: T.titleSm.copyWith(color: Palette.neutral50)),
                                        const SizedBox(height: 12),
                                        Btn(
                                          'Open PDF',
                                          kind: BtnKind.outline,
                                          height: 44,
                                          expand: false,
                                          radius: R.full,
                                          onTap: () async {
                                            final f = File('${(await getTemporaryDirectory()).path}/slip-${o.number}.pdf');
                                            await f.writeAsBytes(s.$2);
                                            await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'application/pdf')]));
                                          },
                                        ),
                                      ],
                                    ),
                                  )
                                : InteractiveViewer(
                                    maxScale: 5,
                                    child: Center(child: Image.memory(s.$2, fit: BoxFit.contain)),
                                  ),
                          ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    color: Palette.neutral900,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (o.status != OrderStatus.pending)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              'Payment already verified · ${o.status.staffLabel}',
                              textAlign: TextAlign.center,
                              style: T.bodyMd.copyWith(color: Palette.neutral400),
                            ),
                          )
                        else if (!admin) ...[
                          Text('Tick each check, then verify', style: T.labelMd.copyWith(color: Palette.neutral400)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final k in _checks.keys)
                                FilterChip(
                                  label: Text(k),
                                  selected: _checks[k]!,
                                  showCheckmark: true,
                                  checkmarkColor: c.onPrimaryContainer,
                                  selectedColor: c.primaryContainer,
                                  backgroundColor: Palette.neutral800,
                                  labelStyle: T.labelLg.copyWith(color: _checks[k]! ? c.onPrimaryContainer : Palette.neutral50),
                                  side: BorderSide(color: _checks[k]! ? Colors.transparent : Palette.neutral700),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.full)),
                                  onSelected: (v) => setState(() => _checks[k] = v),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ] else ...[
                          Text('Amount matches?', style: T.titleSm.copyWith(color: Palette.neutral50)),
                          const SizedBox(height: 10),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: Btn(admin ? 'Problem' : 'Report a problem', kind: BtnKind.outline, height: 48, padding: 8, onTap: () => _problem(o)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: Btn(
                                admin ? 'Mark verified' : 'Mark payment verified',
                                height: 48,
                                padding: 8,
                                loading: _busy,
                                glow: false,
                                onTap: canVerify
                                    ? () async {
                                        setState(() => _busy = true);
                                        final u = await changeStatus(context, ref, o, OrderStatus.verified, note: admin ? '' : 'Slip checked: amount, date and account');
                                        if (!context.mounted) return;
                                        setState(() => _busy = false);
                                        if (u != null) context.pop();
                                      }
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
