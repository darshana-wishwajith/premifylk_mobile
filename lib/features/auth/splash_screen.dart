import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

/// CU-01 Splash: logo and an indeterminate bar while the session loads.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final _bar = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void initState() {
    super.initState();
    _route();
  }

  Future<void> _route() async {
    final started = DateTime.now();
    AppUser? user;
    if (Env.isConfigured) {
      try {
        user = await ref.read(sessionProvider.future);
      } catch (_) {}
    }
    final wait = const Duration(milliseconds: 1200) - DateTime.now().difference(started);
    if (wait > Duration.zero) await Future.delayed(wait);
    if (!mounted) return;
    if (!Env.isConfigured) return context.go('/msg/config');
    if (ref.read(firstRunProvider)) return context.go('/onboarding');
    if (user == null) return context.go('/home');
    context.go(user.role == UserRole.customer ? '/home' : (user.mustChangePassword ? '/staff/set-password' : '/staff'));
  }

  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      backgroundColor: c.bg,
      body: Stack(
        children: [
          Center(child: Image.asset(c.isDark ? 'assets/images/logo-white.png' : 'assets/images/logo-dark.png', width: 168, semanticLabel: 'Premify LK')),
          Positioned(
            left: 0,
            right: 0,
            bottom: 48 + MediaQuery.paddingOf(context).bottom,
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(R.full),
                child: Container(
                  width: 120,
                  height: 4,
                  color: c.surface3,
                  child: AnimatedBuilder(
                    animation: _bar,
                    builder: (_, _) => FractionalTranslation(
                      translation: Offset(-1.1 + 3.7 * Motion.standard.transform(_bar.value), 0),
                      child: FractionallySizedBox(
                        widthFactor: .45,
                        alignment: Alignment.centerLeft,
                        child: Container(
                          decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(R.full)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
