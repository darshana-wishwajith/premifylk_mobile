import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../widgets/ui.dart';
import 'staff_state.dart';

extension StaffStatusText on OrderStatus {
  /// Staff wording from the guide's StatusBadge.
  String get staffLabel => const {
    OrderStatus.pending: 'Pending',
    OrderStatus.verified: 'Payment Verified',
    OrderStatus.processing: 'Processing',
    OrderStatus.completed: 'Completed',
    OrderStatus.cancelled: 'Cancelled',
    OrderStatus.refunded: 'Refunded',
  }[this]!;

  /// What gets written to `status` (website values).
  String get raw => const {
    OrderStatus.pending: 'pending',
    OrderStatus.verified: 'paid',
    OrderStatus.processing: 'processing',
    OrderStatus.completed: 'completed',
    OrderStatus.cancelled: 'cancelled',
    OrderStatus.refunded: 'refunded',
  }[this]!;
}

class StaffStatusBadge extends StatelessWidget {
  const StaffStatusBadge(this.status, {super.key, this.height = 22});
  final OrderStatus status;
  final double height;
  @override
  Widget build(BuildContext context) => PBadge(status.staffLabel, statusTone(context.c, status), height: height);
}

/// WEB / ANDROID / WHATSAPP / FB / MANUAL tag.
class SourceChip extends StatelessWidget {
  const SourceChip(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.xs)),
      child: Text(
        label,
        style: TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w600, fontSize: 10, height: 1, letterSpacing: .4, color: c.fg2),
      ),
    );
  }
}

/// Small rounded tag (Registered, Guest, Inactive, Lead…).
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.tone, this.icon});
  final String label;
  final Tone? tone;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = tone ?? Tone(c.fg2, c.surface2);
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(R.xs)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 11, color: t.fg), const SizedBox(width: 3)],
          Text(label, style: T.labelSm.copyWith(color: t.fg, height: 1.2)),
        ],
      ),
    );
  }
}

/// "2 h ago" style age; amber after 6 hours.
String age(DateTime d) {
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 1) return 'just now';
  if (m < 60) return '$m min ago';
  final h = m ~/ 60;
  if (h < 24) return '$h h ago';
  final days = h ~/ 24;
  return days == 1 ? 'yesterday' : '$days d ago';
}

/// Stat card used on dashboards and inventory.
class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.icon, required this.label, required this.value, this.trend, this.trendUp, this.onTap, this.valueColor});
  final IconData icon;
  final String label, value;
  final String? trend;
  final bool? trendUp;
  final VoidCallback? onTap;
  final Color? valueColor;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tfg = trendUp == null ? c.fg3 : (trendUp! ? c.success : c.error);
    return PCard(
      onTap: onTap,
      radius: R.lg,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: c.fg2),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: T.labelMd.copyWith(color: c.fg2),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w700, fontSize: 20, height: 26 / 20, letterSpacing: -.2, color: valueColor ?? c.fg1),
            ),
          ),
          if (trend != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                if (trendUp != null) Icon(trendUp! ? L.trendingUp : L.trendingDown, size: 12, color: tfg),
                if (trendUp != null) const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    trend!,
                    style: T.labelSm.copyWith(color: tfg),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 2 × 2 grid of stat cards.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += 2) ...[
        if (i > 0) const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: 8),
              Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
            ],
          ),
        ),
      ],
    ],
  );
}

/// Large page title with a count ("Orders 128").
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.count, this.actions = const [], this.padding = const EdgeInsets.fromLTRB(16, 12, 4, 8)});
  final String title;
  final String? count;
  final List<Widget> actions;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(title, style: T.headlineSm.copyWith(color: c.fg1)),
          if (count != null) ...[const SizedBox(width: 8), Text(count!, style: T.bodyMd.copyWith(color: c.fg2))],
          const Spacer(),
          ...actions,
        ],
      ),
    );
  }
}

/// Amber + FAB (admin only).
class AddFab extends StatelessWidget {
  const AddFab({super.key, required this.label, required this.onTap, this.text});
  final String label;
  final String? text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          height: 56,
          constraints: const BoxConstraints(minWidth: 56),
          padding: EdgeInsets.symmetric(horizontal: text == null ? 0 : 18),
          decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(R.lg), boxShadow: Shadows.s3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(L.plus, size: 24, color: c.onPrimary),
              if (text != null) ...[
                const SizedBox(width: 8),
                Text(
                  text!,
                  style: T.labelLg.copyWith(color: c.onPrimary, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Count chip with number ("Pending 12").
class CountChip extends StatelessWidget {
  const CountChip(this.label, {super.key, required this.selected, required this.onTap, this.count});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      selected: selected,
      button: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.short,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? c.primaryContainer : c.surface,
            borderRadius: BorderRadius.circular(R.full),
            border: Border.all(color: selected ? Colors.transparent : c.borderStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: T.labelLg.copyWith(color: selected ? c.onPrimaryContainer : c.fg1)),
              if (count != null) ...[const SizedBox(width: 6), Text(count! > 99 ? '99+' : '$count', style: T.labelSm.copyWith(color: selected ? c.onPrimaryContainer : c.fg3))],
            ],
          ),
        ),
      ),
    );
  }
}

