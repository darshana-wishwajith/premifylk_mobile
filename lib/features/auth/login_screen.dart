import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import '../shell.dart';

/// CU-03 Login. One sign-in for every role: after the emailed code the app
/// opens the customer, manager or admin experience from the account labels.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.next});
  final String? next;
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  bool _show = false, _remember = true, _busy = false, _unverified = false, _resent = false;
  String? _err;

  Future<void> _signIn() async {
    final email = _email.text.trim();
    if (!isEmail(email)) return setState(() => _err = 'Enter a valid email address, like name@gmail.com.');
    if (_pw.text.isEmpty) return setState(() => _err = 'Enter your password to sign in.');
    setState(() {
      _busy = true;
      _err = null;
      _unverified = false;
    });
    try {
      final step = await ref.read(authRepoProvider).signIn(email, _pw.text);
      if (!mounted) return;
      if (step == SignInStep.unverified) {
        await ref.read(authRepoProvider).signOut();
        setState(() => _unverified = true);
      } else {
        context.push(Uri(path: '/otp', queryParameters: {'email': email, if (widget.next != null) 'next': widget.next}).toString());
      }
    } on AppError catch (e) {
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await ref.read(authRepoProvider).resendVerification(_email.text, _pw.text);
    } catch (_) {}
    if (mounted) {
      setState(() {
        _unverified = false;
        _resent = true;
      });
    }
  }

  Future<void> _google() async {
    try {
      await ref.read(authRepoProvider).googleSignIn();
      await ref.read(sessionProvider.notifier).refresh();
      final u = ref.read(userProvider);
      if (!mounted || u == null) return;
      context.go(u.role == UserRole.customer ? (widget.next ?? '/home') : '/staff');
    } on AppError catch (e) {
      if (mounted) setState(() => _err = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Screen(
      child: LayoutBuilder(
        builder: (context, box) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 40),
              child: IntrinsicHeight(
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (context.canPop())
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Transform.translate(
                            offset: const Offset(-12, -12),
                            child: IconBtn(L.arrowLeft, label: 'Back', onTap: () => context.pop()),
                          ),
                        )
                      else
                        const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Image.asset('assets/images/mark.png', width: 52, semanticLabel: 'Premify LK'),
                      ),
                      const SizedBox(height: 24),
                      Text('Welcome back', style: T.headlineSm.copyWith(color: c.fg1)),
                      const SizedBox(height: 4),
                      Text('Sign in to check out faster and track your orders.', style: T.bodyMd.copyWith(color: c.fg2)),
                      if (_err != null) ...[const SizedBox(height: 16), AlertBanner(_err!)],
                      if (_unverified) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                          decoration: BoxDecoration(color: c.pending.bg, borderRadius: BorderRadius.circular(R.lg)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(L.mail, size: 18, color: c.pending.fg),
                                  const SizedBox(width: 10),
                                  Text('Please verify your email first', style: T.titleSm.copyWith(color: c.pending.fg)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Padding(
                                padding: const EdgeInsets.only(left: 28),
                                child: Text('Open the link we sent to ${_email.text.trim()}.', style: T.bodyMd.copyWith(color: c.fg1)),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(left: 20),
                                child: LinkBtn('Resend verification email', onTap: _resend, color: c.pending.fg, underline: true, height: 40),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_resent) ...[const SizedBox(height: 16), const AlertBanner('If that account needs verification, a new link has been sent.', kind: BannerKind.info)],
                      const SizedBox(height: 24),
                      PField(
                        label: 'Email',
                        controller: _email,
                        keyboard: TextInputType.emailAddress,
                        autofill: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() => _err = null),
                      ),
                      const SizedBox(height: 16),
                      PField(
                        label: 'Password',
                        controller: _pw,
                        obscure: !_show,
                        autofill: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _signIn(),
                        onChanged: (_) => setState(() => _err = null),
                        suffix: Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: EyeToggle(shown: _show, onTap: () => setState(() => _show = !_show)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: CheckRow(
                              checked: _remember,
                              onTap: () => setState(() => _remember = !_remember),
                              child: Text('Remember me', style: T.bodyMd.copyWith(color: c.fg1)),
                            ),
                          ),
                          LinkBtn('Forgot password?', onTap: () => context.push('/forgot')),
                        ],
                      ),
                      const Spacer(),
                      const SizedBox(height: 24),
                      Btn(_busy ? 'Signing in…' : 'Sign in', loading: _busy, onTap: _signIn),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Row(
                          children: [
                            Expanded(child: Divider(color: c.border)),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Text('or', style: T.labelMd.copyWith(color: c.fg3)),
                            ),
                            Expanded(child: Divider(color: c.border)),
                          ],
                        ),
                      ),
                      GoogleButton(onTap: _google),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('New here?', style: T.bodyMd.copyWith(color: c.fg2)),
                          LinkBtn(
                            'Create account',
                            onTap: () => context.push(Uri(path: '/signup', queryParameters: {if (widget.next != null) 'next': widget.next}).toString()),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Continue with Google',
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(R.lg),
          border: Border.all(color: c.borderStrong),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Initials('G', size: 20, style: T.labelSm.copyWith(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(width: 10),
            Text('Continue with Google', style: T.labelLg.copyWith(color: c.fg1)),
          ],
        ),
      ),
    );
  }
}
