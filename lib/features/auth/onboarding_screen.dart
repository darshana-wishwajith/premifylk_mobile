import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';

/// CU-02 Onboarding: three slides, Skip, then Create account / Browse as guest.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Slide {
  const _Slide(this.icon, this.title, this.body, this.tags);
  final IconData icon;
  final String title, body;
  final List<(String, double, double)> tags;
}

const _slides = [
  _Slide(L.zap, 'Premium tools at Sri Lankan prices', 'Netflix, ChatGPT Plus, Canva Pro and more, paid in rupees.', [('Netflix', 24, 40), ('Canva Pro', 210, 70), ('ChatGPT', 40, 230)]),
  _Slide(L.upload, 'Pay by bank transfer', 'No card needed. Transfer, snap your slip, and upload it in the app.', [('Any bank', 30, 60), ('Slip upload', 200, 220)]),
  _Slide(L.messageCircle, 'Delivered to WhatsApp in minutes', 'Track every order and chat with a real person whenever you need help.', [('~30 min', 210, 50), ('8am–10pm', 30, 220)]),
];

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _page = PageController();
  int _i = 0;

  void _finish(String to) {
    ref.read(firstRunProvider.notifier).done();
    context.go(to);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final last = _i == _slides.length - 1;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Btn(
                    'Skip',
                    kind: BtnKind.text,
                    height: 48,
                    expand: false,
                    padding: 16,
                    onTap: () => _finish('/login'),
                    textStyle: T.labelLg.copyWith(color: c.fg2),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _page,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _i = i),
                itemBuilder: (_, i) {
                  final s = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 55,
                          child: LayoutBuilder(
                            builder: (context, box) {
                              final dx = (box.maxWidth - 312) / 2;
                              return Stack(
                                alignment: Alignment.center,
                                clipBehavior: Clip.none,
                                children: [
                                  Opacity(
                                    opacity: .3,
                                    child: Container(
                                      width: 250,
                                      height: 230,
                                      decoration: const BoxDecoration(gradient: Palette.brandGradient, borderRadius: BorderRadius.all(Radius.elliptical(125, 115))),
                                    ),
                                  ),
                                  Container(
                                    width: 136,
                                    height: 136,
                                    decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(36), boxShadow: Shadows.s3),
                                    child: Icon(s.icon, size: 60, color: c.fg1),
                                  ),
                                  for (final (label, x, y) in s.tags)
                                    Positioned(
                                      left: dx + x,
                                      top: (box.maxHeight - 280) / 2 + y,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(R.full), boxShadow: Shadows.s2),
                                        child: Text(label, style: T.labelMd.copyWith(color: c.fg1)),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(s.title, style: T.headlineMd.copyWith(color: c.fg1)),
                        const SizedBox(height: 8),
                        Text(s.body, style: T.bodyLg.copyWith(color: c.fg2)),
                        const Spacer(flex: 20),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Dots(count: _slides.length, index: _i, activeWidth: 20),
                    ),
                  ),
                  if (last) ...[
                    Btn('Create account', onTap: () => _finish('/signup')),
                    const SizedBox(height: 12),
                    Btn('Browse as guest', kind: BtnKind.text, height: 48, onTap: () => _finish('/home')),
                  ] else ...[
                    Btn(
                      'Next',
                      trailing: L.arrowRight,
                      glow: false,
                      onTap: () => _page.nextPage(duration: Motion.long, curve: Motion.emphasized),
                    ),
                    const SizedBox(height: 60),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
