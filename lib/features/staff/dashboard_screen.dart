import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import 'staff_common.dart';
import 'staff_state.dart';

String greeting(String name) {
  final h = DateTime.now().hour;
  final part = h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
  return '$part, $name';
}

bool _counts(Order o) => o.status != OrderStatus.cancelled && o.status != OrderStatus.refunded && o.isPaid;

/// AD-06 / MG-08 Dashboard.
class StaffDashboard extends ConsumerStatefulWidget {
  const StaffDashboard({super.key});
  @override
  ConsumerState<StaffDashboard> createState() => _StaffDashboardState();
}

class _StaffDashboardState extends ConsumerState<StaffDashboard> {
  final _q = TextEditingController();
  final _av = TextEditingController();
  List<Product>? _avRes;
  int _days = 7;

  Future<void> _refresh() async {
    ref.invalidate(staffOrdersProvider);
    ref.invalidate(staffProductsProvider);
    ref.invalidate(staffTicketsProvider);
    try {
      await ref.read(staffOrdersProvider.future);
    } catch (_) {}
  }

  void _search() {
    ref.read(orderQueryProvider.notifier).set(_q.text.trim());
    context.go('/staff/orders');
  }

  void _check(List<Product> products) {
    final q = _av.text.trim().toLowerCase();
    setState(() => _avRes = q.isEmpty ? null : products.where((p) => p.name.toLowerCase().contains(q)).toList());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final admin = ref.watch(isAdminProvider);
    final user = ref.watch(userProvider);
    final ordersA = ref.watch(staffOrdersProvider);
    final orders = ordersA.value ?? const <Order>[];
    final products = ref.watch(staffProductsProvider).value ?? const <Product>[];
    final tickets = ref.watch(staffTicketsProvider).value ?? const <Ticket>[];
    final unread = ref.watch(staffUnreadNotifProvider);
    final low = ref.watch(lowStockProductsProvider);
    final slips = orders.where(needsSlipCheck).length;
    final toProcess = orders.where((o) => o.status == OrderStatus.verified || o.status == OrderStatus.processing).length;
    final openTickets = tickets.where((t) => t.status != TicketStatus.closed).length;
    final loading = ordersA.isLoading && !ordersA.hasValue;

    final work = admin
        ? [
            (L.receiptText, 'Slips to verify', 'Check the slip, then mark paid', slips, 'Review', c.verified, () => context.go('/staff/orders')),
            (L.boxes, 'Low stock', '${low.where((p) => p.stock == 0).length} out of stock', low.length, 'Restock', c.pending, () => context.push('/staff/inventory')),
            (L.lifeBuoy, 'Open tickets', 'Customers waiting for a reply', openTickets, 'Open', c.processing, () => context.push('/staff/support')),
          ]
        : [
            (L.receiptText, 'Slips to verify', 'Oldest first', slips, 'Start', c.verified, () => context.go('/staff/orders')),
            (L.package, 'Orders to process', 'Verified and processing', toProcess, 'Start', c.processing, () => context.go('/staff/orders')),
            (L.lifeBuoy, 'Tickets open', 'Customers waiting', openTickets, 'Start', c.pending, () => context.push('/staff/support')),
          ];
    final hasWork = work.any((w) => w.$4 > 0);

    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month);
    final lastMonthStart = DateTime(now.year, now.month - 1);
    final thisMonth = orders.where((o) => _counts(o) && o.createdAt.isAfter(monthStart)).toList();
    final lastMonth = orders.where((o) => _counts(o) && o.createdAt.isAfter(lastMonthStart) && o.createdAt.isBefore(monthStart)).toList();
    num sum(Iterable<Order> l, num Function(Order) f) => l.fold<num>(0, (a, o) => a + f(o));
    final rev = sum(thisMonth, (o) => o.net), revLast = sum(lastMonth, (o) => o.net);
    final prof = sum(thisMonth, (o) => o.computedProfit), profLast = sum(lastMonth, (o) => o.computedProfit);
    String pct(num a, num b) => b == 0 ? 'vs Rs. 0 last month' : '${a >= b ? '+' : ''}${((a - b) / b * 100).round()}% vs last month';
    final pendingN = orders.where(isToDo).length;
    final customers = {for (final o in orders) o.customerEmail.toLowerCase()}.where((e) => e.isNotEmpty).length;
    final weekAgo = now.subtract(const Duration(days: 7));
    final completedWeek = orders.where((o) => o.status == OrderStatus.completed && o.createdAt.isAfter(weekAgo)).length;

