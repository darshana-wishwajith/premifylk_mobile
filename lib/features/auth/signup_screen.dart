import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'login_screen.dart';

/// CU-05 Sign up and CU-06 Check your email.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key, this.next});
  final String? next;
  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  bool _show = false, _terms = false, _busy = false, _used = false, _done = false;
  String? _err;

  void _toLogin() => context.go(Uri(path: '/login', queryParameters: {if (widget.next != null) 'next': widget.next}).toString());

  Future<void> _create() async {
    setState(() {
      _err = null;
      _used = false;
    });
    if (_name.text.trim().isEmpty) return setState(() => _err = 'Enter your full name.');
    if (!isEmail(_email.text)) return setState(() => _err = 'Enter a valid email address, like name@gmail.com.');
    final s = Strength(_pw.text);
    if (!s.longEnough || !s.hasNumber) return setState(() => _err = 'Use at least 8 characters, with a number.');
    if (!_terms) return setState(() => _err = 'Please agree to the Terms and Privacy policy.');
    setState(() => _busy = true);
    try {
      await ref.read(authRepoProvider).signUp(name: _name.text, email: _email.text, password: _pw.text);
      if (mounted) setState(() => _done = true);
    } on AppError catch (e) {
      if (!mounted) return;
      if (e.code == 'user_already_exists' || e.code == 'user_email_already_exists') {
        setState(() => _used = true);
      } else {
        setState(() => _err = e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (_done) {
      return Screen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TopBar(onBack: _toLogin),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Well(L.mail, size: 96, iconSize: 44, bg: c.primaryContainer, fg: c.onPrimaryContainer),
                    const SizedBox(height: 20),
                    Text('Check your email', style: T.headlineSm.copyWith(color: c.fg1)),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 280),
                      child: Text.rich(
                        TextSpan(
                          style: T.bodyMd.copyWith(color: c.fg2),
                          children: [
                            const TextSpan(text: 'We sent a verification link to '),
                            TextSpan(
                              text: _email.text.trim(),
                              style: TextStyle(color: c.fg1, fontWeight: FontWeight.w600),
                            ),
                            const TextSpan(text: '. Open it to activate your account.'),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Btn('Open email app', glow: false, onTap: () => launchUrl(Uri.parse('mailto:'), mode: LaunchMode.externalApplication)),
                  const SizedBox(height: 4),
                  Btn('Back to sign in', kind: BtnKind.text, height: 48, onTap: _toLogin),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Screen(
      child: Column(
        children: [
          TopBar(onBack: () => context.canPop() ? context.pop() : _toLogin()),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight - 16),
                    child: IntrinsicHeight(
                      child: AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Image.asset('assets/images/mark.png', width: 44, semanticLabel: 'Premify LK'),
                            ),
                            const SizedBox(height: 16),
                            Text('Create your account', style: T.headlineSm.copyWith(color: c.fg1)),
                            const SizedBox(height: 4),
                            Text('Track orders and renew subscriptions in one place.', style: T.bodyMd.copyWith(color: c.fg2)),
                            if (_used) ...[const SizedBox(height: 16), AlertBanner('This email already has an account.', action: 'Sign in', onAction: _toLogin)],
                            if (_err != null) ...[const SizedBox(height: 16), AlertBanner(_err!)],
                            const SizedBox(height: 20),
                            PField(label: 'Full name', controller: _name, autofill: const [AutofillHints.name], textInputAction: TextInputAction.next),
                            const SizedBox(height: 16),
                            PField(
                              label: 'Email',
                              controller: _email,
                              keyboard: TextInputType.emailAddress,
                              autofill: const [AutofillHints.email],
                              textInputAction: TextInputAction.next,
                              onChanged: (_) => setState(() => _used = false),
                            ),
                            const SizedBox(height: 16),
                            PField(
                              label: 'Password',
                              controller: _pw,
                              obscure: !_show,
                              autofill: const [AutofillHints.newPassword],
                              onChanged: (_) => setState(() {}),
                              suffix: Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: EyeToggle(shown: _show, onTap: () => setState(() => _show = !_show)),
                              ),
                            ),
                            StrengthMeter(password: _pw.text, rule: 'At least 8 characters, with a number'),
                            const SizedBox(height: 4),
                            CheckRow(
                              checked: _terms,
                              onTap: () => setState(() => _terms = !_terms),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    const TextSpan(text: 'I agree to the '),
                                    TextSpan(
                                      text: 'Terms',
                                      style: TextStyle(color: c.onPrimaryContainer, fontWeight: FontWeight.w500),
                                    ),
                                    const TextSpan(text: ' and '),
                                    TextSpan(
                                      text: 'Privacy policy',
                                      style: TextStyle(color: c.onPrimaryContainer, fontWeight: FontWeight.w500),
                                    ),
                                    const TextSpan(text: '.'),
                                  ],
                                ),
                              ),
                            ),
                            const Spacer(),
                            const SizedBox(height: 24),
                            Btn(_busy ? 'Creating account…' : 'Create account', loading: _busy, onTap: _create),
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
                            GoogleButton(
                              onTap: () async {
                                try {
                                  await ref.read(authRepoProvider).googleSignIn();
                                  if (context.mounted) context.go('/splash');
                                } on AppError catch (e) {
                                  if (mounted) setState(() => _err = e.message);
                                }
                              },
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('Already have an account?', style: T.bodyMd.copyWith(color: c.fg2)),
                                LinkBtn('Sign in', onTap: _toLogin),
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
          ),
        ],
      ),
    );
  }
}
