import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../widgets/ui.dart';
import 'staff_state.dart';

/// Bottom nav. Admin: Dashboard, Orders, Products, Chat, More.
/// Manager: Dashboard, Orders, Inventory (low-stock dot), Chat, More.
class StaffShell extends ConsumerWidget {
  const StaffShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(staffLiveProvider);
    final c = context.c;
    final admin = ref.watch(isAdminProvider);
    final pending = ref.watch(pendingCountProvider);
    final unread = ref.watch(staffUnreadChatProvider);
    final low = ref.watch(lowStockProductsProvider).isNotEmpty;
    final items = [
      ('Dashboard', L.layoutDashboard, null as String?, false),
      ('Orders', L.receiptText, pending > 0 ? (pending > 99 ? '99+' : '$pending') : null, false),
      admin ? ('Products', L.package, null, false) : ('Inventory', L.boxes, null, low),
      ('Chat', L.messageCircle, unread > 0 ? (unread > 99 ? '99+' : '$unread') : null, false),
      ('More', L.menu, null, false),
    ];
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
                for (final (i, (label, icon, badge, dot)) in items.indexed)
                  Expanded(
                    child: Semantics(
                      selected: shell.currentIndex == i,
                      button: true,
                      label: badge != null ? '$label, $badge' : (dot ? '$label, low stock' : label),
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
                                  if (badge != null)
                                    Positioned(
                                      top: 0,
                                      right: 8,
                                      child: Container(
                                        constraints: const BoxConstraints(minWidth: 18),
                                        height: 18,
                                        padding: const EdgeInsets.symmetric(horizontal: 5),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: c.error,
                                          borderRadius: BorderRadius.circular(R.full),
                                          border: Border.all(color: c.surface, width: 2),
                                        ),
                                        child: Text(
                                          badge,
                                          style: T.labelSm.copyWith(color: c.onError, fontWeight: FontWeight.w600, height: 1),
                                        ),
                                      ),
                                    ),
                                  if (dot)
                                    Positioned(
                                      top: 4,
                                      right: 18,
                                      child: Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: c.error,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: c.surface, width: 1.5),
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
