import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/theme/tokens.dart';
import '../../widgets/appwrite_ping.dart';
import '../../widgets/ui.dart';
import '../shell.dart';

/// CU-07 email verified / link expired, CU-47 unsubscribe, CU-48 maintenance,
/// CU-49 offline, CU-50 error / not found, CU-51 update — one layout.
class MessageScreen extends StatefulWidget {
  const MessageScreen({super.key, required this.kind, this.name});
  final String kind;
  final String? name;
  @override
  State<MessageScreen> createState() => _MessageScreenState();
}

class _Msg {
  const _Msg({
    this.icon,
    required this.title,
    required this.body,
    required this.primary,
    this.secondary,
    this.outline = false,
    this.tone,
    this.blob = false,
    this.logo = false,
    this.back = false,
    this.neutralWell = false,
  });
  final IconData? icon;
  final String title, body, primary;
  final String? secondary;
  final bool outline, blob, logo, back, neutralWell;
  final String? tone;
}

class _MessageScreenState extends State<MessageScreen> {
  bool _busy = false;

  _Msg get _m => switch (widget.kind) {
    'verify-ok' => const _Msg(icon: L.check, tone: 'completed', title: 'Email verified', body: 'Your account is ready. Sign in to start shopping.', primary: 'Sign in'),
    'verify-exp' => const _Msg(
      icon: L.link,
      tone: 'pending',
      title: 'This link has expired',
      body: 'Verification links work for 24 hours. Sign in and we can send you a new one.',
      primary: 'Back to sign in',
    ),
    'unsub-ok' => const _Msg(
      icon: L.mail,
      neutralWell: true,
      title: "You're unsubscribed",
      body: "We won't send deal emails any more. Order updates still arrive as normal.",
      primary: 'Back to Premify LK',
    ),
    'unsub-bad' => const _Msg(
      icon: L.circleAlert,
      tone: 'cancelled',
      title: 'This link is invalid',
      body: 'It may have been used already or copied incompletely.',
      primary: 'Contact us',
      outline: true,
    ),
    'maint' => const _Msg(
      icon: L.wrench,
      blob: true,
      title: "We'll be right back",
      body: 'Premify LK is getting an upgrade. Please try again shortly.',
      primary: 'Try again',
      outline: true,
      secondary: 'Message us on WhatsApp',
    ),
    'offline' => const _Msg(icon: L.wifiOff, neutralWell: true, title: "You're offline", body: 'Check your connection and try again.', primary: 'Retry'),
    'error' => const _Msg(icon: L.circleAlert, tone: 'cancelled', title: 'Something went wrong', body: "That's on us. Please try again in a moment.", primary: 'Retry', secondary: 'Go to home'),
    'update' => const _Msg(logo: true, title: 'Update available', body: 'This version is no longer supported. Update to get faster checkout and the new Deals page.', primary: 'Update now'),
    'update-opt' => const _Msg(logo: true, title: 'Update available', body: 'A new version adds a faster checkout and the new Deals page.', primary: 'Update now', secondary: 'Later'),
    'invite-ok' => _Msg(
      icon: L.badgeCheck,
      tone: 'completed',
      title: 'Welcome to the team${(widget.name ?? '').isEmpty ? '' : ', ${widget.name!.split(' ').first}'}',
      body: 'Your account is verified. Sign in with the password from your invite email.',
      primary: 'Sign in',
    ),
    'invite-bad' => const _Msg(icon: L.link, tone: 'cancelled', title: 'This invite link is invalid or used', body: 'Contact the store owner for a new invite.', primary: 'Back to sign in'),
    'session-expired' => const _Msg(icon: L.clock, neutralWell: true, title: 'Session expired', body: 'For your security, please sign in again.', primary: 'Sign in again'),
    'deactivated' => const _Msg(icon: L.userX, tone: 'cancelled', title: 'Account deactivated', body: 'Your account is inactive. Contact the store owner.', primary: 'Back to sign in'),
    'config' => const _Msg(
      icon: L.settings2,
      neutralWell: true,
      title: 'App not configured',
      body: 'This build has no Appwrite database ID. Build it with --dart-define-from-file=env/<name>.json (see README).',
      primary: 'Retry',
    ),
    _ => const _Msg(icon: L.search, neutralWell: true, back: true, title: "We couldn't find that", body: 'This product may have been removed, or the link is wrong.', primary: 'Go to shop'),
  };

