import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/tokens.dart';
import '../state/app_state.dart';
import '../widgets/ui.dart';

/// Bottom navigation: Home, Shop, Cart (badge), Orders, Account — 80dp.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final cartQty = ref.watch(cartProvider).fold<int>(0, (a, l) => a + l.qty);
    const items = [('Home', L.house), ('Shop', L.layoutGrid), ('Cart', L.shoppingCart), ('Orders', L.package), ('Account', L.user)];
    return Scaffold(
      backgroundColor: c.bg,
      body: shell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 80,
            child: Row(
              children: [
                for (final (i, (label, icon)) in items.indexed)
                  Expanded(
                    child: Semantics(
                      selected: shell.currentIndex == i,
                      button: true,
                      label: i == 2 && cartQty > 0 ? '$label, $cartQty items' : label,
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: () => shell.goBranch(i, initialLocation: i == shell.currentIndex),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 64,
                              height: 32,
                              decoration: BoxDecoration(color: shell.currentIndex == i ? c.primaryContainer : Colors.transparent, borderRadius: BorderRadius.circular(R.full)),
                              child: Stack(
                                alignment: Alignment.center,
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(icon, size: 22, color: shell.currentIndex == i ? c.onPrimaryContainer : c.fg2),
                                  if (i == 2 && cartQty > 0)
                                    Positioned(
                                      top: 0,
                                      right: 10,
                                      child: Container(
                                        constraints: const BoxConstraints(minWidth: 18),
                                        height: 18,
                                        padding: const EdgeInsets.symmetric(horizontal: 5),
                                        decoration: BoxDecoration(
                                          color: c.fg1,
                                          borderRadius: BorderRadius.circular(R.full),
                                          border: Border.all(color: c.surface, width: 2),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '$cartQty',
                                          style: T.labelSm.copyWith(color: c.surface, fontWeight: FontWeight.w600, height: 1),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              style: T.labelMd.copyWith(color: shell.currentIndex == i ? c.fg1 : c.fg2, fontWeight: shell.currentIndex == i ? FontWeight.w600 : FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Plain screen frame used by every non-tab screen.
class Screen extends StatelessWidget {
  const Screen({super.key, required this.child, this.bottom, this.bg, this.top = true});
  final Widget child;
  final Widget? bottom;
  final Color? bg;
  final bool top;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg ?? context.c.bg,
    resizeToAvoidBottomInset: true,
    body: SafeArea(top: top, bottom: bottom == null, child: child),
    bottomNavigationBar: bottom,
  );
}
