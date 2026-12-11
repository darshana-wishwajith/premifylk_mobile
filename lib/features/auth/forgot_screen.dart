import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import '../shell.dart';

/// CU-08 email → CU-09 code → CU-10 new password → done. Uses Appwrite's
/// recovery OTP so the 6-digit code flow matches the website.
class ForgotScreen extends ConsumerStatefulWidget {
  const ForgotScreen({super.key});
  @override
  ConsumerState<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends ConsumerState<ForgotScreen> {
  int _step = 0;
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _np = TextEditingController();
  final _np2 = TextEditingController();
  bool _show = false, _busy = false;
  String? _err, _tokenId;
  DateTime _resendAt = DateTime.now();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_step == 1) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      _tokenId = await ref.read(authRepoProvider).startRecovery(_email.text);
    } on AppError catch (e) {
      // Don't reveal whether the account exists; only surface real failures.
      if (e.code == 'general_rate_limit_exceeded' || (e.code ?? '').isEmpty) {
        if (mounted) {
          setState(() {
            _busy = false;
            _err = e.message;
          });
        }
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _step = 1;
      _code.clear();
      _resendAt = DateTime.now().add(const Duration(seconds: 30));
    });
  }

  Future<void> _save() async {
    if (_np.text != _np2.text) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      if (_tokenId == null) throw AppError('That code is wrong or has expired.');
      await ref.read(authRepoProvider).finishRecovery(tokenId: _tokenId!, code: _code.text, password: _np.text);
      if (mounted) setState(() => _step = 3);
    } on AppError catch (e) {
      if (!mounted) return;
      if (e.code == 'user_invalid_token') {
        setState(() {
          _step = 1;
          _err = 'That code is wrong or has expired.';
          _code.clear();
        });
      } else {
        setState(() => _err = e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _back() {
    if (_step > 0 && _step < 3) {
      setState(() {
        _step--;
        _err = null;
      });
    } else {
      context.canPop() ? context.pop() : context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (icon, title, body) = switch (_step) {
      0 => (L.key, 'Forgot your password?', "Enter your account email. We'll send you a 6-digit code."),
      1 => (L.mail, 'Enter the code', 'If an account exists for ${_email.text.trim()}, we sent a code to it.'),
      _ => (L.lock, 'Set a new password', 'Use at least 8 characters. Mix letters, numbers and a symbol to make it strong.'),
    };
    final left = _resendAt.difference(DateTime.now()).inSeconds;
    final s = Strength(_np.text);
    final mismatch = _np2.text.isNotEmpty && _np2.text != _np.text;
    final (label, VoidCallback? act) = switch (_step) {
      0 => (_busy ? 'Sending…' : 'Send code', isEmail(_email.text) ? _send : null),
      1 => (
        'Continue',
        _code.text.length == 6
            ? () => setState(() {
                _step = 2;
                _err = null;
              })
            : null,
      ),
      2 => (_busy ? 'Saving…' : 'Save new password', s.longEnough && _np2.text == _np.text ? _save : null),
      _ => ('Back to sign in', () => context.go('/login')),
    };
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.only(left: 4, right: 16),
              child: Row(
                children: [
                  IconBtn(L.arrowLeft, label: 'Back', onTap: _back),
                  const Spacer(),
                  if (_step < 3) ...[Text('Step ${_step + 1} of 3', style: T.labelMd.copyWith(color: c.fg2)), const SizedBox(width: 10), Dots(count: 3, index: _step)],
                ],
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: _step == 3
                  ? Padding(
                      padding: const EdgeInsets.only(top: 120),
                      child: Column(
                        children: [
                          Well(L.check, size: 96, iconSize: 48, bg: c.successContainer, fg: c.success),
                          const SizedBox(height: 20),
                          Text('Password updated', style: T.headlineSm.copyWith(color: c.fg1)),
                          const SizedBox(height: 8),
                          Text('Sign in with your new password.', style: T.bodyMd.copyWith(color: c.fg2)),
                        ],
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Well(icon, size: 64, iconSize: 28, bg: c.primaryContainer, fg: c.onPrimaryContainer),
                        ),
                        const SizedBox(height: 20),
                        Text(title, style: T.headlineSm.copyWith(color: c.fg1)),
                        const SizedBox(height: 4),
                        Text(body, style: T.bodyMd.copyWith(color: c.fg2)),
                        if (_step == 0) ...[
                          const SizedBox(height: 24),
                          PField(
                            label: 'Email',
                            hint: 'you@gmail.com',
                            controller: _email,
                            keyboard: TextInputType.emailAddress,
                            autofill: const [AutofillHints.email],
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => isEmail(_email.text) ? _send() : null,
                          ),
                          if (_err != null) ...[const SizedBox(height: 12), AlertBanner(_err!)],
                        ],
                        if (_step == 1) ...[
                          const SizedBox(height: 28),
                          OtpInput(
                            controller: _code,
                            error: _err != null,
                            onCompleted: (_) => setState(() {
                              _step = 2;
                              _err = null;
                            }),
                            onChanged: (_) => setState(() => _err = null),
                          ),
                          if (_err != null) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(L.circleAlert, size: 16, color: c.error),
                                const SizedBox(width: 8),
                                Text(_err!, style: T.bodyMd.copyWith(color: c.error)),
                              ],
                            ),
                          ],
                          const SizedBox(height: 4),
                          SizedBox(
                            height: 48,
                            child: Row(
                              children: [
                                Text(left > 0 ? 'Resend code in 0:${left.toString().padLeft(2, '0')}' : "Didn't get it?", style: T.bodyMd.copyWith(color: c.fg2)),
                                if (left <= 0) LinkBtn('Resend code', onTap: _send),
                              ],
                            ),
                          ),
                        ],
                        if (_step == 2) ...[
                          const SizedBox(height: 24),
                          PField(
                            label: 'New password',
                            controller: _np,
                            obscure: !_show,
                            autofill: const [AutofillHints.newPassword],
                            onChanged: (_) => setState(() {}),
                            suffix: Padding(
                              padding: const EdgeInsets.only(right: 2),
                              child: EyeToggle(shown: _show, onTap: () => setState(() => _show = !_show)),
                            ),
                          ),
                          StrengthMeter(password: _np.text),
                          const SizedBox(height: 16),
                          PField(label: 'Confirm new password', controller: _np2, obscure: !_show, onChanged: (_) => setState(() {}), error: mismatch ? "Passwords don't match" : null),
                          if (_err != null) ...[const SizedBox(height: 12), AlertBanner(_err!)],
                        ],
                      ],
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Btn(label, loading: _busy, onTap: act),
          ),
        ],
      ),
    );
  }
}
