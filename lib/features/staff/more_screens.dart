import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/staff_backend.dart';
import '../../state/app_state.dart';
import '../../widgets/appwrite_ping.dart';
import '../../widgets/ui.dart';
import '../account/account_screen.dart';
import '../account/settings_screen.dart';
import '../shell.dart';
import '../system/message_screen.dart';
import 'staff_state.dart';

Future<void> staffLogout(BuildContext context, WidgetRef ref) async {
  final admin = ref.read(isAdminProvider);
  final ok = await showPDialog(
    context,
    icon: L.logOut,
    title: admin ? 'Log out of the Admin app?' : 'End your shift and log out?',
    body: 'You can sign in again any time.',
    okLabel: 'Log out',
    danger: true,
  );
  if (!ok) return;
  await ref.read(sessionProvider.notifier).signOut();
  if (context.mounted) context.go('/login');
}

/// AD-42 / MG-25 More menu.
class StaffMoreScreen extends ConsumerWidget {
  const StaffMoreScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final u = ref.watch(userProvider);
    final admin = ref.watch(isAdminProvider);
    final low = ref.watch(lowStockProductsProvider).length;
    final open = ref.watch(openTicketsCountProvider);
    final unread = ref.watch(staffUnreadNotifProvider);
    final groups = admin
        ? [
            (
              'Store',
              [
                (L.boxes, 'Inventory', '/staff/inventory', low > 0 ? '$low low' : ''),
                (L.users, 'Customers', '/staff/customers', ''),
                (L.userCog, 'Users', '/staff/users', ''),
                (L.badgeCheck, 'Managers', '/staff/managers', ''),
              ],
            ),
            (
              'Engagement',
              [
                (L.lifeBuoy, 'Support desk', '/staff/support', open > 0 ? '$open open' : ''),
                (L.mail, 'Newsletter', '/staff/subscribers', ''),
                (L.bell, 'Notifications', '/staff/notifications', unread > 0 ? '$unread new' : ''),
              ],
            ),
            ('Account', [(L.settings2, 'Settings', '/staff/settings', ''), (L.info, 'Help', '/help', '')]),
          ]
        : [
            (
              'Work',
              [
                (L.package, 'Product catalogue', '/staff/catalogue', ''),
                (L.lifeBuoy, 'Support desk', '/staff/support', open > 0 ? '$open open' : ''),
                (L.bell, 'Notifications', '/staff/notifications', unread > 0 ? '$unread new' : ''),
              ],
            ),
            ('Account', [(L.settings2, 'Settings', '/staff/settings', ''), (L.info, 'Help', '/help', '')]),
          ];
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Row(
            children: [
              Avatar(user: u, size: 56, style: T.titleMd),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(u?.name ?? '', style: T.titleMd.copyWith(color: c.fg1)),
                    Text(admin ? 'Administrator' : 'Manager', style: T.bodySm.copyWith(color: c.fg2)),
                  ],
                ),
              ),
            ],
          ),
          for (final (title, rows) in groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
              child: Text(title.toUpperCase(), style: T.labelMd.copyWith(color: c.fg2, letterSpacing: .72)),
            ),
            PCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [for (final (i, (icon, label, route, badge)) in rows.indexed) MenuRow(icon: icon, label: label, badge: badge, first: i == 0, onTap: () => context.push(route))],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Btn('Log out', kind: BtnKind.dangerText, icon: L.logOut, height: 48, onTap: () => staffLogout(context, ref)),
        ],
      ),
    );
  }
}

/// AD-43 / MG-26 Settings.
class StaffSettingsScreen extends ConsumerStatefulWidget {
  const StaffSettingsScreen({super.key});
  @override
  ConsumerState<StaffSettingsScreen> createState() => _StaffSettingsScreenState();
}

class _StaffSettingsScreenState extends ConsumerState<StaffSettingsScreen> {
  late final _name = TextEditingController(text: ref.read(userProvider)?.name ?? '');
  late final _wa = TextEditingController(text: waPretty(ref.read(userProvider)?.whatsapp ?? ''));
  bool _saving = false, _avatarBusy = false;

