import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../state/data_providers.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import '../shop/shop_screen.dart';

Future<void> openWhatsApp([String text = '']) =>
    launchUrl(Uri.parse('https://wa.me/${Env.whatsapp.replaceAll('+', '')}${text.isEmpty ? '' : '?text=${Uri.encodeComponent(text)}'}'), mode: LaunchMode.externalApplication);

/// CU-43 Help centre.
class HelpScreen extends ConsumerStatefulWidget {
  const HelpScreen({super.key});
  @override
  ConsumerState<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends ConsumerState<HelpScreen> {
  final _q = TextEditingController();
  String _topic = 'All';
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final faqs = ref.watch(faqsProvider).value ?? const <Faq>[];
    final topics = [
      'All',
      ...{
        for (final f in faqs)
          if (f.topic.isNotEmpty) f.topic,
      },
    ];
    final q = _q.text.trim().toLowerCase();
    final items = faqs.where((f) => (_topic == 'All' || f.topic == _topic) && (q.isEmpty || '${f.question} ${f.answer}'.toLowerCase().contains(q))).toList();
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'Help centre'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SearchPill(controller: _q, hint: 'Search questions', onChanged: (_) => setState(() {})),
                ),
                if (topics.length > 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: ChipRow(
                      children: [for (final t in topics) PChip(t, selected: _topic == t, onTap: () => setState(() => _topic = t))],
                    ),
                  )
                else
                  const SizedBox(height: 12),
                if (items.isEmpty)
                  const EmptyState(icon: L.search, title: 'No matching questions', body: 'Try other words, or ask us directly below.', padding: EdgeInsets.symmetric(horizontal: 32, vertical: 40))
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: FaqList(key: ValueKey('$_topic|$q'), items: items, initiallyOpen: -1),
                  ),
                PCard(
                  margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  color: c.surface2,
                  border: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Still need help?', style: T.titleSm.copyWith(color: c.fg1)),
                      Text('We reply within minutes, 8am–10pm.', style: T.bodySm.copyWith(color: c.fg2)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Btn('Chat', kind: BtnKind.dark, icon: L.messageCircle, height: 48, onTap: () => context.push(ref.read(userProvider) == null ? '/login' : '/chat')),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Btn('WhatsApp', kind: BtnKind.outline, icon: L.phone, height: 48, onTap: () => openWhatsApp()),
                          ),
                        ],
                      ),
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

/// CU-44 About.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'About'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                PCard(
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  child: Center(child: Image.asset(c.isDark ? 'assets/images/logo-white.png' : 'assets/images/logo-dark.png', width: 150, semanticLabel: 'Premify LK — Premium tools for everyone')),
                ),
                const SizedBox(height: 16),
                Text(
                  "Premify LK started with a simple idea: the tools that help people study, create and work shouldn't cost more in Sri Lanka than anywhere else. We buy genuine subscriptions, deliver them in minutes, and stay on WhatsApp until they work.",
                  style: T.bodyLg.copyWith(color: c.fg2),
                ),
                const SizedBox(height: 16),
                for (final (icon, t, s) in const [
                  (L.shieldCheck, 'Genuine subscriptions', 'Bought from official sources, never cracked.'),
                  (L.zap, 'Fast delivery', 'Most orders arrive within 30 minutes.'),
                  (L.messageCircle, 'Local support', 'Real people in Sri Lanka, on WhatsApp.'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: PCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Well(icon, size: 40, iconSize: 20, bg: c.primaryContainer, fg: c.onPrimaryContainer, shape: BoxShape.rectangle, radius: R.md),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t, style: T.titleSm.copyWith(color: c.fg1)),
                                Text(s, style: T.bodyMd.copyWith(color: c.fg2)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                PCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final (i, (icon, label, handle, url)) in const [
                        (L.thumbsUp, 'Facebook', '@premifylk', 'https://facebook.com/premifylk'),
                        (L.camera, 'Instagram', '@premify.lk', 'https://instagram.com/premify.lk'),
                        (L.globe, 'Website', 'premifylk.com', 'https://premifylk.com'),
                      ].indexed)
                        MenuRow(
                          icon: icon,
                          label: label,
                          first: i == 0,
                          badge: handle,
                          trailingIcon: L.externalLink,
                          onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                        ),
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

/// CU-45 Contact.
class ContactScreen extends ConsumerStatefulWidget {
  const ContactScreen({super.key});
  @override
  ConsumerState<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends ConsumerState<ContactScreen> {
  late final _name = TextEditingController(text: ref.read(userProvider)?.name ?? '');
  late final _email = TextEditingController(text: ref.read(userProvider)?.email ?? '');
  final _msg = TextEditingController();
  bool _busy = false;

  Future<void> _send() async {
    if (_msg.text.trim().isEmpty) return snack(context, 'Write a message first');
    if (!isEmail(_email.text)) return snack(context, 'Enter a valid email so we can reply');
    final u = ref.read(userProvider);
    setState(() => _busy = true);
    try {
      final who = u ?? AppUser(id: 'guest', name: _name.text.trim(), email: _email.text.trim(), labels: const [], emailVerified: false);
      await ref.read(supportRepoProvider).create(user: who, subject: 'Contact form', message: _msg.text, priority: 'Medium');
      _msg.clear();
      if (mounted) snack(context, "Message sent. We'll reply by email.");
    } on AppError {
      await launchUrl(Uri(scheme: 'mailto', path: Env.supportEmail, queryParameters: {'subject': 'Premify LK app', 'body': _msg.text}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final cards = [
      (L.messageCircle, 'WhatsApp', Env.whatsapp, 'Replies in ~10 min', true, () => openWhatsApp()),
      (L.phone, 'Phone', Env.supportPhone, '8am – 10pm daily', false, () => launchUrl(Uri(scheme: 'tel', path: Env.supportPhone))),
      (L.mail, 'Email', Env.supportEmail, 'Replies within 24 hours', false, () => launchUrl(Uri(scheme: 'mailto', path: Env.supportEmail))),
    ];
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'Contact us'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                for (final (icon, t, v, time, hi, go) in cards)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Pressable(
                      onTap: go,
                      scale: .98,
                      semanticLabel: t,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: hi ? c.primaryContainer : c.surface,
                          borderRadius: BorderRadius.circular(R.xl),
                          border: Border.all(color: hi ? c.primary : c.border),
                        ),
                        child: Row(
                          children: [
                            Well(icon, size: 48, iconSize: 22, bg: hi ? c.primary : c.surface2, fg: hi ? c.onPrimary : c.fg1),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t, style: T.titleSm.copyWith(color: c.fg1)),
                                  Text(v, style: T.bodyMd.copyWith(color: c.fg2)),
                                  const SizedBox(height: 2),
                                  Text(time, style: T.labelMd.copyWith(color: hi ? c.success : c.fg2)),
                                ],
                              ),
                            ),
                            Icon(L.chevronRight, size: 18, color: c.fg3),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                PCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Send us a message', style: T.titleSm.copyWith(color: c.fg1)),
                      const SizedBox(height: 14),
                      PField(label: 'Name', controller: _name, height: 48),
                      const SizedBox(height: 14),
                      PField(label: 'Email', controller: _email, height: 48, keyboard: TextInputType.emailAddress),
                      const SizedBox(height: 14),
                      PField(label: 'Message', controller: _msg, maxLines: 3),
                      const SizedBox(height: 14),
                      Btn('Send message', height: 48, loading: _busy, textStyle: T.titleSm, onTap: _send),
                    ],
                  ),
                ),
                PCard(
                  margin: const EdgeInsets.only(top: 10),
                  color: c.surface2,
                  border: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(L.clock, size: 18, color: c.fg1),
                          const SizedBox(width: 8),
                          Text('Business hours', style: T.titleSm.copyWith(color: c.fg1)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final (d, t) in const [('Monday – Friday', '8:00 am – 10:00 pm'), ('Saturday', '9:00 am – 10:00 pm'), ('Sunday & poya days', '10:00 am – 8:00 pm')])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(d, style: T.bodyMd.copyWith(color: c.fg2)),
                              ),
                              Text(t, style: T.bodyMd.copyWith(color: c.fg1)),
                            ],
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
    );
  }
}