/// Phone + WhatsApp helpers.
Future<void> callNumber(String n) => launchUrl(Uri(scheme: 'tel', path: n.replaceAll(' ', '')));
Future<void> whatsApp(String n, [String text = '']) {
  var d = n.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('0')) d = '94${d.substring(1)}';
  if (d.length == 9) d = '94$d';
  return launchUrl(Uri.parse('https://wa.me/$d${text.isEmpty ? '' : '?text=${Uri.encodeComponent(text)}'}'), mode: LaunchMode.externalApplication);
}

void copyText(BuildContext context, String text, String what) {
  Clipboard.setData(ClipboardData(text: text));
  snack(context, '$what copied');
}

/// Skeleton blocks shaped like the content (loading states).
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.heights, this.padding = const EdgeInsets.all(16)});
  final List<double> heights;
  final EdgeInsets padding;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: widget.padding,
      child: FadeTransition(
        opacity: Tween(begin: .5, end: 1.0).animate(_a),
        child: Column(
          children: [
            for (final h in widget.heights)
              Container(
                height: h,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.xl)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Order row used by the orders list and dashboards.
class StaffOrderRow extends StatelessWidget {
  const StaffOrderRow({super.key, required this.order, this.compact = false, this.onLongPress});
  final Order order;
  final bool compact;
  final VoidCallback? onLongPress;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final o = order;
    final old = isToDo(o) && DateTime.now().difference(o.createdAt).inHours >= 6;
    final summary = o.items.isEmpty ? 'No items' : o.items.map((i) => '${i.productName}${i.qty > 1 ? ' ×${i.qty}' : ''}').join(', ');
    return InkWell(
      onTap: () => context.push('/staff/order/${o.id}'),
      onLongPress: onLongPress,
      child: Container(
        constraints: BoxConstraints(minHeight: compact ? 64 : 80),
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: compact ? 8 : 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.border)),
        ),
        child: compact
            ? Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '#${o.number}',
                          style: T.monoMd.copyWith(fontWeight: FontWeight.w600, color: c.fg1),
                        ),
                        Text(
                          '${o.customerName} · $summary',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.bodySm.copyWith(color: c.fg2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StaffStatusBadge(o.status),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '#${o.number}',
                        style: T.monoMd.copyWith(fontWeight: FontWeight.w600, color: c.fg1),
                      ),
                      const SizedBox(width: 8),
                      SourceChip(o.sourceLabel),
                      const Spacer(),
                      Text(age(o.createdAt), style: T.labelSm.copyWith(color: old ? c.pending.fg : c.fg3)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text.rich(
                    TextSpan(
                      text: o.customerName.isEmpty ? o.customerEmail : o.customerName,
                      style: T.titleSm.copyWith(color: c.fg1),
                      children: [
                        if (o.customerWhatsapp.isNotEmpty)
                          TextSpan(
                            text: '  ${o.customerWhatsapp}',
                            style: T.bodySm.copyWith(color: c.fg3),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.bodySm.copyWith(color: c.fg2),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      StaffStatusBadge(o.status),
                      const Spacer(),
                      if (o.refundedAmount > 0) ...[
                        Text(
                          rs(o.amount),
                          style: T.bodySm.copyWith(color: c.fg3, decoration: TextDecoration.lineThrough, decorationColor: c.fg3),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        rs(o.net),
                        style: const TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w700, fontSize: 15, height: 20 / 15).copyWith(color: c.fg1),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

/// Section card with a title row.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.children, this.trailing, this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14)});
  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: T.titleSm.copyWith(color: c.fg1)),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

Widget kv(BuildContext context, String k, String v, {Color? color, bool bold = false, bool mono = false}) {
  final c = context.c;
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(k, style: T.bodyMd.copyWith(color: c.fg2)),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: (mono ? T.monoMd : T.bodyMd).copyWith(color: color ?? c.fg1, fontWeight: bold ? FontWeight.w600 : null),
          ),
        ),
      ],
    ),
  );
}

/// Material date-range-style helper text ("1 Dec – 10 Dec").
String rangeLabel((DateTime, DateTime) r) => '${dayMonth(r.$1)} – ${dayMonth(r.$2)}';