  Future<void> _primary() async {
    switch (widget.kind) {
      case 'verify-ok' || 'verify-exp' || 'invite-ok' || 'invite-bad' || 'session-expired' || 'deactivated':
        context.go('/login');
      case 'unsub-ok':
        context.go('/home');
      case 'unsub-bad':
        context.push('/contact');
      case 'update' || 'update-opt':
        launchUrl(Uri.parse('market://details?id=lk.premify.premify_lk'), mode: LaunchMode.externalApplication);
      case 'maint' || 'offline' || 'error' || 'config':
        setState(() => _busy = true);
        await Future.delayed(const Duration(milliseconds: 900));
        if (mounted) context.go('/splash');
      default:
        context.go('/shop');
    }
  }

  void _secondary() {
    switch (widget.kind) {
      case 'maint':
        launchUrl(Uri.parse('https://wa.me/${Env.whatsapp.replaceAll('+', '')}'), mode: LaunchMode.externalApplication);
      default:
        context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final m = _m;
    final tone = switch (m.tone) {
      'completed' => c.completed,
      'pending' => c.pending,
      'cancelled' => c.cancelled,
      _ => null,
    };
    final wellBg = tone?.bg ?? (m.blob ? c.surface : c.surface2);
    final wellFg = tone?.fg ?? (m.blob ? c.fg1 : c.fg2);
    final busyLabel = widget.kind == 'maint' ? 'Checking…' : 'Retrying…';
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 56,
            child: m.back
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: IconBtn(L.arrowLeft, label: 'Back', onTap: () => context.canPop() ? context.pop() : context.go('/home')),
                    ),
                  )
                : null,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (m.logo) ...[Image.asset('assets/images/mark.png', width: 72, semanticLabel: 'Premify LK'), const SizedBox(height: 24)],
                  if (m.icon != null) ...[
                    SizedBox(
                      width: 140,
                      height: 140,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (m.blob)
                            Opacity(
                              opacity: .25,
                              child: Container(
                                width: 140,
                                height: 140,
                                decoration: const BoxDecoration(gradient: Palette.brandGradient, borderRadius: BorderRadius.all(Radius.elliptical(70, 66))),
                              ),
                            ),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: .6, end: 1),
                            duration: Motion.long,
                            curve: Motion.emphasized,
                            builder: (_, v, child) => Opacity(
                              opacity: ((v - .6) / .4).clamp(0, 1),
                              child: Transform.scale(scale: v, child: child),
                            ),
                            child: Well(m.icon!, size: 96, iconSize: 44, bg: wellBg, fg: wellFg),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    m.title,
                    textAlign: TextAlign.center,
                    style: T.headlineSm.copyWith(color: c.fg1),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 290),
                    child: Text(
                      m.body,
                      textAlign: TextAlign.center,
                      style: T.bodyMd.copyWith(color: c.fg2),
                    ),
                  ),
                  if (widget.kind == 'config') ...[
                    const SizedBox(height: 24),
                    ConstrainedBox(constraints: const BoxConstraints(maxWidth: 320), child: const AppwritePing(card: false)),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Btn(_busy ? busyLabel : m.primary, kind: m.outline ? BtnKind.outline : BtnKind.primary, glow: false, loading: _busy, onTap: _primary),
                if (m.secondary != null) ...[const SizedBox(height: 4), LinkBtn(m.secondary!, onTap: _secondary)],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