const _legal = {
  'privacy': (
    'Privacy policy',
    [
      ('What we collect', 'Your name, email, WhatsApp number, order history and the payment slips you upload.'),
      ('How we use it', 'To verify payments, deliver subscriptions and contact you about your orders. We never sell your data.'),
      ('Who can see your slips', 'Only Premify LK staff who verify payments. Slips are stored privately.'),
      ('Your rights', 'Ask us to export or delete your data at any time from Contact.'),
    ],
  ),
  'returns': (
    'Return policy',
    [
      ('Before delivery', 'Cancel any order before payment is verified for a full refund.'),
      ('If it stops working', 'We replace the subscription or refund the unused days of your plan.'),
      ('How refunds are paid', 'By bank transfer to the account you paid from, within 3 working days.'),
      ('What we cannot refund', 'Subscriptions that work as described but are no longer needed.'),
    ],
  ),
  'terms': (
    'Terms of service',
    [
      ('Using Premify LK', 'You must be 18 or older, or have a parent or guardian place the order.'),
      ('Accounts', 'Keep your password private. You are responsible for activity on your account.'),
      ('Payments', 'Prices are in Sri Lankan rupees. Orders are confirmed only after we verify your slip.'),
      ('Changes', 'We may update these terms and will tell you in the app before they apply.'),
    ],
  ),
};

/// CU-46 Legal pages: privacy, returns, terms, with a contents jump list.
class LegalScreen extends StatefulWidget {
  const LegalScreen({super.key, this.doc = 'returns'});
  final String doc;
  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  late String _doc = _legal.containsKey(widget.doc) ? widget.doc : 'returns';
  final _scroll = ScrollController();
  final _keys = List.generate(4, (_) => GlobalKey());

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (title, secs) = _legal[_doc]!;
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(title: title),
          Container(
            padding: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.border)),
            ),
            child: ChipRow(
              children: [
                for (final e in _legal.entries)
                  PChip(
                    e.value.$1,
                    selected: _doc == e.key,
                    onTap: () {
                      setState(() => _doc = e.key);
                      if (_scroll.hasClients) _scroll.jumpTo(0);
                    },
                  ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Last updated 1 December 2026', style: T.bodySm.copyWith(color: c.fg3)),
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 8),
                    child: Text('CONTENTS', style: T.labelMd.copyWith(color: c.fg2, letterSpacing: .72)),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final (i, (h, _)) in secs.indexed)
                        Pressable(
                          onTap: () => Scrollable.ensureVisible(_keys[i].currentContext!, duration: Motion.long, curve: Motion.standard),
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(R.full),
                              border: Border.all(color: c.border),
                            ),
                            child: Text('${i + 1}. $h', style: T.labelMd.copyWith(color: c.fg1)),
                          ),
                        ),
                    ],
                  ),
                  for (final (i, (h, b)) in secs.indexed)
                    Padding(
                      key: _keys[i],
                      padding: const EdgeInsets.only(top: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${i + 1}. $h', style: T.titleSm.copyWith(color: c.fg1)),
                          const SizedBox(height: 8),
                          Text(
                            b,
                            style: T.bodyLg.copyWith(height: 26 / 16, color: c.fg2),
                          ),
                        ],
                      ),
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