    return Scaffold(
      backgroundColor: c.bg,
      floatingActionButton: admin ? AddFab(label: 'New manual order', onTap: () => context.push('/staff/new-order')) : null,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: c.primary,
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greeting(user?.firstName ?? 'there'),
                            style: T.titleLg.copyWith(color: c.fg1),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(DateFormat('EEEE, d MMMM').format(now), style: T.bodySm.copyWith(color: c.fg2)),
                        ],
                      ),
                    ),
                    IconBtn(L.bell, label: 'Notifications, $unread unread', badge: unread > 0 ? '$unread' : null, onTap: () => context.push('/staff/notifications')),
                    if (admin) IconBtn(L.download, label: 'Download sales report', onTap: () => showSalesReport(context, orders)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.full)),
                  child: Row(
                    children: [
                      const SizedBox(width: 14),
                      Icon(L.search, size: 20, color: c.fg2),
                      Expanded(
                        child: TextField(
                          controller: _q,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _search(),
                          style: T.bodyLg.copyWith(color: c.fg1),
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            hintText: 'Search Order # or Phone…',
                            hintStyle: T.bodyLg.copyWith(color: c.fg2),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (loading)
                const Skeleton(heights: [148, 92, 92, 200])
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (admin) ...[_availability(products), const SizedBox(height: 12)],
                      if (hasWork)
                        PCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                                child: Row(
                                  children: [
                                    Text(admin ? 'Needs attention' : 'Your queue', style: T.titleSm.copyWith(color: c.fg1)),
                                    const SizedBox(width: 8),
                                    Container(
                                      height: 20,
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(R.full)),
                                      child: Text(
                                        '${work.fold<int>(0, (a, w) => a + w.$4)}',
                                        style: T.labelSm.copyWith(color: c.onPrimary, fontWeight: FontWeight.w600, height: 1),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              for (final (i, (icon, label, sub, n, action, tone, go)) in work.indexed)
                                Container(
                                  constraints: const BoxConstraints(minHeight: 60),
                                  padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                                  decoration: BoxDecoration(
                                    border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
                                  ),
                                  child: Row(
                                    children: [
                                      Well(icon, size: 36, iconSize: 18, bg: tone.bg, fg: tone.fg),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(label, style: T.labelLg.copyWith(color: c.fg1)),
                                            Text(sub, style: T.bodySm.copyWith(color: c.fg2)),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '$n',
                                        style: const TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w700, fontSize: 20, height: 28 / 20).copyWith(color: c.fg1),
                                      ),
                                      const SizedBox(width: 8),
                                      Btn(
                                        action,
                                        kind: n > 0 && i == 0 ? BtnKind.primary : BtnKind.outline,
                                        height: 40,
                                        expand: false,
                                        padding: 14,
                                        radius: R.full,
                                        glow: false,
                                        textStyle: T.labelLg,
                                        onTap: n > 0 ? go : null,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: c.successContainer, borderRadius: BorderRadius.circular(R.xl)),
                          child: Row(
                            children: [
                              Well(L.check, size: 44, iconSize: 22, bg: c.success, fg: Palette.neutral0),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(admin ? 'Nothing needs your attention' : 'Queue clear – nice work', style: T.titleSm.copyWith(color: c.fg1)),
                                    Text(admin ? 'Slips, stock and tickets are all handled.' : 'New orders will show up here.', style: T.bodySm.copyWith(color: c.fg2)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      StatGrid(
                        children: admin
                            ? [
                                StatCard(icon: L.wallet, label: 'Revenue', value: rs(rev), trend: pct(rev, revLast), trendUp: rev >= revLast),
                                StatCard(icon: L.trendingUp, label: 'Profit', value: rs(prof), trend: pct(prof, profLast), trendUp: prof >= profLast),
                                StatCard(icon: L.clock, label: 'Pending orders', value: '$pendingN', trend: '$slips slips to check', onTap: () => context.go('/staff/orders')),
                                StatCard(icon: L.users, label: 'Active customers', value: '$customers', trend: 'with at least one order', onTap: () => context.push('/staff/customers')),
                              ]
                            : [
                                StatCard(icon: L.clock, label: 'Pending orders', value: '$pendingN', trend: '$slips slips to check', onTap: () => context.go('/staff/orders')),
                                StatCard(icon: L.circleCheck, label: 'Completed this week', value: '$completedWeek'),
                                StatCard(icon: L.triangleAlert, label: 'Low stock', value: '${low.where((p) => p.stock > 0).length}', onTap: () => context.go('/staff/p')),
                                StatCard(
                                  icon: L.circleX,
                                  label: 'Out of stock',
                                  value: '${low.where((p) => p.stock == 0).length}',
                                  valueColor: low.any((p) => p.stock == 0) ? c.error : null,
                                  onTap: () => context.go('/staff/p'),
                                ),
                              ],
                      ),
                      const SizedBox(height: 12),
                      if (admin) ...[
                        _chart(orders),
                        const SizedBox(height: 12),
                        _topCards(orders, products),
                      ] else ...[
                        if (low.isNotEmpty) ...[
                          PCard(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                ProductArt(product: low.first, size: 48, fontSize: 13),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Restock priority', style: T.labelMd.copyWith(color: c.pending.fg)),
                                      Text(
                                        low.first.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: T.labelLg.copyWith(color: c.fg1),
                                      ),
                                      Text(low.first.stock == 0 ? 'Out of stock' : '${low.first.stock} left', style: T.bodySm.copyWith(color: c.fg2)),
                                    ],
                                  ),
                                ),
                                Btn('Restock', kind: BtnKind.dark, height: 40, expand: false, padding: 14, radius: R.full, onTap: () => context.push('/staff/inventory?restock=${low.first.id}')),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _availability(products),
                        const SizedBox(height: 4),
                        SectionHeader('Recent orders', style: T.titleSm, action: 'See all', onAction: () => context.go('/staff/orders'), padding: EdgeInsets.zero),
                        PCard(
                          padding: EdgeInsets.zero,
                          child: Column(children: [for (final o in orders.take(3)) StaffOrderRow(order: o, compact: true)]),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _availability(List<Product> products) {
    final c = context.c;
    return PCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Check availability', style: T.titleSm.copyWith(color: c.fg1)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PField(controller: _av, hint: 'Product name', height: 44, onSubmitted: (_) => _check(products)),
              ),
              const SizedBox(width: 8),
              Btn('Check', kind: BtnKind.dark, height: 44, expand: false, padding: 16, radius: R.md, onTap: () => _check(products)),
            ],
          ),
          if (_avRes != null && _avRes!.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('No product matches that name.', style: T.bodySm.copyWith(color: c.fg2)),
            ),
          for (final p in _avRes ?? const <Product>[])
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Row(
                children: [
                  Expanded(
                    child: Text(p.name, style: T.bodyMd.copyWith(color: c.fg1)),
                  ),
                  if (!p.visible)
                    PBadge('Inactive', c.refunded, height: 22)
                  else if (p.stock == 0)
                    PBadge('Out of Stock', c.cancelled, height: 22)
                  else
                    PBadge('In Stock (${p.stock})', c.completed, height: 22),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _chart(List<Order> orders) {
    final c = context.c;
    final today = DateTime.now();
    final days = [for (var i = _days - 1; i >= 0; i--) DateTime(today.year, today.month, today.day).subtract(Duration(days: i))];
    final rev = [for (final d in days) orders.where((o) => _counts(o) && DateUtils.isSameDay(o.createdAt.toLocal(), d)).fold<num>(0, (a, o) => a + o.net).toDouble()];
    final prof = [for (final d in days) orders.where((o) => _counts(o) && DateUtils.isSameDay(o.createdAt.toLocal(), d)).fold<num>(0, (a, o) => a + o.computedProfit).toDouble()];
    final empty = rev.every((v) => v == 0);
    final labels = _days == 7 ? [for (final d in days) DateFormat('E').format(d).substring(0, 2)] : [for (var i = 0; i < 30; i += 7) DateFormat('d MMM').format(days[i])];
    return PCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Revenue & profit', style: T.titleSm.copyWith(color: c.fg1)),
              ),
              SizedBox(
                width: 116,
                child: Segmented<int>(options: const [7, 30], value: _days, height: 36, labels: const {7: '7 days', 30: '30 days'}, onChanged: (v) => setState(() => _days = v)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 16, children: [_legend(c.primary, 'Revenue ${rs(rev.fold<double>(0, (a, b) => a + b))}'), _legend(c.fg1, 'Profit ${rs(prof.fold<double>(0, (a, b) => a + b))}')]),
          const SizedBox(height: 10),
          SizedBox(
            height: 120,
            child: empty
                ? Center(
                    child: Text('No paid orders in this period yet.', style: T.bodySm.copyWith(color: c.fg2)),
                  )
                : Semantics(
                    label: 'Revenue and profit chart',
                    child: CustomPaint(painter: _LinePainter(rev, prof, c), size: Size.infinite),
                  ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final l in labels) Text(l, style: T.labelSm.copyWith(color: c.fg3))],
          ),
        ],
      ),
    );
  }

  Widget _legend(Color col, String t) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 3,
          decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 6),
        Text(t, style: T.labelMd.copyWith(color: c.fg2)),
      ],
    );
  }

  Widget _topCards(List<Order> orders, List<Product> products) {
    final c = context.c;
    final spent = <String, (String, num, int)>{};
    for (final o in orders.where(_counts)) {
      final k = o.customerEmail.toLowerCase();
      final prev = spent[k] ?? (o.customerName, 0, 0);
      spent[k] = (o.customerName.isEmpty ? prev.$1 : o.customerName, prev.$2 + o.net, prev.$3 + 1);
    }
    final top = spent.values.isEmpty ? null : spent.values.reduce((a, b) => a.$2 >= b.$2 ? a : b);
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final sold = <String, int>{};
    for (final o in orders.where((o) => _counts(o) && o.createdAt.isAfter(weekAgo))) {
      for (final i in o.items) {
        sold[i.productName] = (sold[i.productName] ?? 0) + i.qty;
      }
    }
    final fast = sold.entries.isEmpty ? null : sold.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final fastProduct = fast == null ? null : products.where((p) => p.name == fast.key).firstOrNull;
    Widget card(String title, Widget icon, String name, String sub) => PCard(
      radius: R.lg,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: T.labelMd.copyWith(color: c.fg2)),
          const SizedBox(height: 8),
          icon,
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.labelLg.copyWith(color: c.fg1),
          ),
          Text(sub, style: T.bodySm.copyWith(color: c.fg2)),
        ],
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: card(
              'Top customer',
              Initials(initials(top?.$1 ?? '—'), size: 36, bg: c.primaryContainer, fg: c.onPrimaryContainer),
              top?.$1 ?? 'No orders yet',
              top == null ? '' : '${rs(top.$2)} · ${top.$3} orders',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: card(
              'Fastest moving',
              fastProduct != null ? ProductArt(product: fastProduct, size: 36, fontSize: 12, radius: R.sm) : Well(L.zap, size: 36, iconSize: 18, shape: BoxShape.rectangle, radius: R.sm),
              fast?.key ?? 'Nothing sold this week',
              fast == null ? '' : '${fast.value} sold this week',
            ),
          ),
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.a, this.b, this.c);
  final List<double> a, b;
  final PremifyColors c;
  @override
  void paint(Canvas canvas, Size s) {
    final maxV = math.max(1.0, [...a, ...b].reduce(math.max));
    Offset pt(int i, double v, int n) => Offset(n == 1 ? s.width / 2 : i * s.width / (n - 1), s.height - 2 - (v / maxV) * (s.height - 8));
    final grid = Paint()
      ..color = c.border
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, s.height - 1), Offset(s.width, s.height - 1), grid);
    for (var x = 0.0; x < s.width; x += 7) {
      canvas.drawLine(Offset(x, s.height / 2), Offset(x + 3, s.height / 2), grid);
    }
    Path line(List<double> v) {
      final p = Path()..moveTo(pt(0, v[0], v.length).dx, pt(0, v[0], v.length).dy);
      for (var i = 1; i < v.length; i++) {
        p.lineTo(pt(i, v[i], v.length).dx, pt(i, v[i], v.length).dy);
      }
      return p;
    }

    final area = line(a)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(area, Paint()..color = c.primary.withValues(alpha: .14));
    canvas.drawPath(
      line(a),
      Paint()
        ..color = c.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      line(b),
      Paint()
        ..color = c.fg1
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.a != a || o.b != b || o.c != c;
}

/// AD-07 Sales report: builds a PDF on the device and shares it.
Future<void> showSalesReport(BuildContext context, List<Order> orders) => showPSheet(
  context,
  title: 'Download report',
  builder: (_) => _ReportSheet(orders: orders),
);

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.orders});
  final List<Order> orders;
  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  String _period = 'This month';
  DateTimeRange? _custom;
  final _inc = {'Summary': true, 'Orders table': true, 'Top customers': true, 'Product performance': false};
  bool _busy = false;
  File? _file;

  DateTimeRange get _range {
    final n = DateTime.now();
    return switch (_period) {
      'Last month' => DateTimeRange(start: DateTime(n.year, n.month - 1), end: DateTime(n.year, n.month).subtract(const Duration(seconds: 1))),
      'Last 30 days' => DateTimeRange(start: n.subtract(const Duration(days: 30)), end: n),
      'Custom range' => _custom ?? DateTimeRange(start: DateTime(n.year, n.month), end: n),
      _ => DateTimeRange(start: DateTime(n.year, n.month), end: n),
    };
  }

  List<Order> get _inPeriod => widget.orders.where((o) => !o.createdAt.isBefore(_range.start) && !o.createdAt.isAfter(_range.end.add(const Duration(days: 1)))).toList();

  Future<void> _build() async {
    setState(() => _busy = true);
    final list = _inPeriod;
    final paid = list.where(_counts).toList();
    final doc = pw.Document();
    final money = NumberFormat('#,##0', 'en_US');
    String r(num v) => 'Rs. ${money.format(v.round())}';
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Text('Premify LK · Sales report', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.Text('${DateFormat('d MMM yyyy').format(_range.start)} – ${DateFormat('d MMM yyyy').format(_range.end)}'),
          pw.SizedBox(height: 16),
          if (_inc['Summary']!) ...[
            pw.Text('Summary', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.Bullet(text: 'Orders: ${list.length} (${paid.length} paid)'),
            pw.Bullet(text: 'Revenue: ${r(paid.fold<num>(0, (a, o) => a + o.net))}'),
            pw.Bullet(text: 'Profit: ${r(paid.fold<num>(0, (a, o) => a + o.computedProfit))}'),
            pw.Bullet(text: 'Refunded: ${r(list.fold<num>(0, (a, o) => a + o.refundedAmount))}'),
            pw.SizedBox(height: 12),
          ],
          if (_inc['Orders table']!) ...[
            pw.Text('Orders', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.TableHelper.fromTextArray(
              headers: ['Order', 'Date', 'Customer', 'Status', 'Amount'],
              data: [
                for (final o in list) ['#${o.number}', DateFormat('d MMM').format(o.createdAt), o.customerName, o.status.staffLabel, r(o.net)],
              ],
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 12),
          ],
          if (_inc['Top customers']!) ...[
            pw.Text('Top customers', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            ...(() {
              final m = <String, num>{};
              for (final o in paid) {
                m[o.customerName] = (m[o.customerName] ?? 0) + o.net;
              }
              final e = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
              return [for (final x in e.take(10)) pw.Bullet(text: '${x.key}: ${r(x.value)}')];
            })(),
            pw.SizedBox(height: 12),
          ],
          if (_inc['Product performance']!) ...[
            pw.Text('Product performance', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            ...(() {
              final m = <String, (int, num)>{};
              for (final o in paid) {
                for (final i in o.items) {
                  final p = m[i.productName] ?? (0, 0);
                  m[i.productName] = (p.$1 + i.qty, p.$2 + i.total);
                }
              }
              final e = m.entries.toList()..sort((a, b) => b.value.$2.compareTo(a.value.$2));
              return [for (final x in e) pw.Bullet(text: '${x.key}: ${x.value.$1} sold · ${r(x.value.$2)}')];
            })(),
          ],
        ],
      ),
    );
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/premify-sales-${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf');
    await f.writeAsBytes(await doc.save());
    if (mounted) {
      setState(() {
        _busy = false;
        _file = f;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final n = _inPeriod.length;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_file != null) ...[
            const SizedBox(height: 8),
            Center(
              child: Well(L.check, size: 64, iconSize: 28, bg: c.successContainer, fg: c.success),
            ),
            const SizedBox(height: 12),
            Text(
              'Report ready',
              textAlign: TextAlign.center,
              style: T.titleLg.copyWith(color: c.fg1),
            ),
            const SizedBox(height: 4),
            Text(
              _file!.path.split('/').last,
              textAlign: TextAlign.center,
              style: T.bodySm.copyWith(color: c.fg2),
            ),
            const SizedBox(height: 20),
            Btn(
              'Share',
              icon: L.share2,
              glow: false,
              onTap: () => SharePlus.instance.share(ShareParams(files: [XFile(_file!.path)], subject: 'Premify LK sales report')),
            ),
            const SizedBox(height: 8),
            Btn('Make another', kind: BtnKind.text, height: 48, onTap: () => setState(() => _file = null)),
          ] else ...[
            Text('PERIOD', style: T.labelMd.copyWith(color: c.fg2, letterSpacing: .72)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in const ['This month', 'Last month', 'Last 30 days', 'Custom range'])
                  PChip(
                    p,
                    selected: _period == p,
                    onTap: () async {
                      if (p == 'Custom range') {
                        final r = await showDateRangePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime.now());
                        if (r == null) return;
                        _custom = r;
                      }
                      setState(() => _period = p);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('INCLUDE', style: T.labelMd.copyWith(color: c.fg2, letterSpacing: .72)),
            for (final k in _inc.keys)
              CheckRow(
                checked: _inc[k]!,
                onTap: () => setState(() => _inc[k] = !_inc[k]!),
                child: Text(k, style: T.bodyLg.copyWith(color: c.fg1)),
              ),
            const SizedBox(height: 12),
            if (n == 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AlertBanner('No orders in this period.', kind: BannerKind.info, icon: L.info),
              ),
            Btn(_busy ? 'Generating…' : 'Download PDF', loading: _busy, glow: false, onTap: n == 0 ? null : _build),
          ],
        ],
      ),
    );
  }
}
