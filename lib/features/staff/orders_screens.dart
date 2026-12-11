import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'order_actions.dart';
import 'staff_common.dart';
import 'staff_state.dart';

/// AD-09 Orders list / MG-10 Order queue.
class StaffOrdersScreen extends ConsumerStatefulWidget {
  const StaffOrdersScreen({super.key});
  @override
  ConsumerState<StaffOrdersScreen> createState() => _StaffOrdersScreenState();
}

class _StaffOrdersScreenState extends ConsumerState<StaffOrdersScreen> {
  late final _q = TextEditingController(text: ref.read(orderQueryProvider));
  OrderStatus? _status;
  bool _todo = true;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final admin = ref.watch(isAdminProvider);
    ref.listen(orderQueryProvider, (_, q) => setState(() => _q.text = q));
    final range = ref.watch(orderRangeProvider);
    final async = ref.watch(staffOrdersProvider);
    final all = async.value ?? const <Order>[];
    final q = _q.text.trim().toLowerCase().replaceAll('#', '');
    final digits = q.replaceAll(RegExp(r'\D'), '');
    bool matchQ(Order o) =>
        q.isEmpty ||
        o.number.toLowerCase().startsWith(q) ||
        o.customerName.toLowerCase().contains(q) ||
        o.customerEmail.toLowerCase().contains(q) ||
        (digits.length >= 3 && o.customerWhatsapp.replaceAll(RegExp(r'\D'), '').contains(digits));
    bool matchRange(Order o) => range == null || (!o.createdAt.toLocal().isBefore(range.$1) && o.createdAt.toLocal().isBefore(range.$2.add(const Duration(days: 1))));
    final base = all.where((o) => matchQ(o) && matchRange(o) && (admin || !_todo || isToDo(o))).toList();
    var rows = base.where((o) => _status == null || o.status == _status).toList();
    if (!admin && _todo) rows = rows.reversed.toList();
    final counts = {for (final s in OrderStatus.values) s: base.where((o) => o.status == s).length};
    final visibleStatuses = !admin && _todo ? const [OrderStatus.pending, OrderStatus.verified, OrderStatus.processing] : OrderStatus.values;

    return Scaffold(
      backgroundColor: c.bg,
      floatingActionButton: admin ? AddFab(label: 'New manual order', onTap: () => context.push('/staff/new-order')) : null,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageTitle('Orders', count: '${all.length}', padding: const EdgeInsets.fromLTRB(16, 12, 16, 10)),
            if (!admin)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Segmented<bool>(
                  options: const [true, false],
                  value: _todo,
                  labels: const {true: 'To do', false: 'All'},
                  onChanged: (v) => setState(() {
                    _todo = v;
                    _status = null;
                  }),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _SearchBox(
                controller: _q,
                hint: '#ID, name, phone or email',
                onChanged: (v) {
                  ref.read(orderQueryProvider.notifier).set(v);
                  setState(() {});
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: ChipRow(
                children: [
                  CountChip('All', selected: _status == null, count: base.length, onTap: () => setState(() => _status = null)),
                  for (final s in visibleStatuses) CountChip(s == OrderStatus.verified ? 'Verified' : s.staffLabel, selected: _status == s, count: counts[s], onTap: () => setState(() => _status = s)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.border)),
              ),
              child: Row(
                children: [
                  Btn('Date range', icon: L.calendar, kind: BtnKind.outline, height: 36, expand: false, padding: 12, radius: R.full, textStyle: T.labelLg, onTap: () => context.push('/staff/range')),
                  if (range != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      height: 36,
                      padding: const EdgeInsets.only(left: 12),
                      decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(R.full)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(rangeLabel(range), style: T.labelLg.copyWith(color: c.onPrimaryContainer)),
                          IconBtn(L.x, label: 'Clear date range', dimension: 36, size: 14, color: c.onPrimaryContainer, onTap: () => ref.read(orderRangeProvider.notifier).set(null)),
                        ],
                      ),
                    ),
                  ],
                  const Spacer(),
                  Text(!admin && _todo ? 'Oldest first' : 'Newest first', style: T.labelMd.copyWith(color: c.fg3)),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: c.primary,
                onRefresh: () async {
                  ref.invalidate(staffOrdersProvider);
                  try {
                    await ref.read(staffOrdersProvider.future);
                  } catch (_) {}
                },
                child: async.isLoading && !async.hasValue
                    ? ListView(
                        children: const [
                          Skeleton(heights: [80, 80, 80, 80, 80]),
                        ],
                      )
                    : async.hasError && !async.hasValue
                    ? ListView(
                        children: [ErrorRetry(error: async.error!, onRetry: () => ref.invalidate(staffOrdersProvider))],
                      )
                    : rows.isEmpty
                    ? ListView(
                        children: [
                          EmptyState(
                            icon: !admin && _todo && q.isEmpty && range == null ? L.circleCheck : L.search,
                            title: !admin && _todo && q.isEmpty && range == null ? 'Queue clear – nice work' : 'No orders match',
                            body: !admin && _todo && q.isEmpty && range == null ? 'New orders will show up here.' : 'Try another search, status or date range.',
                            action: q.isEmpty && range == null && _status == null ? null : 'Clear filters',
                            outlineAction: true,
                            onAction: () {
                              _q.clear();
                              ref.read(orderQueryProvider.notifier).set('');
                              ref.read(orderRangeProvider.notifier).set(null);
                              setState(() => _status = null);
                            },
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 88),
                        itemCount: rows.length,
                        itemBuilder: (_, i) => StaffOrderRow(order: rows[i], onLongPress: () => showStatusSheet(context, ref, rows[i])),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: 48,
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.full)),
      child: Row(
        children: [
          const SizedBox(width: 14),
          Icon(L.search, size: 20, color: c.fg2),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: T.bodyLg.copyWith(color: c.fg1),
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
                onChanged('');
              },
            ),
        ],
      ),
    );
  }
}

