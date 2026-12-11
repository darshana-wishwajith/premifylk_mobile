import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/validators.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/staff_backend.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'orders_screens.dart';
import 'staff_common.dart';
import 'staff_state.dart';

Tone customerTone(PremifyColors c, CustomerStatus s) => switch (s) {
  CustomerStatus.active => c.completed,
  CustomerStatus.blocked => c.cancelled,
  CustomerStatus.lead => Tone(c.info, c.infoContainer),
};
String customerLabel(CustomerStatus s) => switch (s) {
  CustomerStatus.active => 'Active',
  CustomerStatus.blocked => 'Blocked',
  CustomerStatus.lead => 'Lead',
};

/// AD-28 Customers list.
class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});
  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final _q = TextEditingController();
  CustomerStatus? _s;
  bool _syncing = false;

  Future<void> _sync() async {
    setState(() => _syncing = true);
    try {
      final r = await ref.read(staffRepoProvider).api('sync-customers');
      ref.invalidate(staffCustomersProvider);
      if (mounted) snack(context, 'Updated ${r['updated'] ?? 0} customers');
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final async = ref.watch(staffCustomersProvider);
    final all = async.value ?? const <Customer>[];
    final q = _q.text.trim().toLowerCase();
    final base = all.where((cu) => q.isEmpty || '${cu.name} ${cu.email} ${cu.whatsapp}'.toLowerCase().contains(q)).toList();
    final list = base.where((cu) => _s == null || cu.status == _s).toList();
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(
            title: 'Customers',
            actions: [_syncing ? const Padding(padding: EdgeInsets.all(14), child: Spinner(size: 20)) : IconBtn(L.refreshCw, label: 'Sync accounts', onTap: _sync)],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: StaffSearch(controller: _q, hint: 'Name, email or WhatsApp', onChanged: (_) => setState(() {})),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: ChipRow(
              children: [
                CountChip('All', selected: _s == null, count: base.length, onTap: () => setState(() => _s = null)),
                for (final s in CustomerStatus.values) CountChip(customerLabel(s), selected: _s == s, count: base.where((cu) => cu.status == s).length, onTap: () => setState(() => _s = s)),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: c.primary,
              onRefresh: () async => ref.invalidate(staffCustomersProvider),
              child: async.isLoading && !async.hasValue
                  ? ListView(
                      children: const [
                        Skeleton(heights: [64, 64, 64]),
                      ],
                    )
                  : list.isEmpty
                  ? ListView(
                      children: [
                        EmptyState(
                          icon: L.users,
                          title: all.isEmpty ? 'No customers yet' : 'No customers match',
                          body: all.isEmpty ? 'Customers appear after their first order.' : 'Try another search or status.',
                        ),
                      ],
                    )
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final cu = list[i];
                        return InkWell(
                          onTap: () => context.push('/staff/customer/${cu.id}'),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 72),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              border: Border(bottom: BorderSide(color: c.border)),
                            ),
                            child: Row(
                              children: [
                                Initials(initials(cu.name.isEmpty ? cu.email : cu.name), size: 40),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(cu.name.isEmpty ? cu.email : cu.name, style: T.titleSm.copyWith(color: c.fg1)),
                                      Text(
                                        cu.email.isNotEmpty ? cu.email : cu.whatsapp,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: T.bodySm.copyWith(color: c.fg2),
                                      ),
                                      Text('${cu.totalOrders} orders · ${rs(cu.totalSpent)}', style: T.bodySm.copyWith(color: c.fg3)),
                                    ],
                                  ),
                                ),
                                PBadge(customerLabel(cu.status), customerTone(c, cu.status), height: 22),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// AD-29 Customer detail (+ AD-30 edit).
class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final cu = (ref.watch(staffCustomersProvider).value ?? const <Customer>[]).where((x) => x.id == id).firstOrNull;
    if (cu == null) {
      return Screen(
        child: Column(
          children: [
            const TopBar(),
            Expanded(
              child: ref.watch(staffCustomersProvider).isLoading ? const Loading() : const EmptyState(icon: L.user, title: 'Customer not found', body: 'They may have been removed.'),
            ),
          ],
        ),
      );
    }
    final orders = (ref.watch(staffOrdersProvider).value ?? const <Order>[]).where((o) => o.customerEmail.toLowerCase() == cu.email.toLowerCase()).toList();
    final spent = orders.where((o) => o.isPaid).fold<num>(0, (a, o) => a + o.net);

    Future<void> setStatus(CustomerStatus s) async {
      if (s == CustomerStatus.blocked && !await showPDialog(context, icon: L.ban, title: 'Block ${cu.name}?', body: "They won't be able to sign in or order.", okLabel: 'Block', danger: true)) return;
      try {
        await ref.read(staffRepoProvider).api('set-customer-status', {'customerId': cu.id, 'status': s.name});
        ref.invalidate(staffCustomersProvider);
        if (context.mounted) snack(context, s == CustomerStatus.blocked ? 'Customer blocked' : 'Customer unblocked');
      } on AppError catch (e) {
        if (context.mounted) snack(context, e.message);
      }
    }

    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(
            actions: [IconBtn(L.pencil, label: 'Edit customer', onTap: () => showEditCustomer(context, ref, cu))],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Row(
                  children: [
                    Initials(initials(cu.name), size: 64, bg: c.primaryContainer, fg: c.onPrimaryContainer, style: T.titleLg),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(cu.name, style: T.titleLg.copyWith(color: c.fg1)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              PBadge(customerLabel(cu.status), customerTone(c, cu.status), height: 22),
                              const SizedBox(width: 8),
                              Text('Since ${dayMonthYear(cu.createdAt)}', style: T.bodySm.copyWith(color: c.fg2)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Btn(
                        'Call',
                        kind: BtnKind.outline,
                        icon: L.phone,
                        height: 48,
                        padding: 8,
                        onTap: cu.whatsapp.isEmpty && cu.phone.isEmpty ? null : () => callNumber(cu.phone.isEmpty ? cu.whatsapp : cu.phone),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Btn('WhatsApp', kind: BtnKind.dark, icon: L.messageCircle, height: 48, padding: 8, onTap: cu.whatsapp.isEmpty ? null : () => whatsApp(cu.whatsapp)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Btn(
                        'Email',
                        kind: BtnKind.outline,
                        icon: L.mail,
                        height: 48,
                        padding: 8,
                        onTap: cu.email.isEmpty ? null : () => launchUrl(Uri(scheme: 'mailto', path: cu.email)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                StatGrid(
                  children: [
                    StatCard(icon: L.receiptText, label: 'Orders', value: '${orders.length}'),
                    StatCard(icon: L.wallet, label: 'Total spent', value: rs(spent)),
                  ],
                ),
                const SizedBox(height: 8),
                kv(context, 'Last order', orders.isEmpty ? '—' : dayMonthYear(orders.first.createdAt)),
                kv(context, 'Email', cu.email.isEmpty ? '—' : cu.email),
                kv(context, 'WhatsApp', cu.whatsapp.isEmpty ? '—' : cu.whatsapp),
                const SizedBox(height: 12),
                Text('Recent orders', style: T.titleSm.copyWith(color: c.fg1)),
                const SizedBox(height: 8),
                if (orders.isEmpty)
                  Text('No orders yet.', style: T.bodySm.copyWith(color: c.fg2))
                else
                  PCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: [for (final o in orders.take(5)) StaffOrderRow(order: o, compact: true)]),
                  ),
                const SizedBox(height: 20),
                if (cu.status == CustomerStatus.lead && cu.whatsapp.isNotEmpty)
                  Btn(
                    'Invite to app',
                    icon: L.userPlus,
                    glow: false,
                    onTap: () => whatsApp(
                      cu.whatsapp,
                      'Hi ${cu.name}! Track your Premify LK orders and renew in a tap: sign up at https://premifylk.com/signup with ${cu.email.isEmpty ? 'your email' : cu.email}.',
                    ),
                  ),
                const SizedBox(height: 8),
                cu.status == CustomerStatus.blocked
                    ? Btn('Unblock customer', kind: BtnKind.outline, icon: L.shieldCheck, height: 48, onTap: () => setStatus(CustomerStatus.active))
                    : Btn('Block customer', kind: BtnKind.dangerText, icon: L.ban, height: 48, onTap: () => setStatus(CustomerStatus.blocked)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showEditCustomer(BuildContext context, WidgetRef ref, Customer cu) {
  final name = TextEditingController(text: cu.name), phone = TextEditingController(text: cu.phone), wa = TextEditingController(text: cu.whatsapp);
  return showPSheet(
    context,
    title: 'Edit customer',
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom * 0),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PField(label: 'Name', controller: name),
            const SizedBox(height: 14),
            PField(label: 'Phone', controller: phone, keyboard: TextInputType.phone),
            const SizedBox(height: 14),
            PField(label: 'WhatsApp', controller: wa, keyboard: TextInputType.phone),
            const SizedBox(height: 14),
            LockedField(label: 'Email', value: cu.email),
            const SizedBox(height: 20),
            Btn(
              'Save',
              glow: false,
              onTap: () async {
                try {
                  await ref.read(staffRepoProvider).updateCustomer(cu.id, {'name': name.text.trim(), 'phone': phone.text.trim(), 'whatsapp': wa.text.trim()});
                  ref.invalidate(staffCustomersProvider);
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) snack(context, 'Customer saved');
                } on AppError catch (e) {
                  if (context.mounted) snack(context, e.message);
                }
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// AD-31 Users (Appwrite Auth, through staff-api).
class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});
  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  final _q = TextEditingController();
  String _role = 'All';
  bool? _active;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final async = ref.watch(staffUsersProvider);
    final all = async.value ?? const <StaffUserRow>[];
    final q = _q.text.trim().toLowerCase();
    final list = all.where((u) => (q.isEmpty || '${u.name} ${u.email}'.toLowerCase().contains(q)) && (_role == 'All' || u.role == _role) && (_active == null || u.active == _active)).toList();
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(
            title: 'Users',
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text('${all.length}', style: T.bodyMd.copyWith(color: c.fg2)),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StaffSearch(controller: _q, hint: 'Name or email', onChanged: (_) => setState(() {})),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: ChipRow(
              children: [
                for (final r in const ['All', 'Admin', 'Manager', 'Customer']) PChip(r, selected: _role == r, onTap: () => setState(() => _role = r)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: ChipRow(
              children: [
                PChip('Active', selected: _active == true, onTap: () => setState(() => _active = _active == true ? null : true)),
                PChip('Blocked', selected: _active == false, onTap: () => setState(() => _active = _active == false ? null : false)),
              ],
            ),
          ),
          Expanded(
            child: async.isLoading && !async.hasValue
                ? const Skeleton(heights: [64, 64, 64])
                : async.hasError && !async.hasValue
                ? ErrorRetry(error: async.error!, onRetry: () => ref.invalidate(staffUsersProvider))
                : list.isEmpty
                ? const EmptyState(icon: L.users, title: 'No users match', body: 'Try another search or filter.')
                : RefreshIndicator(
                    color: c.primary,
                    onRefresh: () async => ref.invalidate(staffUsersProvider),
                    child: ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final u = list[i];
                        return InkWell(
                          onTap: () => _detail(u),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 72),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              border: Border(bottom: BorderSide(color: c.border)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              u.name.isEmpty ? u.email : u.name,
                                              overflow: TextOverflow.ellipsis,
                                              style: T.titleSm.copyWith(color: c.fg1),
                                            ),
                                          ),
                                          if (u.verified) ...[const SizedBox(width: 4), Icon(L.badgeCheck, size: 16, color: c.info, semanticLabel: 'Verified')],
                                        ],
                                      ),
                                      Text(
                                        u.email,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: T.bodySm.copyWith(color: c.fg2),
                                      ),
                                      Text('Joined ${dayMonthYear(u.joined)}', style: T.bodySm.copyWith(color: c.fg3)),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Tag(
                                      u.role,
                                      tone: u.role == 'Admin'
                                          ? Tone(c.fg1, c.surface3)
                                          : u.role == 'Manager'
                                          ? c.processing
                                          : null,
                                    ),
                                    const SizedBox(height: 4),
                                    PBadge(u.active ? 'Active' : 'Blocked', u.active ? c.completed : c.cancelled, height: 22),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void _detail(StaffUserRow u) {
    final customers = ref.read(staffCustomersProvider).value ?? const <Customer>[];
    final linked = customers.where((cu) => cu.userId == u.id || cu.email.toLowerCase() == u.email.toLowerCase()).firstOrNull;
    showPSheet(
      context,
      title: u.name.isEmpty ? u.email : u.name,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            kv(ctx, 'Email', u.email),
            kv(ctx, 'Role', u.role),
            kv(ctx, 'Email verified', u.verified ? 'Yes' : 'No'),
            kv(ctx, 'Joined', dayMonthYear(u.joined)),
            kv(ctx, 'Last active', u.lastActive == null ? '—' : dayMonthTime(u.lastActive!)),
            kv(ctx, 'Customer record', linked == null ? 'None' : '${linked.totalOrders} orders · ${rs(linked.totalSpent)}'),
            kv(ctx, 'Status', u.active ? 'Active' : 'Blocked'),
          ],
        ),
      ),
    );
  }
}

/// AD-32 Managers list.
class ManagersScreen extends ConsumerWidget {
  const ManagersScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final async = ref.watch(staffManagersProvider);
    final list = async.value ?? const <Manager>[];

    Future<void> setActive(Manager m, bool v) async {
      if (!v && !await showPDialog(context, icon: L.userX, title: 'Deactivate ${m.name}?', body: "They'll be signed out and can't sign in.", okLabel: 'Deactivate', danger: true)) return;
      try {
        await ref.read(staffRepoProvider).api('update-manager', {'id': m.id, 'active': v});
        ref.invalidate(staffManagersProvider);
        if (context.mounted) snack(context, v ? '${m.name} can sign in again' : '${m.name} deactivated');
      } on AppError catch (e) {
        if (context.mounted) snack(context, e.message);
      }
    }

    Future<void> resetPw(Manager m) async {
      final t = TextEditingController();
      await showPSheet(
        context,
        title: 'Reset password',
        builder: (ctx) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${m.name} must change it on their next sign-in.', style: T.bodyMd.copyWith(color: ctx.c.fg2)),
              const SizedBox(height: 14),
              PField(label: 'New temporary password', controller: t),
              const SizedBox(height: 20),
              Btn(
                'Set password',
                glow: false,
                onTap: () async {
                  if (t.text.length < 8) return snack(ctx, 'Use at least 8 characters');
                  try {
                    await ref.read(staffRepoProvider).api('update-manager', {'id': m.id, 'password': t.text});
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) snack(context, 'Password reset. Share it with ${m.name} privately.');
                  } on AppError catch (e) {
                    if (ctx.mounted) snack(ctx, e.message);
                  }
                },
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: c.bg,
      floatingActionButton: AddFab(label: 'Add manager', text: 'Add manager', onTap: () => context.push('/staff/manager/new')),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TopBar(title: 'Managers'),
            Expanded(
              child: async.isLoading && !async.hasValue
                  ? const Skeleton(heights: [120, 120])
                  : list.isEmpty
                  ? EmptyState(
                      icon: L.userCog,
                      title: 'No managers yet',
                      body: 'Add a manager to help process orders and answer customers.',
                      action: 'Add manager',
                      onAction: () => context.push('/staff/manager/new'),
                    )
                  : RefreshIndicator(
                      color: c.primary,
                      onRefresh: () async => ref.invalidate(staffManagersProvider),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                        children: [
                          for (final m in list)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: PCard(
                                onTap: () => context.push('/staff/manager/${m.id}'),
                                padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                                child: Row(
                                  children: [
                                    ManagerPhoto(manager: m, size: 48),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(m.name, style: T.titleSm.copyWith(color: c.fg1)),
                                          Text(
                                            m.email,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: T.bodySm.copyWith(color: c.fg2),
                                          ),
                                          if (m.whatsapp.isNotEmpty) Text(m.whatsapp, style: T.bodySm.copyWith(color: c.fg3)),
                                          const SizedBox(height: 4),
                                          Tag(m.verified ? 'Verified' : 'Invite pending', tone: m.verified ? c.completed : c.pending),
                                        ],
                                      ),
                                    ),
                                    Switch(value: m.active, activeThumbColor: c.onPrimary, activeTrackColor: c.primary, onChanged: (v) => setActive(m, v)),
                                    PopupMenuButton<String>(
                                      tooltip: 'More',
                                      icon: Icon(L.ellipsisVertical, color: c.fg2),
                                      color: c.surface,
                                      onSelected: (v) => switch (v) {
                                        'edit' => context.push('/staff/manager/${m.id}/edit'),
                                        'salary' => context.push('/staff/manager/${m.id}'),
                                        _ => resetPw(m),
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                                        PopupMenuItem(value: 'salary', child: Text('Salary')),
                                        PopupMenuItem(value: 'reset', child: Text('Reset password')),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class ManagerPhoto extends StatelessWidget {
  const ManagerPhoto({super.key, required this.manager, required this.size});
  final Manager manager;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fb = Initials(initials(manager.name), size: size, bg: c.primaryContainer, fg: c.onPrimaryContainer, style: size > 56 ? T.titleLg : T.labelLg);
    final url = manager.photo == null || manager.photo!.isEmpty ? null : productImageUrl(manager.photo!);
    if (url == null) return fb;
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: CachedNetworkImage(imageUrl: url, fit: BoxFit.cover, errorWidget: (_, _, _) => fb, placeholder: (_, _) => fb),
      ),
    );
  }
}

/// AD-33 Add / edit manager.
class ManagerFormScreen extends ConsumerStatefulWidget {
  const ManagerFormScreen({super.key, this.id});
  final String? id;
  @override
  ConsumerState<ManagerFormScreen> createState() => _ManagerFormScreenState();
}

class _ManagerFormScreenState extends ConsumerState<ManagerFormScreen> {
  final _name = TextEditingController(), _email = TextEditingController(), _wa = TextEditingController(), _nic = TextEditingController(), _pw = TextEditingController();
  Manager? _m;
  String? _photo;
  bool _busy = false, _photoBusy = false, _loaded = false;
  String? _err;

  Future<void> _pickPhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (x == null) return;
    setState(() => _photoBusy = true);
    try {
      _photo = await ref.read(staffRepoProvider).uploadProductImage(x.path, x.name);
    } on AppError catch (e) {
      if (mounted) snack(context, e.message);
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || (_m == null && !isEmail(_email.text))) return setState(() => _err = 'Add a name and a valid email.');
    if (_pw.text.isNotEmpty && _pw.text.length < 8) return setState(() => _err = 'Passwords need at least 8 characters.');
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      if (_m == null) {
        await ref.read(staffRepoProvider).api('create-manager', {
          'name': _name.text.trim(),
          'email': _email.text.trim(),
          'whatsapp': _wa.text.trim(),
          'nic': _nic.text.trim(),
          if (_pw.text.isNotEmpty) 'password': _pw.text,
          'photo': ?_photo,
        });
      } else {
        await ref.read(staffRepoProvider).api('update-manager', {
          'id': _m!.id,
          'name': _name.text.trim(),
          'whatsapp_number': _wa.text.trim(),
          'nic': _nic.text.trim(),
          if (_pw.text.isNotEmpty) 'password': _pw.text,
          'profile_pic': ?_photo,
        });
      }
      ref.invalidate(staffManagersProvider);
      if (!mounted) return;
      if (_m == null) {
        await showPDialog(
          context,
          icon: L.mailPlus,
          title: 'Invite sent',
          body: 'Invite sent to ${_email.text.trim()} – they must verify and change their password on first sign-in.',
          okLabel: 'Done',
          cancelLabel: 'Close',
        );
      } else {
        snack(context, 'Manager saved');
      }
      if (mounted) context.pop();
    } on AppError catch (e) {
      if (mounted) setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (widget.id != null && !_loaded) {
      final m = (ref.watch(staffManagersProvider).value ?? const <Manager>[]).where((x) => x.id == widget.id).firstOrNull;
      if (m == null) {
        return Screen(
          child: Column(
            children: [
              const TopBar(title: 'Edit manager'),
              const Expanded(child: Loading()),
            ],
          ),
        );
      }
      _m = m;
      _name.text = m.name;
      _email.text = m.email;
      _wa.text = m.whatsapp;
      _nic.text = m.nic;
      _loaded = true;
    }
    return Screen(
      bottom: StickyBar(
        child: Btn(_m == null ? 'Send invite' : 'Save', loading: _busy, onTap: _save),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(title: _m == null ? 'Add manager' : 'Edit manager'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Center(
                  child: Stack(
                    children: [
                      _photo != null
                          ? ClipOval(
                              child: SizedBox.square(
                                dimension: 96,
                                child: Image.network(productImageUrl(_photo!) ?? '', fit: BoxFit.cover, errorBuilder: (_, _, _) => Initials(initials(_name.text), size: 96)),
                              ),
                            )
                          : (_m != null ? ManagerPhoto(manager: _m!, size: 96) : Well(L.user, size: 96, bg: c.surface2)),
                      if (_photoBusy)
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(color: c.scrim, shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: const Spinner(color: Palette.neutral0),
                          ),
                        ),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: IconBtn(L.camera, label: 'Upload photo', dimension: 44, size: 18, bg: c.primary, color: c.onPrimary, onTap: _pickPhoto),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                PField(label: 'Name', controller: _name),
                const SizedBox(height: 14),
                _m == null ? PField(label: 'Email', controller: _email, keyboard: TextInputType.emailAddress) : LockedField(label: 'Email', value: _m!.email),
                const SizedBox(height: 14),
                PField(label: 'WhatsApp', controller: _wa, keyboard: TextInputType.phone),
                const SizedBox(height: 14),
                PField(label: 'NIC', controller: _nic, formatters: [LengthLimitingTextInputFormatter(12)]),
                const SizedBox(height: 14),
                PField(
                  label: _m == null ? 'Password' : 'Set new password',
                  labelTrailing: '(optional)',
                  controller: _pw,
                  helper: _m == null ? 'Leave empty to generate one' : 'They will be asked to change it on next sign-in',
                ),
                if (_err != null) ...[const SizedBox(height: 14), AlertBanner(_err!)],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// AD-34 Manager detail and salary.
class ManagerDetailScreen extends ConsumerStatefulWidget {
  const ManagerDetailScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ManagerDetailScreen> createState() => _ManagerDetailScreenState();
}

class _ManagerDetailScreenState extends ConsumerState<ManagerDetailScreen> {
  final _base = TextEditingController(text: '50000'), _comm = TextEditingController(text: '100');
  String _period = 'This month';

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final m = (ref.watch(staffManagersProvider).value ?? const <Manager>[]).where((x) => x.id == widget.id).firstOrNull;
    if (m == null) {
      return Screen(
        child: Column(
          children: [
            const TopBar(),
            const Expanded(child: Loading()),
          ],
        ),
      );
    }
    final orders = (ref.watch(staffOrdersProvider).value ?? const <Order>[]).where((o) => o.processedBy == m.userId && o.status != OrderStatus.cancelled).toList();
    final now = DateTime.now();
    final since = switch (_period) {
      'Last month' => DateTime(now.year, now.month - 1),
      'All time' => DateTime(2000),
      _ => DateTime(now.year, now.month),
    };
    final until = _period == 'Last month' ? DateTime(now.year, now.month) : now.add(const Duration(days: 1));
    final inPeriod = orders.where((o) => !o.createdAt.isBefore(since) && o.createdAt.isBefore(until)).length;
    final thisMonth = orders.where((o) => o.createdAt.isAfter(DateTime(now.year, now.month))).length;
    final base = num.tryParse(_base.text) ?? 0, comm = num.tryParse(_comm.text) ?? 0;
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TopBar(
            actions: [IconBtn(L.pencil, label: 'Edit manager', onTap: () => context.push('/staff/manager/${m.id}/edit'))],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Row(
                  children: [
                    ManagerPhoto(manager: m, size: 64),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.name, style: T.titleLg.copyWith(color: c.fg1)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              PBadge(m.active ? 'Active' : 'Inactive', m.active ? c.completed : c.refunded, height: 22),
                              const SizedBox(width: 6),
                              Tag(m.verified ? 'Verified' : 'Invite pending', tone: m.verified ? c.completed : c.pending),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                kv(context, 'Email', m.email),
                if (m.whatsapp.isNotEmpty) kv(context, 'WhatsApp', m.whatsapp),
                if (m.nic.isNotEmpty) kv(context, 'NIC', m.nic, mono: true),
                const SizedBox(height: 12),
                StatGrid(
                  children: [
                    StatCard(icon: L.calendar, label: 'Processed this month', value: '$thisMonth'),
                    StatCard(icon: L.circleCheck, label: 'All time', value: '${orders.length}'),
                  ],
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Salary calculator',
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final p in const ['This month', 'Last month', 'All time']) PChip(p, selected: _period == p, onTap: () => setState(() => _period = p)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: PField(
                            label: 'Base salary',
                            controller: _base,
                            keyboard: TextInputType.number,
                            formatters: [FilteringTextInputFormatter.digitsOnly],
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: PField(label: 'Per order', controller: _comm, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly], onChanged: (_) => setState(() {})),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    kv(context, 'Orders processed', '$inPeriod'),
                    kv(context, 'Commission', rs(inPeriod * comm)),
                    Divider(color: c.border, height: 16),
                    Row(
                      children: [
                        Text('Total', style: T.titleSm.copyWith(color: c.fg1)),
                        const Spacer(),
                        Text(rs(base + inPeriod * comm), style: T.priceXl.copyWith(color: c.fg1)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Recent orders processed', style: T.titleSm.copyWith(color: c.fg1)),
                const SizedBox(height: 8),
                if (orders.isEmpty)
                  Text('None yet.', style: T.bodySm.copyWith(color: c.fg2))
                else
                  PCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: [for (final o in orders.take(5)) StaffOrderRow(order: o, compact: true)]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
