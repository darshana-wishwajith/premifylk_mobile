import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../router.dart';
import '../../state/app_state.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'notif_prompt.dart';

/// CU-04 Login code (2FA): submits on the sixth digit, 3 attempts, 30s resend.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.email, this.next});
  final String email;
  final String? next;
  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _code = TextEditingController();
  int _tries = 3;
  String? _err;
  bool _busy = false;
  late DateTime _resendAt = DateTime.now().add(const Duration(seconds: 30));
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _verify(String code) async {
    if (_tries <= 0 || _busy || code.length != 6) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final user = await ref.read(authRepoProvider).verifyCode(code);
      ref.read(sessionProvider.notifier).set(user);
      if (!mounted) return;
      if (user.role != UserRole.customer) return context.go(user.mustChangePassword ? '/staff/set-password' : '/staff');
      context.go(widget.next ?? '/home');
      if (!ref.read(notifAskedProvider)) {
        ref.read(notifAskedProvider.notifier).done();
        Future.delayed(const Duration(milliseconds: 400), () {
          final ctx = rootKey.currentContext;
          if (ctx != null && ctx.mounted) showNotifPrompt(ctx);
        });
      }
    } on AppError catch (e) {
      final t = _tries - 1;
      setState(() {
        _tries = t;
        _code.clear();
        _err = e.code == 'user_invalid_token' || e.code == '' || e.code == null
            ? (t <= 0 ? 'Too many attempts — request a new code.' : 'Wrong code. $t ${t == 1 ? 'attempt' : 'attempts'} left.')
            : e.message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await ref.read(authRepoProvider).sendCode();
      if (!mounted) return;
      setState(() {
        _tries = 3;
        _err = null;
        _code.clear();
        _resendAt = DateTime.now().add(const Duration(seconds: 30));
      });
      snack(context, 'New code sent');
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final left = _resendAt.difference(DateTime.now()).inSeconds;
    final ready = _code.text.length == 6 && _tries > 0;
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(onBack: () => context.pop()),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Well(L.shieldCheck, size: 64, iconSize: 28, bg: c.primaryContainer, fg: c.onPrimaryContainer),
                  const SizedBox(height: 20),
                  Text('Check your email', style: T.headlineSm.copyWith(color: c.fg1)),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      style: T.bodyMd.copyWith(color: c.fg2),
                      children: [
                        const TextSpan(text: 'We sent a 6-digit code to '),
                        TextSpan(
                          text: maskEmail(widget.email),
                          style: TextStyle(color: c.fg1, fontWeight: FontWeight.w600),
                        ),
                        const TextSpan(text: '. It expires in 10 minutes.'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  OtpInput(controller: _code, error: _err != null, enabled: _tries > 0, onCompleted: _verify, onChanged: (_) => setState(() => _err = null)),
                  if (_err != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Row(
                        children: [
                          Icon(L.circleAlert, size: 16, color: c.error),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_err!, style: T.bodyMd.copyWith(color: c.error)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Btn(_busy ? 'Verifying…' : 'Verify', loading: _busy, onTap: ready ? () => _verify(_code.text) : null),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(left > 0 ? 'Resend code in 0:${left.toString().padLeft(2, '0')}' : "Didn't get it?", style: T.bodyMd.copyWith(color: c.fg2)),
                      if (left <= 0) LinkBtn('Resend code', onTap: _resend),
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
