import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/ui.dart';
import '../shell.dart';

(String, Tone) ticketLook(PremifyColors c, TicketStatus s) => switch (s) {
  TicketStatus.pending => ('Pending', c.pending),
  TicketStatus.processing => ('Processing', c.processing),
  TicketStatus.closed => ('Closed', c.completed),
};

/// CU-37 Support: chat card, new ticket, my tickets, common questions.
class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});
  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _subj = TextEditingController(), _msg = TextEditingController();
  String _pri = 'Medium';
  String? _subjErr, _msgErr;
  bool _busy = false;

  Future<void> _submit() async {
    final u = ref.read(userProvider);
    if (u == null) {
      context.push('/login');
      return;
    }
    setState(() {
      _subjErr = _subj.text.trim().isEmpty ? 'Add a short subject' : null;
      _msgErr = _msg.text.trim().length < 10 ? 'Tell us a little more (at least 10 characters)' : null;
    });
    if (_subjErr != null || _msgErr != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(supportRepoProvider).create(user: u, subject: _subj.text, message: _msg.text, priority: _pri);
      _subj.clear();
      _msg.clear();
      ref.invalidate(myTicketsProvider);
      if (mounted) snack(context, "Ticket sent. We'll reply here and by email.");
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final user = ref.watch(userProvider);
    final tickets = ref.watch(myTicketsProvider).value ?? const <Ticket>[];
    final faqs = ref.watch(faqsProvider).value ?? const <Faq>[];
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'Support'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Container(
                  decoration: BoxDecoration(gradient: Palette.brandGradient, borderRadius: BorderRadius.circular(R.xl)),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Positioned(
                        right: -24,
                        top: -24,
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: const BoxDecoration(color: Color(0x33FFFFFF), shape: BoxShape.circle),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Need help?', style: T.titleLg.copyWith(color: Palette.neutral900)),
                            const SizedBox(height: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 230),
                              child: Text('Chat with our team. We usually reply within 5 minutes, 8am–10pm.', style: T.bodyMd.copyWith(color: Palette.neutral900)),
                            ),
                            const SizedBox(height: 14),
                            Btn(
                              'Start chat',
                              kind: BtnKind.dark,
                              icon: L.messageCircle,
                              height: 44,
                              expand: false,
                              padding: 18,
                              radius: R.full,
                              onTap: () => context.push(user == null ? '/login' : '/chat'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                PCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('New ticket', style: T.titleSm.copyWith(color: c.fg1)),
                      const SizedBox(height: 16),
                      PField(label: 'Subject', hint: 'e.g. Netflix asks for a code', controller: _subj, error: _subjErr, onChanged: (_) => setState(() => _subjErr = null)),
                      const SizedBox(height: 16),
                      Text('Priority', style: T.labelLg.copyWith(color: c.fg2)),
                      const SizedBox(height: 6),
                      Segmented<String>(options: const ['Low', 'Medium', 'High'], value: _pri, onChanged: (v) => setState(() => _pri = v)),
                      const SizedBox(height: 16),
                      PField(label: 'Message', hint: 'Tell us what happened and your order number', controller: _msg, maxLines: 4, error: _msgErr, onChanged: (_) => setState(() => _msgErr = null)),
                      const SizedBox(height: 16),
                      Btn('Submit ticket', height: 48, loading: _busy, textStyle: T.titleSm, onTap: _submit),
                    ],
                  ),
                ),
                if (tickets.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  PCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                          child: Text('My tickets', style: T.titleSm.copyWith(color: c.fg1)),
                        ),
                        for (final (i, t) in tickets.indexed)
                          InkWell(
                            onTap: () => context.push('/ticket/${t.id}'),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 64),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                border: i == 0 ? null : Border(top: BorderSide(color: c.border)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(t.subject, style: T.labelLg.copyWith(color: c.fg1)),
                                        Text.rich(
                                          TextSpan(
                                            style: T.bodySm.copyWith(color: c.fg3),
                                            children: [
                                              TextSpan(text: '${dayMonth(t.createdAt)} · '),
                                              TextSpan(
                                                text: '#${t.shortId}',
                                                style: const TextStyle(fontFamily: T.mono),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Builder(
                                    builder: (_) {
                                      final (l, tone) = ticketLook(c, t.status);
                                      return PBadge(l, tone);
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.only(top: 20, bottom: 12),
                  child: Text('Common questions', style: T.titleSm.copyWith(color: c.fg1)),
                ),
                FaqList(items: faqs.take(4).toList()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// CU-38 Ticket detail (open and closed).
class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  final _reply = TextEditingController();
  Ticket? _local;

  Future<void> _send(Ticket t) async {
    final text = _reply.text.trim();
    final u = ref.read(userProvider);
    if (text.isEmpty || u == null) return;
    _reply.clear();
    final r = TicketReply(text: text, author: u.name, at: DateTime.now(), fromCustomer: true);
    setState(() => _local = Ticket(id: t.id, subject: t.subject, message: t.message, status: t.status, createdAt: t.createdAt, replies: [...t.replies, r], priority: t.priority));
    try {
      _local = await ref.read(supportRepoProvider).reply(t, r);
      ref.invalidate(myTicketsProvider);
      if (mounted) setState(() {});
    } on AppError catch (e) {
      if (mounted) {
        setState(() => _local = t);
        _reply.text = text;
        snack(context, e.message);
      }
    }
  }

  Future<void> _solve(Ticket t) async {
    try {
      await ref.read(supportRepoProvider).close(t.id);
      ref.invalidate(ticketProvider(t.id));
      ref.invalidate(myTicketsProvider);
      if (mounted) {
        setState(() => _local = null);
        snack(context, 'Ticket marked as solved');
      }
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final async = ref.watch(ticketProvider(widget.id));
    final t = _local ?? async.value;
    if (t == null) {
      return Screen(
        child: Column(
          children: [
            const TopBar(),
            Expanded(
              child: async.hasError ? ErrorRetry(error: async.error!, onRetry: () => ref.invalidate(ticketProvider(widget.id))) : const Loading(),
            ),
          ],
        ),
      );
    }
    final (label, tone) = ticketLook(c, t.status);
    final closed = t.status == TicketStatus.closed;
    return Screen(
      bottom: closed
          ? Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: c.surface2,
                border: Border(top: BorderSide(color: c.border)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: Text('This ticket is closed – open a new one if you still need help.', style: T.bodyMd.copyWith(color: c.fg2)),
                    ),
                    const SizedBox(width: 12),
                    Btn('New ticket', kind: BtnKind.outline, height: 40, expand: false, padding: 14, radius: R.full, onTap: () => context.pushReplacement('/support')),
                  ],
                ),
              ),
            )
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
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _solve(t),
                        icon: Icon(L.check, size: 16, color: c.success),
                        label: Text('Mark as solved', style: T.labelLg.copyWith(color: c.success)),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Composer(controller: _reply, hint: 'Write a reply', onChanged: () => setState(() {}), onSubmit: () => _send(t)),
                        ),
                        const SizedBox(width: 4),
                        SendButton(enabled: _reply.text.trim().isNotEmpty, label: 'Send reply', onTap: () => _send(t)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.border)),
            ),
            child: Row(
              children: [
                IconBtn(L.arrowLeft, label: 'Back', onTap: () => context.pop()),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.subject, style: T.titleSm.copyWith(color: c.fg1)),
                        const SizedBox(height: 4),
                        PBadge('$label · #${t.shortId}', tone, height: 22),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                PCard(
                  radius: R.lg,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('You · ${dayMonth(t.createdAt)} · ${t.priority} priority', style: T.labelMd.copyWith(color: c.fg2)),
                      const SizedBox(height: 6),
                      Text(t.message.isEmpty ? 'Submitted from the app.' : t.message, style: T.bodyMd.copyWith(color: c.fg1)),
                    ],
                  ),
                ),
                for (final r in t.replies)
                  Container(
                    margin: EdgeInsets.only(top: 10, left: r.fromCustomer ? 32 : 0, right: r.fromCustomer ? 0 : 32),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: r.fromCustomer ? c.primaryContainer : c.surface2, borderRadius: BorderRadius.circular(R.lg)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(r.fromCustomer ? 'You' : r.author, style: T.labelLg.copyWith(color: c.fg1)),
                            if (r.role.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(R.full)),
                                child: Text(r.role, style: T.labelSm.copyWith(color: c.fg2)),
                              ),
                            ],
                            const Spacer(),
                            Text(dayMonthTime(r.at), style: T.labelSm.copyWith(color: c.fg3)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(r.text, style: T.bodyMd.copyWith(color: c.fg1)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pill text input used by chat and ticket replies.
class Composer extends StatefulWidget {
  const Composer({super.key, required this.controller, required this.hint, required this.onChanged, required this.onSubmit});
  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged, onSubmit;
  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final _f = FocusNode();
  @override
  void initState() {
    super.initState();
    _f.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(R.full),
        border: Border.all(color: _f.hasFocus ? c.primary : Colors.transparent, width: 2),
      ),
      child: TextField(
        controller: widget.controller,
        focusNode: _f,
        minLines: 1,
        maxLines: 4,
        textInputAction: TextInputAction.send,
        onChanged: (_) => widget.onChanged(),
        onSubmitted: (_) => widget.onSubmit(),
        style: T.bodyLg.copyWith(color: c.fg1),
        cursorColor: c.primary,
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          hintText: widget.hint,
          hintStyle: T.bodyLg.copyWith(color: c.fg3),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
    );
  }
}

class SendButton extends StatelessWidget {
  const SendButton({super.key, required this.enabled, required this.onTap, this.label = 'Send'});
  final bool enabled;
  final VoidCallback onTap;
  final String label;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return IconBtn(L.send, label: label, size: 20, bg: enabled ? c.primary : c.surface2, color: enabled ? c.onPrimary : c.fgDisabled, onTap: enabled ? onTap : null);
  }
}
