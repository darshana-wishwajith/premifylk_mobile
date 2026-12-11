import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'support_screens.dart';

/// CU-39 Chat list (start a chat).
class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final user = ref.watch(userProvider);
    final msgs = ref.watch(chatMessagesProvider);
    final unread = ref.watch(unreadChatProvider);
    final list = msgs.value ?? const <ChatMessage>[];
    final last = list.isEmpty ? null : list.last;
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'Chat'),
          Expanded(
            child: user == null
                ? EmptyState(
                    icon: L.messageCircle,
                    big: true,
                    title: 'Chat with a real person',
                    body: 'Sign in to message our team about your orders.',
                    action: 'Sign in',
                    onAction: () => context.push('/login'),
                  )
                : msgs.isLoading && list.isEmpty
                ? const Loading()
                : ListView(
                    children: [
                      InkWell(
                        onTap: () => context.push('/chat'),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 72),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: Row(
                              children: [
                                Initials('PS', size: 48, bg: c.primaryContainer, fg: c.onPrimaryContainer, style: T.labelLg),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(Env.supportAgentName, style: T.titleSm.copyWith(color: c.fg1)),
                                          ),
                                          if (last != null) Text(shortStamp(last.sentAt), style: T.labelSm.copyWith(color: unread > 0 ? c.onPrimaryContainer : c.fg3)),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              last == null ? 'Ask about an order, a renewal or anything else' : '${last.senderId == user.id ? 'You: ' : ''}${last.content}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: T.bodyMd.copyWith(color: unread > 0 ? c.fg1 : c.fg2, fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.w400),
                                            ),
                                          ),
                                          if (unread > 0)
                                            Container(
                                              margin: const EdgeInsets.only(left: 8),
                                              constraints: const BoxConstraints(minWidth: 20),
                                              height: 20,
                                              padding: const EdgeInsets.symmetric(horizontal: 6),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(R.full)),
                                              child: Text(
                                                '$unread',
                                                semanticsLabel: '$unread unread',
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
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Pending {
  _Pending(this.id, this.text, this.at, this.state);
  final String id, text;
  final DateTime at;
  SendState state;
}

/// CU-40 Chat thread: live via Appwrite Realtime, same collection as the website.
class ChatThreadScreen extends ConsumerStatefulWidget {
  const ChatThreadScreen({super.key});
  @override
  ConsumerState<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends ConsumerState<ChatThreadScreen> {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _live = [];
  final List<_Pending> _pending = [];
  StreamSubscription<ChatMessage>? _sub;
  String? _firstUnreadId;

  @override
  void initState() {
    super.initState();
    final u = ref.read(userProvider);
    if (u != null) {
      _sub = ref.read(chatRepoProvider).live(u.id).listen((m) {
        if (!mounted) return;
        setState(() => _live.add(m));
        _toBottom();
        if (m.receiverId == u.id) ref.read(chatRepoProvider).markRead([m.id]);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
  }

  Future<void> _markRead() async {
    final u = ref.read(userProvider);
    final list = await ref.read(chatMessagesProvider.future);
    final unread = list.where((m) => m.receiverId == u?.id && !m.isRead).toList();
    if (unread.isNotEmpty && mounted) setState(() => _firstUnreadId = unread.first.id);
    await ref.read(chatRepoProvider).markRead(unread.map((m) => m.id));
    _toBottom();
    ref.invalidate(chatMessagesProvider);
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: Motion.medium, curve: Motion.standard);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _send([_Pending? retry]) async {
    final u = ref.read(userProvider);
    final to = ref.read(supportPartnerProvider);
    final text = retry?.text ?? _draft.text.trim();
    if (u == null || text.isEmpty) return;
    if (to == null) return snack(context, 'Chat is not set up yet. Message us on WhatsApp from Contact.');
    final p = retry ?? _Pending('local-${DateTime.now().microsecondsSinceEpoch}', text, DateTime.now(), SendState.sending);
    setState(() {
      if (retry == null) {
        _pending.add(p);
        _draft.clear();
        _firstUnreadId = null;
      }
      p.state = SendState.sending;
    });
    _toBottom();
    try {
      final m = await ref.read(chatRepoProvider).send(me: u.id, to: to, text: text);
      if (!mounted) return;
      setState(() {
        _pending.remove(p);
        if (!_live.any((x) => x.id == m.id)) _live.add(m);
      });
    } on AppError {
      if (mounted) setState(() => p.state = SendState.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final u = ref.watch(userProvider);
    final base = ref.watch(chatMessagesProvider).value ?? const <ChatMessage>[];
    final seen = <String>{};
    final all = [...base, ..._live].where((m) => seen.add(m.id)).toList()..sort((a, b) => a.sentAt.compareTo(b.sentAt));
    final items = <Widget>[];
    DateTime? day;
    for (final m in all) {
      final d = DateTime(m.sentAt.toLocal().year, m.sentAt.toLocal().month, m.sentAt.toLocal().day);
      if (day != d) {
        day = d;
        final now = DateTime.now();
        items.add(_DayChip(d == DateTime(now.year, now.month, now.day) ? 'Today' : dayMonthYear(d)));
      }
      if (m.id == _firstUnreadId) items.add(const _NewDivider());
      items.add(_Bubble(text: m.content, time: timeOnly(m.sentAt), mine: m.senderId == u?.id, state: SendState.sent));
    }
    for (final p in _pending) {
      items.add(_Bubble(text: p.text, time: timeOnly(p.at), mine: true, state: p.state, onRetry: () => _send(p)));
    }

    return Screen(
      bottom: Container(
        padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconBtn(L.paperclip, label: 'Attach file', color: c.fg2, onTap: () => snack(context, 'Send photos or PDFs on WhatsApp for now — up to 10 MB', bottom: 76)),
              Expanded(
                child: Composer(controller: _draft, hint: 'Message', onChanged: () => setState(() {}), onSubmit: _send),
              ),
              const SizedBox(width: 4),
              SendButton(enabled: _draft.text.trim().isNotEmpty, onTap: _send),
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
                Stack(
                  children: [
                    Initials('PS', size: 40, bg: c.primaryContainer, fg: c.onPrimaryContainer, style: T.labelLg),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: c.success,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.surface, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(Env.supportAgentName, style: T.titleSm.copyWith(color: c.fg1)),
                      Text('Replies within minutes · 8am–10pm', style: T.bodySm.copyWith(color: c.fg2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? SingleChildScrollView(
                    child: EmptyState(icon: L.messageCircle, title: 'Say hello', body: 'Ask about an order, a renewal or anything else. A real person replies.'),
                  )
                : ListView(controller: _scroll, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), children: items),
          ),
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(R.full)),
        child: Text(text, style: T.labelSm.copyWith(color: c.fg2)),
      ),
    );
  }
}

class _NewDivider extends StatelessWidget {
  const _NewDivider();
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Container(height: 1, color: c.primary)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text('New messages', style: T.labelSm.copyWith(color: c.onPrimaryContainer)),
          ),
          Expanded(child: Container(height: 1, color: c.primary)),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.time, required this.mine, required this.state, this.onRetry});
  final String text, time;
  final bool mine;
  final SendState state;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: EdgeInsets.only(top: 8, left: mine ? 48 : 0, right: mine ? 0 : 48),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Opacity(
            opacity: mine && state != SendState.sent ? .7 : 1,
            child: Container(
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
          ),
          const SizedBox(height: 4),
          if (state == SendState.failed)
            InkWell(
              onTap: onRetry,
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
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(state == SendState.sending ? 'Sending…' : time, style: T.labelSm.copyWith(color: c.fg3)),
                  if (mine && state == SendState.sent) ...[const SizedBox(width: 4), Icon(L.check, size: 12, color: c.fg3)],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
