import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../widgets/ui.dart';
import '../shell.dart';

/// Landing for admin and manager accounts. Role-based sign-in already routes
/// staff here; the Admin (AD-01–45) and Manager (MG-01–28) screens are the
/// next build phase.
class StaffHome extends ConsumerWidget {
  const StaffHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final u = ref.watch(userProvider);
    final role = u?.role ?? UserRole.manager;
    final roleLabel = role == UserRole.admin ? 'Admin' : 'Manager';
    return Screen(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Image.asset('assets/images/mark.png', width: 44, semanticLabel: 'Premify LK'),
            ),
            const SizedBox(height: 24),
            Text('Hi, ${u?.firstName ?? 'there'}', style: T.headlineSm.copyWith(color: c.fg1)),
            const SizedBox(height: 4),
            Row(
              children: [
                PBadge(roleLabel, role == UserRole.admin ? Tone(c.fg1, c.surface3) : c.processing),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    u?.email ?? '',
                    style: T.bodySm.copyWith(color: c.fg2),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            PCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Well(L.briefcase, size: 48, iconSize: 22, bg: c.primaryContainer, fg: c.onPrimaryContainer),
                  const SizedBox(height: 12),
                  Text('The $roleLabel app is on its way', style: T.titleMd.copyWith(color: c.fg1)),
                  const SizedBox(height: 6),
                  Text(
                    role == UserRole.admin
                        ? 'Orders, products, people, newsletter and reports arrive in the next update. Until then, use the admin portal on premifylk.com.'
                        : 'Order processing, slip checks, restock, support and chat arrive in the next update. Until then, use the manager portal on premifylk.com.',
                    style: T.bodyMd.copyWith(color: c.fg2),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Btn(
              'Log out',
              kind: BtnKind.dangerText,
              icon: L.logOut,
              height: 48,
              onTap: () async {
                await ref.read(sessionProvider.notifier).signOut();
                if (context.mounted) context.go('/login');
              },
            ),
          ],
        ),
      ),
    );
  }
}
