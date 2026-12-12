import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../state/app_state.dart';
import '../../widgets/appwrite_ping.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'account_screen.dart';

/// CU-41 Settings.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final _name = TextEditingController(text: ref.read(userProvider)?.name ?? '');
  late final _wa = TextEditingController(text: waPretty(ref.read(userProvider)?.whatsapp ?? ''));
  bool _prefilled = false;
  bool _saving = false, _avatarBusy = false;

  Future<void> _save() async {
    final u = ref.read(userProvider);
    if (u == null) return;
    setState(() => _saving = true);
    try {
      final nu = await ref.read(authRepoProvider).updateProfile(name: _name.text, whatsapp: _wa.text.trim().isEmpty ? '' : waE164(_wa.text), prefs: u.prefs);
      ref.read(sessionProvider.notifier).set(nu);
      if (mounted) snack(context, 'Profile saved');
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _avatar() async {
    final u = ref.read(userProvider);
    if (u == null) return;
    if (Env.productBucket.isEmpty) return snack(context, 'Profile photos need APPWRITE_BUCKET_ID in this build.');
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (x == null) return;
    setState(() => _avatarBusy = true);
    try {
      final id = await ref.read(orderRepoProvider).uploadAvatar(u.id, x.path, x.name);
      ref.read(sessionProvider.notifier).set(await ref.read(authRepoProvider).setAvatar(id, u.prefs));
      if (mounted) snack(context, 'Photo updated');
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
    if (u != null && !_prefilled) {
      _prefilled = true;
      if (_name.text.isEmpty) _name.text = u.name;
      if (_wa.text.isEmpty) _wa.text = waPretty(u.whatsapp);
    }
    final dirty = u != null && (_name.text.trim() != u.name || waDigits(_wa.text) != waDigits(u.whatsapp));
    final waBad = waInvalid(_wa.text);
    final canSave = dirty && !waBad && _name.text.trim().isNotEmpty;
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'Settings'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 0, 12),
                  child: Column(
                    children: [
                      SizedBox(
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
                                child: const Spinner(size: 28, width: 3, color: Palette.neutral0),
                              ),
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: c.bg, width: 3),
                                ),
                                child: IconBtn(L.camera, label: 'Change profile photo', dimension: 44, size: 18, bg: c.primary, color: c.onPrimary, onTap: _avatarBusy ? null : _avatar),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(u?.name ?? '', style: T.titleMd.copyWith(color: c.fg1)),
                      Text(u?.email ?? '', style: T.bodySm.copyWith(color: c.fg2)),
                    ],
                  ),
                ),
                PCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Profile', style: T.titleSm.copyWith(color: c.fg1)),
                      const SizedBox(height: 16),
                      PField(label: 'Full name', controller: _name, autofill: const [AutofillHints.name], onChanged: (_) => setState(() {})),
                      const SizedBox(height: 16),
                      PField(
                        label: 'WhatsApp number',
                        prefix: '+94',
                        controller: _wa,
                        keyboard: TextInputType.phone,
                        onChanged: (_) => setState(() {}),
                        error: waBad ? 'Enter a 9-digit mobile number starting with 7' : null,
                      ),
                      const SizedBox(height: 16),
                      LockedField(label: 'Email', value: u?.email ?? '', helper: 'Contact support to change your sign-in email.'),
                      const SizedBox(height: 16),
                      Btn(_saving ? 'Saving…' : 'Save changes', height: 48, glow: false, loading: _saving, textStyle: T.labelLg, onTap: canSave ? _save : null),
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
                      MenuRow(icon: L.shieldCheck, label: 'Email sign-in code', trailing: PBadge('On', c.completed, height: 22), onTap: null),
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
                const SizedBox(height: 12),
                Btn('Log out', kind: BtnKind.dangerText, icon: L.logOut, height: 48, onTap: () => confirmLogout(context, ref)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// CU-42 Change password sheet.
Future<void> showChangePassword(BuildContext context) => showPSheet(context, title: 'Change password', builder: (_) => const _PwSheet());

class _PwSheet extends ConsumerStatefulWidget {
  const _PwSheet();
  @override
  ConsumerState<_PwSheet> createState() => _PwSheetState();
}

class _PwSheetState extends ConsumerState<_PwSheet> {
  final _cur = TextEditingController(), _nw = TextEditingController(), _cf = TextEditingController();
  String? _err;
  bool _busy = false;

  Future<void> _go() async {
    if (_cur.text.isEmpty) return setState(() => _err = 'Enter your current password.');
    if (!Strength(_nw.text).longEnough) return setState(() => _err = 'Use at least 8 characters for the new password.');
    if (_nw.text != _cf.text) return setState(() => _err = "New passwords don't match.");
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await ref.read(authRepoProvider).changePassword(_cur.text, _nw.text);
      if (!mounted) return;
      Navigator.pop(context);
      snack(context, 'Password updated');
    } on AppError catch (e) {
      setState(() => _err = e.code == 'user_invalid_credentials' ? 'Your current password is wrong.' : e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_err != null) ...[AlertBanner(_err!), const SizedBox(height: 14)],
                PField(label: 'Current password', controller: _cur, obscure: true, autofill: const [AutofillHints.password]),
                const SizedBox(height: 14),
                PField(label: 'New password', controller: _nw, obscure: true, autofill: const [AutofillHints.newPassword], onChanged: (_) => setState(() {})),
                StrengthMeter(password: _nw.text),
                const SizedBox(height: 14),
                PField(label: 'Confirm new password', controller: _cf, obscure: true),
              ],
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.border)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Row(
            children: [
              Btn('Cancel', kind: BtnKind.text, height: 48, expand: false, onTap: () => Navigator.pop(context)),
              const SizedBox(width: 8),
              Expanded(
                child: Btn('Update password', height: 48, glow: false, loading: _busy, textStyle: T.cta, onTap: _go),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
