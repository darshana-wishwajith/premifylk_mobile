import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/staff_backend.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/ui.dart';
import '../help/support_screens.dart';
import '../shell.dart';
import 'orders_screens.dart';
import 'staff_common.dart';
import 'staff_state.dart';

// ------------------------------------------------------------ AD-35 / MG-21 (+ AD-37 FAQ tab)

class SupportDeskScreen extends ConsumerStatefulWidget {
  const SupportDeskScreen({super.key});
  @override
  ConsumerState<SupportDeskScreen> createState() => _SupportDeskScreenState();
}

class _SupportDeskScreenState extends ConsumerState<SupportDeskScreen> {
  bool _faq = false;
  TicketStatus _s = TicketStatus.pending;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final admin = ref.watch(isAdminProvider);
    final async = ref.watch(staffTicketsProvider);
    final all = async.value ?? const <Ticket>[];
    final list = all.where((t) => t.status == _s).toList();
    return Scaffold(
      backgroundColor: c.bg,
      floatingActionButton: admin && _faq ? AddFab(label: 'Add FAQ', text: 'Add FAQ', onTap: () => showFaqEditor(context, ref, null)) : null,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TopBar(title: 'Support desk'),
            if (admin)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Segmented<bool>(options: const [false, true], value: _faq, labels: const {false: 'Tickets', true: 'FAQ'}, onChanged: (v) => setState(() => _faq = v)),
              ),
            if (_faq)
              const Expanded(child: _FaqManager())
            else ...[
              ChipRow(
                children: [for (final s in TicketStatus.values) CountChip(ticketLook(c, s).$1, selected: _s == s, count: all.where((t) => t.status == s).length, onTap: () => setState(() => _s = s))],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: RefreshIndicator(
                  color: c.primary,
                  onRefresh: () async => ref.invalidate(staffTicketsProvider),
                  child: async.isLoading && !async.hasValue
                      ? ListView(
                          children: const [
                            Skeleton(heights: [64, 64, 64]),
                          ],
                        )
                      : list.isEmpty
                      ? ListView(
                          children: [
                            EmptyState(
                              icon: L.circleCheck,
                              title: _s == TicketStatus.closed ? 'No closed tickets' : 'All caught up',
                              body: _s == TicketStatus.closed ? 'Solved tickets appear here.' : 'No customers are waiting for a reply.',
                            ),
                          ],
                        )
                      : ListView.builder(
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            final t = list[i];
                            final (label, tone) = ticketLook(c, t.status);
                            return InkWell(
                              onTap: () => context.push('/staff/ticket/${t.id}'),
                              child: Container(
                                constraints: const BoxConstraints(minHeight: 72),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                decoration: BoxDecoration(
                                  border: Border(bottom: BorderSide(color: c.border)),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  t.subject,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: T.titleSm.copyWith(color: c.fg1),
                                                ),
                                              ),
                                              if (t.priority == 'High') ...[const SizedBox(width: 6), Tag('High', tone: c.cancelled)],
                                            ],
                                          ),
                                          Text('${t.customerName} · ${shortStamp(t.updatedAt ?? t.createdAt)}', style: T.bodySm.copyWith(color: c.fg2)),
                                        ],
                                      ),
                                    ),
                                    PBadge(label, tone, height: 22),
                                    if (t.awaitingStaff)
                                      Container(
                                        margin: const EdgeInsets.only(left: 8),
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FaqManager extends ConsumerStatefulWidget {
  const _FaqManager();
  @override
  ConsumerState<_FaqManager> createState() => _FaqManagerState();
}

class _FaqManagerState extends ConsumerState<_FaqManager> {
  final _q = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final all = ref.watch(staffFaqsProvider).value ?? const <Faq>[];
    final q = _q.text.trim().toLowerCase();
    final list = all.where((f) => q.isEmpty || '${f.question} ${f.answer}'.toLowerCase().contains(q)).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: StaffSearch(controller: _q, hint: 'Search questions', onChanged: (_) => setState(() {})),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: list.isEmpty
              ? const EmptyState(icon: L.info, title: 'No questions yet', body: 'Add the questions customers ask most.')
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final f = list[i];
                    return Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: c.border)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(f.question, style: T.titleSm.copyWith(color: c.fg1)),
                                Text(
                                  f.answer,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.bodySm.copyWith(color: c.fg2),
                                ),
                              ],
                            ),
                          ),
                          IconBtn(L.pencil, label: 'Edit', size: 18, color: c.fg2, onTap: () => showFaqEditor(context, ref, f)),
                          IconBtn(
                            L.trash2,
                            label: 'Delete',
                            size: 18,
                            color: c.fg2,
                            onTap: () async {
                              if (!await showPDialog(
                                context,
                                icon: L.trash2,
                                title: 'Delete this question?',
                                body: 'It disappears from the customer Home and Help centre.',
                                okLabel: 'Delete',
                                danger: true,
                              )) {
                                return;
                              }
                              try {
                                await ref.read(staffRepoProvider).deleteFaq(f.id);
                                ref.invalidate(staffFaqsProvider);
                                ref.invalidate(faqsProvider);
                              } on AppError catch (e) {
                                if (context.mounted) snack(context, e.message);
                              }
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

Future<void> showFaqEditor(BuildContext context, WidgetRef ref, Faq? f) {
  final q = TextEditingController(text: f?.question ?? ''), a = TextEditingController(text: f?.answer ?? '');
  return showPSheet(
    context,
    title: f == null ? 'Add FAQ' : 'Edit FAQ',
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PField(label: 'Question', controller: q),
            const SizedBox(height: 14),
            PField(label: 'Answer', controller: a, maxLines: 5),
            const SizedBox(height: 20),
            Btn(
              'Save',
              glow: false,
              onTap: () async {
                if (q.text.trim().isEmpty || a.text.trim().isEmpty) return snack(ctx, 'Add a question and an answer');
                try {
                  await ref.read(staffRepoProvider).saveFaq(f?.id, q.text, a.text);
                  ref.invalidate(staffFaqsProvider);
                  ref.invalidate(faqsProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
                } on AppError catch (e) {
                  if (ctx.mounted) snack(ctx, e.message);
                }
              },
            ),
            const SizedBox(height: 8),
            Text(
              'Shown to customers immediately.',
              textAlign: TextAlign.center,
              style: T.bodySm.copyWith(color: ctx.c.fg3),
            ),
          ],
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------ AD-36 / MG-22

class StaffTicketScreen extends ConsumerStatefulWidget {
  const StaffTicketScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<StaffTicketScreen> createState() => _StaffTicketScreenState();
}

class _StaffTicketScreenState extends ConsumerState<StaffTicketScreen> {
  final _reply = TextEditingController();
  Ticket? _local;

  Future<void> _update(Ticket t, {List<TicketReply>? replies, TicketStatus? status}) async {
    setState(() => _local = replies == null ? t.withReplies(t.replies, status: status) : t.withReplies(replies, status: status));
    try {
      _local = await ref.read(staffRepoProvider).updateTicket(t, replies: replies, status: status);
      ref.invalidate(staffTicketsProvider);
      if (mounted) setState(() {});
    } on AppError catch (e) {
      if (mounted) {
        setState(() => _local = t);
        snack(context, e.message);
      }
    }
  }

  Future<void> _send(Ticket t) async {
    final text = _reply.text.trim();
    if (text.isEmpty) return;
    final me = ref.read(userProvider)!;
    _reply.clear();
    await _update(
      t,
      replies: [
        ...t.replies,
        TicketReply(text: text, author: me.firstName, at: DateTime.now(), fromCustomer: false, role: me.role == UserRole.admin ? 'Support' : 'Manager'),
      ],
      status: t.status == TicketStatus.pending ? TicketStatus.processing : null,
    );
  }

  Future<void> _insertFaq() async {
    final faqs = ref.read(staffFaqsProvider).value ?? await ref.read(staffFaqsProvider.future).catchError((_) => <Faq>[]);
    if (!mounted) return;
    final f = await showPSheet<Faq>(
      context,
      title: 'Insert FAQ answer',
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          for (final f in faqs)
            ListTile(
              title: Text(f.question, style: T.titleSm.copyWith(color: ctx.c.fg1)),
              subtitle: Text(f.answer, maxLines: 2, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.pop(ctx, f),
            ),
          if (faqs.isEmpty) const EmptyState(icon: L.info, title: 'No FAQ yet', body: 'The owner can add answers in Support desk → FAQ.'),
        ],
      ),
    );
    if (f != null) setState(() => _reply.text = '${_reply.text}${_reply.text.isEmpty ? '' : '\n'}${f.answer}');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = _local ?? (ref.watch(staffTicketsProvider).value ?? const <Ticket>[]).where((x) => x.id == widget.id).firstOrNull;
    if (t == null) {
      return Screen(
        child: Column(
          children: [
            const TopBar(),
            const Expanded(child: Loading()),
          ],
        ),
      );
    }
    final closed = t.status == TicketStatus.closed;
    return Screen(
      bottom: closed
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.border)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: _insertFaq,
                          icon: Icon(L.info, size: 16, color: c.onPrimaryContainer),
                          label: Text('Insert FAQ answer', style: T.labelLg.copyWith(color: c.onPrimaryContainer)),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => _update(t, status: TicketStatus.closed),
                          icon: Icon(L.check, size: 16, color: c.success),
                          label: Text('Close ticket', style: T.labelLg.copyWith(color: c.success)),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Composer(controller: _reply, hint: 'Write a reply', onChanged: () => setState(() {}), onSubmit: () => _send(t)),
                        ),
                        const SizedBox(width: 4),
                        SendButton(enabled: _reply.text.trim().isNotEmpty, onTap: () => _send(t), label: 'Send reply'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(title: t.subject, border: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                PCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Initials(initials(t.customerName), size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.customerName, style: T.titleSm.copyWith(color: c.fg1)),
                            Text(t.customerEmail, style: T.bodySm.copyWith(color: c.fg2)),
                          ],
                        ),
                      ),
                      LinkBtn(
                        'View orders',
                        onTap: () {
                          ref.read(orderQueryProvider.notifier).set(t.customerEmail);
                          context.go('/staff/orders');
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Segmented<TicketStatus>(
                  options: TicketStatus.values,
                  value: t.status,
                  labels: {for (final s in TicketStatus.values) s: ticketLook(c, s).$1},
                  onChanged: (s) => _update(t, status: s),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(right: 32),
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.lg)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(t.customerName, style: T.labelLg.copyWith(color: c.fg1)),
                          if (t.priority == 'High') ...[const SizedBox(width: 6), Tag('High', tone: c.cancelled)],
                          const Spacer(),
                          Text(dayMonthTime(t.createdAt), style: T.labelSm.copyWith(color: c.fg3)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(t.message, style: T.bodyMd.copyWith(color: c.fg1)),
                    ],
                  ),
                ),
                for (final r in t.replies)
                  Container(
                    margin: EdgeInsets.only(top: 10, left: r.fromCustomer ? 0 : 32, right: r.fromCustomer ? 32 : 0),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: r.fromCustomer ? c.surface2 : c.primaryContainer, borderRadius: BorderRadius.circular(R.lg)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(r.fromCustomer ? t.customerName : r.author, style: T.labelLg.copyWith(color: c.fg1)),
                            const Spacer(),
                            Text(dayMonthTime(r.at), style: T.labelSm.copyWith(color: c.fg3)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(r.text, style: T.bodyMd.copyWith(color: c.fg1)),
                      ],
                    ),
                  ),
                if (closed) ...[const SizedBox(height: 16), const AlertBanner('This ticket is closed. Reopen it with the status selector to reply.', kind: BannerKind.info, icon: L.info)],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ AD-38 / AD-39

class SubscribersScreen extends ConsumerStatefulWidget {
  const SubscribersScreen({super.key});
  @override
  ConsumerState<SubscribersScreen> createState() => _SubscribersScreenState();
}

class _SubscribersScreenState extends ConsumerState<SubscribersScreen> {
  final _q = TextEditingController();
  bool? _active;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final async = ref.watch(staffSubscribersProvider);
    final all = async.value ?? const <Subscriber>[];
    final q = _q.text.trim().toLowerCase();
    final list = all.where((s) => (q.isEmpty || s.email.toLowerCase().contains(q)) && (_active == null || s.active == _active)).toList();
    final month = DateTime(DateTime.now().year, DateTime.now().month);
    return Screen(
      bottom: StickyBar(
        child: Btn('Compose newsletter', icon: L.mail, onTap: () => context.push('/staff/newsletter')),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'Subscribers'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: StatCard(icon: L.mail, label: 'Active', value: '${all.where((s) => s.active).length}'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatCard(icon: L.userX, label: 'Unsubscribed', value: '${all.where((s) => !s.active).length}'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatCard(icon: L.userPlus, label: 'This month', value: '${all.where((s) => s.createdAt.isAfter(month)).length}'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: StaffSearch(controller: _q, hint: 'Search email', onChanged: (_) => setState(() {})),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: ChipRow(
              children: [
                PChip('All', selected: _active == null, onTap: () => setState(() => _active = null)),
                PChip('Active', selected: _active == true, onTap: () => setState(() => _active = true)),
                PChip('Unsubscribed', selected: _active == false, onTap: () => setState(() => _active = false)),
              ],
            ),
          ),
          Expanded(
            child: async.isLoading && !async.hasValue
                ? const Skeleton(heights: [56, 56, 56])
                : list.isEmpty
                ? const EmptyState(icon: L.mail, title: 'No subscribers', body: 'People who sign up for deals appear here.')
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final s = list[i];
                      return Container(
                        constraints: const BoxConstraints(minHeight: 60),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: c.border)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.email, style: T.labelLg.copyWith(color: c.fg1)),
                                  Text('${s.source} · ${dayMonthYear(s.createdAt)}', style: T.bodySm.copyWith(color: c.fg3)),
                                ],
                              ),
                            ),
                            PBadge(s.active ? 'Active' : 'Unsubscribed', s.active ? c.completed : c.refunded, height: 22),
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

class NewsletterScreen extends ConsumerStatefulWidget {
  const NewsletterScreen({super.key});
  @override
  ConsumerState<NewsletterScreen> createState() => _NewsletterScreenState();
}

class _NewsletterScreenState extends ConsumerState<NewsletterScreen> {
  final _subject = TextEditingController(), _body = TextEditingController();
  bool _preview = false, _busy = false;
  String? _result;

  void _wrap(String before, [String after = '']) {
    final s = _body.selection;
    final t = _body.text;
    if (!s.isValid) {
      _body.text = '$t$before$after';
      return;
    }
    _body.text = t.replaceRange(s.start, s.end, '$before${t.substring(s.start, s.end)}$after');
    _body.selection = TextSelection.collapsed(offset: s.end + before.length + after.length);
    setState(() {});
  }

  /// Small markdown-like markup → email HTML.
  String get _html {
    final esc = _body.text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
    final lines = esc.split('\n');
    final out = StringBuffer();
    var inList = false;
    for (final l in lines) {
      if (l.startsWith('- ')) {
        if (!inList) out.write('<ul>');
        inList = true;
        out.write('<li>${_inline(l.substring(2))}</li>');
      } else {
        if (inList) out.write('</ul>');
        inList = false;
        if (l.trim().isNotEmpty) out.write('<p>${_inline(l)}</p>');
      }
    }
    if (inList) out.write('</ul>');
    return out.toString();
  }

  String _inline(String s) => s
      .replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => '<b>${m[1]}</b>')
      .replaceAllMapped(RegExp(r'!\[\]\((https?://[^)]+)\)'), (m) => '<img src="${m[1]}" style="max-width:100%;border-radius:8px">')
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\((https?://[^)]+)\)'), (m) => '<a href="${m[2]}" style="color:#B45309">${m[1]}</a>');

  Future<void> _send(int n) async {
    if (_subject.text.trim().isEmpty || _body.text.trim().isEmpty) return snack(context, 'Add a subject and a message');
    if (!await showPDialog(context, icon: L.send, title: 'Send to $n subscribers?', body: "This can't be undone.", okLabel: 'Send')) return;
    setState(() => _busy = true);
    try {
      final r = await ref.read(staffRepoProvider).api('newsletter', {'subject': _subject.text.trim(), 'html': _html});
      if (mounted) setState(() => _result = 'Sent to ${r['sent']}${(r['failed'] ?? 0) > 0 ? ' – ${r['failed']} failed' : ''}');
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final n = (ref.watch(staffSubscribersProvider).value ?? const <Subscriber>[]).where((s) => s.active).length;
    if (_result != null) {
      return Screen(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Spacer(),
              Well(L.check, size: 96, iconSize: 48, bg: c.successContainer, fg: c.success),
              const SizedBox(height: 16),
              Text('Newsletter sent', style: T.headlineSm.copyWith(color: c.fg1)),
              const SizedBox(height: 8),
              Text(_result!, style: T.bodyMd.copyWith(color: c.fg2)),
              const Spacer(),
              Btn('Done', glow: false, onTap: () => context.pop()),
            ],
          ),
        ),
      );
    }
    return Screen(
      bottom: StickyBar(
        child: Btn('Send', icon: L.send, loading: _busy, onTap: n == 0 ? null : () => _send(n)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(
            title: 'Compose newsletter',
            actions: [
              TextButton(
                onPressed: () => setState(() => _preview = !_preview),
                child: Text(_preview ? 'Edit' : 'Preview', style: T.labelLg.copyWith(color: c.onPrimaryContainer)),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.lg)),
                  child: Row(
                    children: [
                      Icon(L.users, size: 18, color: c.fg2),
                      const SizedBox(width: 10),
                      Text('All active subscribers – $n', style: T.labelLg.copyWith(color: c.fg1)),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                PField(label: 'Subject', controller: _subject, onChanged: (_) => setState(() {})),
                const SizedBox(height: 14),
                if (_preview)
                  Container(
                    decoration: BoxDecoration(
                      color: Palette.neutral0,
                      borderRadius: BorderRadius.circular(R.lg),
                      border: Border.all(color: c.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          color: Palette.neutral900,
                          padding: const EdgeInsets.all(18),
                          child: const Text(
                            'PREMIFY LK',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: T.sans, fontWeight: FontWeight.w700, fontSize: 20, color: Palette.amber500),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_subject.text, style: T.titleMd.copyWith(color: Palette.neutral900)),
                              const SizedBox(height: 10),
                              Text(_body.text.replaceAll('**', ''), style: T.bodyMd.copyWith(color: Palette.neutral800)),
                            ],
                          ),
                        ),
                        Container(
                          color: Palette.neutral100,
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            'You subscribed to Premify LK deals. Unsubscribe',
                            textAlign: TextAlign.center,
                            style: T.bodySm.copyWith(color: Palette.neutral500),
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  Row(
                    children: [
                      IconBtn(L.bold, label: 'Bold', size: 18, onTap: () => _wrap('**', '**')),
                      IconBtn(L.link2, label: 'Link', size: 18, onTap: () => _wrap('[', '](https://)')),
                      IconBtn(L.image, label: 'Image', size: 18, onTap: () => _wrap('![](', ')')),
                      IconBtn(L.list, label: 'Bullet list', size: 18, onTap: () => _wrap('\n- ')),
                    ],
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(R.lg),
                      border: Border.all(color: c.borderStrong),
                    ),
                    child: TextField(
                      controller: _body,
                      minLines: 10,
                      maxLines: 20,
                      style: T.bodyLg.copyWith(color: c.fg1),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.all(14),
                        hintText: 'Write your message. **bold**, [link](https://…), - bullets',
                        hintStyle: T.bodyLg.copyWith(color: c.fg3),
                      ),
                    ),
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

// ------------------------------------------------------------ AD-40 / MG-23

class StaffChatInbox extends ConsumerStatefulWidget {
  const StaffChatInbox({super.key});
  @override
  ConsumerState<StaffChatInbox> createState() => _StaffChatInboxState();
}

class _StaffChatInboxState extends ConsumerState<StaffChatInbox> {
  final _q = TextEditingController();
  bool _unread = false;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final me = ref.watch(userProvider)?.id;
    final all = ref.watch(conversationsProvider);
    final loading = ref.watch(staffChatProvider).isLoading && !ref.watch(staffChatProvider).hasValue;
    final q = _q.text.trim().toLowerCase();
    final list = all.where((cv) => (!_unread || cv.unread > 0) && (q.isEmpty || '${cv.name} ${cv.email}'.toLowerCase().contains(q))).toList();
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageTitle('Chat', padding: EdgeInsets.fromLTRB(16, 12, 16, 10)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StaffSearch(controller: _q, hint: 'Search customers', onChanged: (_) => setState(() {})),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: ChipRow(
              children: [
                PChip('All', selected: !_unread, onTap: () => setState(() => _unread = false)),
                CountChip('Unread', selected: _unread, count: all.where((x) => x.unread > 0).length, onTap: () => setState(() => _unread = true)),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: c.primary,
              onRefresh: () async => ref.invalidate(staffChatProvider),
              child: loading
                  ? ListView(
                      children: const [
                        Skeleton(heights: [64, 64, 64]),
                      ],
                    )
                  : list.isEmpty
                  ? ListView(
                      children: const [EmptyState(icon: L.messageCircle, big: true, title: 'No conversations', body: 'Customer chats appear here as soon as they message you.')],
                    )
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final cv = list[i];
                        return InkWell(
                          onTap: () => context.push('/staff/chat/${cv.otherId}'),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 72),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              child: Row(
                                children: [
                                  Initials(initials(cv.name), size: 48, style: T.labelLg),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(cv.name, style: T.titleSm.copyWith(color: c.fg1)),
                                            ),
                                            Text(shortStamp(cv.last.sentAt), style: T.labelSm.copyWith(color: cv.unread > 0 ? c.onPrimaryContainer : c.fg3)),
                                          ],
                                        ),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${cv.last.senderId == me ? 'You: ' : ''}${cv.last.content}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: T.bodyMd.copyWith(color: cv.unread > 0 ? c.fg1 : c.fg2, fontWeight: cv.unread > 0 ? FontWeight.w600 : null),
                                              ),
                                            ),
                                            if (cv.unread > 0)
                                              Container(
                                                margin: const EdgeInsets.only(left: 8),
                                                constraints: const BoxConstraints(minWidth: 20),
                                                height: 20,
                                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                                alignment: Alignment.center,
                                                decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(R.full)),
                                                child: Text(
                                                  '${cv.unread}',
                                                  style: T.labelSm.copyWith(color: c.onPrimary, fontWeight: FontWeight.w600, height: 1),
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
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ AD-41 / MG-24

class StaffChatThread extends ConsumerStatefulWidget {
  const StaffChatThread({super.key, required this.userId});
  final String userId;
  @override
  ConsumerState<StaffChatThread> createState() => _StaffChatThreadState();
}

class _StaffChatThreadState extends ConsumerState<StaffChatThread> {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final _pending = <(String, String, DateTime, bool)>[]; // id, text, at, failed
  StreamSubscription<ChatMessage>? _sub;
  final _live = <ChatMessage>[];

  @override
  void initState() {
    super.initState();
    final me = ref.read(userProvider)!.id;
    _sub = ref.read(chatRepoProvider).live(me).listen((m) {
      if (m.senderId != widget.userId && m.receiverId != widget.userId) return;
      if (mounted) setState(() => _live.add(m));
      if (m.receiverId == me) ref.read(chatRepoProvider).markRead([m.id]);
      _bottom();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final msgs = ref.read(staffChatProvider).value ?? const <ChatMessage>[];
      await ref.read(chatRepoProvider).markRead(msgs.where((m) => m.senderId == widget.userId && m.receiverId == me && !m.isRead).map((m) => m.id));
      ref.invalidate(staffChatProvider);
      _bottom();
    });
  }

  void _bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: Motion.medium, curve: Motion.standard);
  });

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _send([String? text, String? retryId]) async {
    final t = (text ?? _draft.text).trim();
    if (t.isEmpty) return;
    final me = ref.read(userProvider)!.id;
    final id = retryId ?? 'local-${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      _pending.removeWhere((p) => p.$1 == id);
      _pending.add((id, t, DateTime.now(), false));
      if (text == null) _draft.clear();
    });
    _bottom();
    try {
      final m = await ref.read(chatRepoProvider).send(me: me, to: widget.userId, text: t);
      if (mounted) {
        setState(() {
          _pending.removeWhere((p) => p.$1 == id);
          if (!_live.any((x) => x.id == m.id)) _live.add(m);
        });
      }
    } on AppError {
      if (mounted) setState(() => _pending[_pending.indexWhere((p) => p.$1 == id)] = (id, t, DateTime.now(), true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final me = ref.watch(userProvider)?.id;
    final base = (ref.watch(staffChatProvider).value ?? const <ChatMessage>[]).where((m) => m.senderId == widget.userId || m.receiverId == widget.userId);
    final seen = <String>{};
    final msgs = [...base, ..._live].where((m) => seen.add(m.id)).toList()..sort((a, b) => a.sentAt.compareTo(b.sentAt));
    final conv = ref.watch(conversationsProvider).where((cv) => cv.otherId == widget.userId).firstOrNull;
    final customer = (ref.watch(staffCustomersProvider).value ?? const <Customer>[]).where((cu) => cu.userId == widget.userId).firstOrNull;
    final email = customer?.email ?? conv?.email ?? '';
    final lastOrder = email.isEmpty ? null : (ref.watch(staffOrdersProvider).value ?? const <Order>[]).where((o) => o.customerEmail.toLowerCase() == email.toLowerCase()).firstOrNull;
    final name = customer?.name ?? conv?.name ?? 'Customer';
    return Screen(
      bottom: Container(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: ChipRow(
                  children: [
                    for (final q in const ['Payment received', 'Please resend the slip', 'Your details are on WhatsApp']) PChip(q, selected: false, onTap: () => _send(q)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconBtn(L.paperclip, label: 'Attach file', color: c.fg2, onTap: () => snack(context, 'Send files on WhatsApp for now', bottom: 120)),
                    Expanded(
                      child: Composer(controller: _draft, hint: 'Message', onChanged: () => setState(() {}), onSubmit: _send),
                    ),
                    const SizedBox(width: 4),
                    SendButton(enabled: _draft.text.trim().isNotEmpty, onTap: _send),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(bottom: BorderSide(color: c.border)),
            ),
            child: Row(
              children: [
                IconBtn(L.arrowLeft, label: 'Back', onTap: () => context.pop()),
                const SizedBox(width: 4),
                Initials(initials(name), size: 40, style: T.labelLg),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(name, style: T.titleSm.copyWith(color: c.fg1)),
                      Text(customer == null ? 'Customer' : 'Customer since ${dayMonthYear(customer.createdAt)}', style: T.bodySm.copyWith(color: c.fg2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (lastOrder != null)
            InkWell(
              onTap: () => context.push('/staff/order/${lastOrder.id}'),
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(R.lg),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  children: [
                    Icon(L.receiptText, size: 18, color: c.fg2),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Last order #${lastOrder.number} · ${rs(lastOrder.amount)}', style: T.labelLg.copyWith(color: c.fg1)),
                    ),
                    StaffStatusBadge(lastOrder.status),
                  ],
                ),
              ),
            ),
          Expanded(
            child: msgs.isEmpty && _pending.isEmpty
                ? const EmptyState(icon: L.messageCircle, title: 'No messages yet', body: 'Say hello to start the conversation.')
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    children: [
                      for (final m in msgs) _bubble(m.content, timeOnly(m.sentAt), m.senderId == me, false, null),
                      for (final p in _pending) _bubble(p.$2, p.$4 ? '' : 'Sending…', true, p.$4, () => _send(p.$2, p.$1)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(String text, String meta, bool mine, bool failed, VoidCallback? retry) {
    final c = context.c;
    return Padding(
      padding: EdgeInsets.only(top: 8, left: mine ? 48 : 0, right: mine ? 0 : 48),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: mine ? c.primary : c.surface2,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(mine ? 18 : 4),
                bottomRight: Radius.circular(mine ? 4 : 18),
              ),
            ),
            child: Text(text, style: T.bodyMd.copyWith(color: mine ? c.onPrimary : c.fg1)),
          ),
          const SizedBox(height: 4),
          failed
              ? InkWell(
                  onTap: retry,
                  child: SizedBox(
                    height: 32,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(L.circleAlert, size: 14, color: c.error),
                        const SizedBox(width: 6),
                        Text('Not sent · Tap to retry', style: T.labelMd.copyWith(color: c.error)),
                      ],
                    ),
                  ),
                )
              : Text(meta, style: T.labelSm.copyWith(color: c.fg3)),
        ],
      ),
    );
  }
}
