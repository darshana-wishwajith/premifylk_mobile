import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/backend.dart';
import '../data/models.dart';

/// Overridden in main() once SharedPreferences has loaded.
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

// ---------------------------------------------------------------- Theme

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.values.byName(ref.read(prefsProvider).getString('theme') ?? 'system');
  void set(ThemeMode m) {
    state = m;
    ref.read(prefsProvider).setString('theme', m.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

// ---------------------------------------------------------------- Session

/// Who is signed in. `null` = guest. Loading = checking the stored session.
class SessionNotifier extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    try {
      return await ref.read(authRepoProvider).current();
    } catch (_) {
      return null;
    }
  }

  void set(AppUser? u) => state = AsyncData(u);

  Future<void> refresh() async => state = AsyncData(await ref.read(authRepoProvider).current());

  Future<void> signOut() async {
    await ref.read(authRepoProvider).signOut();
    state = const AsyncData(null);
  }
}

final sessionProvider = AsyncNotifierProvider<SessionNotifier, AppUser?>(SessionNotifier.new);
final userProvider = Provider<AppUser?>((ref) => ref.watch(sessionProvider).value);

/// First launch shows onboarding.
class FirstRunNotifier extends Notifier<bool> {
  @override
  bool build() => !(ref.read(prefsProvider).getBool('onboarded') ?? false);
  void done() {
    state = false;
    ref.read(prefsProvider).setBool('onboarded', true);
  }
}

final firstRunProvider = NotifierProvider<FirstRunNotifier, bool>(FirstRunNotifier.new);

/// Notification prompt is shown once, after the first sign-in.
class NotifAskedNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(prefsProvider).getBool('notifAsked') ?? false;
  void done() {
    state = true;
    ref.read(prefsProvider).setBool('notifAsked', true);
  }
}

final notifAskedProvider = NotifierProvider<NotifAskedNotifier, bool>(NotifAskedNotifier.new);

// ---------------------------------------------------------------- Cart

class CartLine {
  CartLine({required this.productId, required this.planIndex, required this.qty});
  final String productId;
  final int planIndex;
  final int qty;

  CartLine withQty(int q) => CartLine(productId: productId, planIndex: planIndex, qty: q);
  Map<String, dynamic> toJson() => {'p': productId, 'v': planIndex, 'q': qty};
  static CartLine fromJson(Map<String, dynamic> j) => CartLine(productId: j['p'] as String, planIndex: j['v'] as int, qty: j['q'] as int);
}

/// Saved on the device, like the website's zustand cart.
class CartNotifier extends Notifier<List<CartLine>> {
  @override
  List<CartLine> build() {
    final raw = ref.read(prefsProvider).getString('cart');
    if (raw == null) return [];
    try {
      return [for (final j in jsonDecode(raw) as List) CartLine.fromJson(Map<String, dynamic>.from(j as Map))];
    } catch (_) {
      return [];
    }
  }

  void _save(List<CartLine> v) {
    state = v;
    ref.read(prefsProvider).setString('cart', jsonEncode([for (final l in v) l.toJson()]));
  }

  void add(Product p, int planIndex, int qty) {
    final lines = [...state];
    final i = lines.indexWhere((l) => l.productId == p.id && l.planIndex == planIndex);
    if (i >= 0) {
      lines[i] = lines[i].withQty((lines[i].qty + qty).clamp(1, p.stock));
    } else {
      lines.add(CartLine(productId: p.id, planIndex: planIndex, qty: qty.clamp(1, p.stock)));
    }
    _save(lines);
  }

  void setQty(int index, int qty) => _save([for (final (i, l) in state.indexed) i == index ? l.withQty(qty) : l]);
  CartLine removeAt(int index) {
    final l = state[index];
    _save([...state]..removeAt(index));
    return l;
  }

  void insert(int index, CartLine l) => _save([...state]..insert(index.clamp(0, state.length), l));
  void clear() => _save([]);
}

final cartProvider = NotifierProvider<CartNotifier, List<CartLine>>(CartNotifier.new);

// ---------------------------------------------------------------- Wishlist

class WishlistNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => ref.read(prefsProvider).getStringList('wishlist') ?? [];
  bool has(String id) => state.contains(id);
  void set(String id, bool on) {
    final v = [...state]..remove(id);
    if (on) v.insert(0, id);
    state = v;
    ref.read(prefsProvider).setStringList('wishlist', v);
  }
}

final wishlistProvider = NotifierProvider<WishlistNotifier, List<String>>(WishlistNotifier.new);

// ---------------------------------------------------------------- Recent searches

class RecentSearchNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => ref.read(prefsProvider).getStringList('recent') ?? [];
  void _save(List<String> v) {
    state = v;
    ref.read(prefsProvider).setStringList('recent', v);
  }

  void add(String q) {
    final t = q.trim().toLowerCase();
    if (t.isEmpty) return;
    _save([t, ...state.where((r) => r != t)].take(5).toList());
  }

  void remove(String q) => _save(state.where((r) => r != q).toList());
  void clear() => _save([]);
}

final recentSearchProvider = NotifierProvider<RecentSearchNotifier, List<String>>(RecentSearchNotifier.new);

// ---------------------------------------------------------------- Read notifications

class ReadNotifsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => (ref.read(prefsProvider).getStringList('readNotifs') ?? []).toSet();
  void markAll(Iterable<String> ids) {
    state = {...state, ...ids};
    ref.read(prefsProvider).setStringList('readNotifs', state.toList());
  }
}

final readNotifsProvider = NotifierProvider<ReadNotifsNotifier, Set<String>>(ReadNotifsNotifier.new);