  Future<void> _save() async {
    final u = ref.read(userProvider)!;
    setState(() => _saving = true);
    try {
      ref.read(sessionProvider.notifier).set(await ref.read(authRepoProvider).updateProfile(name: _name.text, whatsapp: _wa.text.trim().isEmpty ? '' : waE164(_wa.text), prefs: u.prefs));
      if (mounted) snack(context, 'Profile saved');
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _avatar() async {
    final u = ref.read(userProvider)!;
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (x == null) return;
    setState(() => _avatarBusy = true);
    try {
      final id = await ref.read(staffRepoProvider).uploadProductImage(x.path, x.name);
      ref.read(sessionProvider.notifier).set(await ref.read(authRepoProvider).setAvatar(id, u.prefs));
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final u = ref.watch(userProvider);
    final admin = ref.watch(isAdminProvider);
    final prefs = ref.watch(notifPrefsProvider);
    final dirty = u != null && (_name.text.trim() != u.name || waDigits(_wa.text) != waDigits(u.whatsapp));
    final switches = admin
        ? const [('orders', 'New orders'), ('slips', 'Slips uploaded'), ('stock', 'Low stock'), ('tickets', 'New tickets')]
        : const [('slips', 'Slips uploaded'), ('stock', 'Low stock'), ('tickets', 'New tickets'), ('chat', 'Chat messages')];
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'Settings'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Center(
                  child: SizedBox(
                    width: 96,
                    height: 96,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Avatar(user: u, size: 96, style: T.headlineMd),
                        if (_avatarBusy)
                          Container(
                            decoration: BoxDecoration(color: c.scrim, shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: const Spinner(color: Palette.neutral0),
                          ),
                        Positioned(
                          right: -4,
                          bottom: -4,
                          child: IconBtn(L.camera, label: 'Change profile photo', dimension: 44, size: 18, bg: c.primary, color: c.onPrimary, onTap: Env.productBucket.isEmpty ? null : _avatar),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                PCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Profile', style: T.titleSm.copyWith(color: c.fg1)),
                      const SizedBox(height: 14),
                      PField(label: 'Name', controller: _name, onChanged: (_) => setState(() {})),
                      const SizedBox(height: 14),
                      PField(label: 'WhatsApp', prefix: '+94', controller: _wa, keyboard: TextInputType.phone, onChanged: (_) => setState(() {})),
                      const SizedBox(height: 14),
                      LockedField(label: 'Email', value: u?.email ?? ''),
                      const SizedBox(height: 14),
                      Btn('Save', height: 48, glow: false, loading: _saving, onTap: dirty ? _save : null),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                PCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                        child: Text('Security', style: T.titleSm.copyWith(color: c.fg1)),
                      ),
                      MenuRow(icon: L.lock, label: 'Change password', first: true, onTap: () => showChangePassword(context)),
                      MenuRow(
                        icon: L.logOut,
                        label: 'Sign out all devices',
                        onTap: () async {
                          if (!await showPDialog(
                            context,
                            icon: L.logOut,
                            title: 'Sign out everywhere?',
                            body: 'Every device, including this one, will need to sign in again.',
                            okLabel: 'Sign out all',
                            danger: true,
                          )) {
                            return;
                          }
                          try {
                            await ref.read(staffRepoProvider).api('sign-out-all');
                          } catch (_) {}
                          await ref.read(sessionProvider.notifier).signOut();
                          if (context.mounted) context.go('/login');
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                PCard(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Notifications', style: T.titleSm.copyWith(color: c.fg1)),
                      for (final (k, label) in switches)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: prefs[k] ?? true,
                          activeThumbColor: c.onPrimary,
                          activeTrackColor: c.primary,
                          onChanged: (v) => ref.read(notifPrefsProvider.notifier).set(k, v),
                          title: Text(label, style: T.bodyLg.copyWith(color: c.fg1)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                PCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Appearance', style: T.titleSm.copyWith(color: c.fg1)),
                      const SizedBox(height: 12),
                      const ThemePicker(),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const AppwritePing(),
                const SizedBox(height: 16),
                Center(
                  child: Text('Premify LK for Android · version 1.0.0', style: T.bodySm.copyWith(color: c.fg3)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// MG-06 Set a new password (first sign-in with an emailed temporary one).
class SetPasswordScreen extends ConsumerStatefulWidget {
  const SetPasswordScreen({super.key});
  @override
  ConsumerState<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends ConsumerState<SetPasswordScreen> {
  final _a = TextEditingController(), _b = TextEditingController();
  bool _busy = false;
  String? _err;

  Future<void> _save() async {
    if (!Strength(_a.text).longEnough) return setState(() => _err = 'Use at least 8 characters.');
    if (_a.text != _b.text) return setState(() => _err = "Passwords don't match.");
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final auth = ref.read(authRepoProvider);
      await auth.changePassword(auth.lastPassword ?? '', _a.text);
      final u = ref.read(userProvider)!;
      ref.read(sessionProvider.notifier).set(await auth.updateProfile(name: u.name, whatsapp: u.whatsapp, prefs: {...u.prefs, 'mustChangePassword': false}));
      if (mounted) context.go('/staff');
    } on AppError catch (e) {
      if (mounted) setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PopScope(
      canPop: false,
      child: Screen(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Well(L.lock, size: 64, iconSize: 28, bg: c.primaryContainer, fg: c.onPrimaryContainer),
            ),
            const SizedBox(height: 20),
            Text('Set your own password', style: T.headlineSm.copyWith(color: c.fg1)),
            const SizedBox(height: 4),
            Text('The password in your invite email was temporary.', style: T.bodyMd.copyWith(color: c.fg2)),
            const SizedBox(height: 24),
            PField(label: 'New password', controller: _a, obscure: true, onChanged: (_) => setState(() {})),
            StrengthMeter(password: _a.text),
            const SizedBox(height: 14),
            PField(label: 'Confirm new password', controller: _b, obscure: true),
            if (_err != null) ...[const SizedBox(height: 14), AlertBanner(_err!)],
            const SizedBox(height: 24),
            Btn('Save and continue', loading: _busy, onTap: _save),
          ],
        ),
      ),
    );
  }
}

/// MG-05 Manager account verification (invite email link).
class ManagerVerifyScreen extends ConsumerStatefulWidget {
  const ManagerVerifyScreen({super.key, this.email, this.token});
  final String? email, token;
  @override
  ConsumerState<ManagerVerifyScreen> createState() => _ManagerVerifyScreenState();
}

class _ManagerVerifyScreenState extends ConsumerState<ManagerVerifyScreen> {
  String? _name;
  bool? _ok;

  @override
  void initState() {
    super.initState();
    ref
        .read(staffRepoProvider)
        .api('verify-manager', {'email': widget.email ?? '', 'token': widget.token ?? ''})
        .then((r) {
          if (mounted) {
            setState(() {
              _ok = true;
              _name = '${r['name'] ?? ''}';
            });
          }
        })
        .catchError((_) {
          if (mounted) setState(() => _ok = false);
        });
  }

  @override
  Widget build(BuildContext context) {
    if (_ok == null) return Scaffold(backgroundColor: context.c.bg, body: const Loading());
    return MessageScreen(kind: _ok! ? 'invite-ok' : 'invite-bad', name: _name);
  }
}

/// Keeps model import used for role labels in this file.
String roleTitle(UserRole r) => r == UserRole.admin ? 'Administrator' : 'Manager';