/// Shared search box for staff lists.
class StaffSearch extends StatelessWidget {
  const StaffSearch({super.key, required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => _SearchBox(controller: controller, hint: hint, onChanged: onChanged);
}

/// AD-10 / MG-11 Date-range picker with presets.
class DateRangeScreen extends ConsumerStatefulWidget {
  const DateRangeScreen({super.key});
  @override
  ConsumerState<DateRangeScreen> createState() => _DateRangeScreenState();
}

class _DateRangeScreenState extends ConsumerState<DateRangeScreen> {
  late (DateTime, DateTime)? _r = ref.read(orderRangeProvider);
  DateTime? _start;
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _preset(String p) {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    setState(() {
      _start = null;
      _r = switch (p) {
        'Today' => (today, today),
        'Yesterday' => (today.subtract(const Duration(days: 1)), today.subtract(const Duration(days: 1))),
        'Last 7 days' => (today.subtract(const Duration(days: 6)), today),
        'Last 30 days' => (today.subtract(const Duration(days: 29)), today),
        _ => (DateTime(n.year, n.month), today),
      };
      _month = DateTime(_r!.$2.year, _r!.$2.month);
    });
  }

  void _tap(DateTime d) {
    setState(() {
      if (_start == null) {
        _start = d;
        _r = (d, d);
      } else {
        _r = d.isBefore(_start!) ? (d, _start!) : (_start!, d);
        _start = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final first = DateTime(_month.year, _month.month);
    final lead = first.weekday % 7;
    final daysIn = DateUtils.getDaysInMonth(_month.year, _month.month);
    final today = DateUtils.dateOnly(DateTime.now());
    return Screen(
      bg: c.surface,
      bottom: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Btn(
                'Clear',
                kind: BtnKind.text,
                height: 48,
                expand: false,
                onTap: () {
                  ref.read(orderRangeProvider.notifier).set(null);
                  context.pop();
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Btn(
                  'Apply',
                  height: 48,
                  glow: false,
                  textStyle: T.cta,
                  onTap: _r == null
                      ? null
                      : () {
                          ref.read(orderRangeProvider.notifier).set(_r);
                          context.pop();
                        },
                ),
              ),
            ],
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(title: 'Select dates', backIcon: L.x, height: 56),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Selected range', style: T.labelMd.copyWith(color: c.fg2)),
                Text(_r == null ? 'Pick a start date' : rangeLabel(_r!), style: T.headlineSm.copyWith(color: c.fg1)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: ChipRow(
              children: [
                for (final p in const ['Today', 'Yesterday', 'Last 7 days', 'Last 30 days', 'This month']) PChip(p, selected: false, onTap: () => _preset(p)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                IconBtn(L.chevronLeft, label: 'Previous month', onTap: () => setState(() => _month = DateTime(_month.year, _month.month - 1))),
                Expanded(
                  child: Text(
                    DateFormatX.monthYear(_month),
                    textAlign: TextAlign.center,
                    style: T.titleSm.copyWith(color: c.fg1),
                  ),
                ),
                IconBtn(L.chevronRight, label: 'Next month', onTap: _month.isBefore(DateTime(today.year, today.month)) ? () => setState(() => _month = DateTime(_month.year, _month.month + 1)) : null),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: GridView.count(
                crossAxisCount: 7,
                childAspectRatio: 1.05,
                children: [
                  for (final w in const ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                    Center(
                      child: Text(w, style: T.labelMd.copyWith(color: c.fg3)),
                    ),
                  for (var i = 0; i < lead; i++) const SizedBox(),
                  for (var d = 1; d <= daysIn; d++)
                    Builder(
                      builder: (_) {
                        final day = DateTime(_month.year, _month.month, d);
                        final inR = _r != null && !day.isBefore(_r!.$1) && !day.isAfter(_r!.$2);
                        final edge = _r != null && (DateUtils.isSameDay(day, _r!.$1) || DateUtils.isSameDay(day, _r!.$2));
                        final future = day.isAfter(today);
                        return Container(
                          color: inR && !edge ? c.primaryContainer : Colors.transparent,
                          alignment: Alignment.center,
                          child: Semantics(
                            button: true,
                            selected: edge,
                            label: dayMonthYear(day),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: future ? null : () => _tap(day),
                              child: Container(
                                width: 40,
                                height: 40,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: edge ? c.primary : null,
                                  border: DateUtils.isSameDay(day, today) && !edge ? Border.all(color: c.borderStrong) : null,
                                ),
                                child: Text(
                                  '$d',
                                  style: T.bodyMd.copyWith(color: future ? c.fgDisabled : (edge ? c.onPrimary : c.fg1), fontWeight: edge ? FontWeight.w600 : null),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

abstract final class DateFormatX {
  static String monthYear(DateTime d) => '${const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][d.month - 1]} ${d.year}';
}

/// AD-08 / MG-09 Notifications.
class StaffNotificationsScreen extends ConsumerStatefulWidget {
  const StaffNotificationsScreen({super.key});
  @override
  ConsumerState<StaffNotificationsScreen> createState() => _StaffNotificationsScreenState();
}

class _StaffNotificationsScreenState extends ConsumerState<StaffNotificationsScreen> {
  String _f = 'All';
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final prefs = ref.watch(notifPrefsProvider);
    final all = ref
        .watch(staffNotificationsProvider)
        .where(
          (n) =>
              prefs[n.kind == 'order'
                  ? 'orders'
                  : n.kind == 'slip'
                  ? 'slips'
                  : n.kind == 'ticket'
                  ? 'tickets'
                  : n.kind] ??
              true,
        )
        .toList();
    final read = ref.watch(readNotifsProvider);
    const kinds = {'Orders': 'order', 'Slips': 'slip', 'Stock': 'stock', 'Support': 'ticket', 'Chat': 'chat'};
    final list = all.where((n) => _f == 'All' || n.kind == kinds[_f]).toList();
    final today = DateUtils.dateOnly(DateTime.now());
    final groups = [('Today', list.where((n) => !n.at.toLocal().isBefore(today)).toList()), ('Earlier', list.where((n) => n.at.toLocal().isBefore(today)).toList())].where((g) => g.$2.isNotEmpty);
    (IconData, Tone) look(String k) => switch (k) {
      'order' => (L.receiptText, Tone(c.onPrimaryContainer, c.primaryContainer)),
      'slip' => (L.image, c.verified),
      'stock' => (L.triangleAlert, c.pending),
      'ticket' => (L.lifeBuoy, Tone(c.info, c.infoContainer)),
      _ => (L.messageCircle, c.processing),
    };
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(
            height: 56,
            actions: [
              if (list.any((n) => !read.contains(n.id))) LinkBtn('Mark all read', onTap: () => ref.read(readNotifsProvider.notifier).markAll(all.map((n) => n.id))),
              const SizedBox(width: 8),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Notifications', style: T.headlineSm.copyWith(color: c.fg1)),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ChipRow(
              children: [
                for (final f in ['All', ...kinds.keys]) PChip(f, selected: _f == f, onTap: () => setState(() => _f = f)),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? ListView(
                    children: const [EmptyState(icon: L.bell, big: true, title: 'No notifications', body: 'New orders, slips and stock alerts will appear here.')],
                  )
                : ListView(
                    children: [
                      for (final (title, items) in groups) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Text(title.toUpperCase(), style: T.labelMd.copyWith(color: c.fg2, letterSpacing: .72)),
                        ),
                        for (final n in items)
                          Builder(
                            builder: (_) {
                              final unread = !read.contains(n.id);
                              final (icon, tone) = look(n.kind);
                              return Material(
                                color: unread ? c.primaryContainer.withValues(alpha: .5) : Colors.transparent,
                                child: InkWell(
                                  onTap: () {
                                    ref.read(readNotifsProvider.notifier).markAll([n.id]);
                                    if (n.route != null) context.push(n.route!);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Well(icon, size: 40, iconSize: 18, bg: tone.bg, fg: tone.fg),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Expanded(
                                                    child: Text(n.title, style: T.titleSm.copyWith(color: c.fg1)),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(shortStamp(n.at), style: T.labelSm.copyWith(color: c.fg3)),
                                                ],
                                              ),
                                              Text(
                                                n.sub,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: T.bodyMd.copyWith(color: c.fg2),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (unread)
                                          Container(
                                            margin: const EdgeInsets.only(left: 12, top: 6),
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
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

/// Keeps the user import referenced for role checks in this file.
UserRole? roleOf(WidgetRef ref) => ref.read(userProvider)?.role;
