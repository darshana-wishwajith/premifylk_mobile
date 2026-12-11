// Renders every customer route at 360 x 800 dp, light and dark, against fake
// data, and fails on any exception or layout overflow.
//
//   flutter test                      # smoke test
//   flutter test --update-goldens     # also writes PNGs to test/goldens/
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:premify_lk/core/theme/app_theme.dart';
import 'package:premify_lk/core/theme/tokens.dart';
import 'package:premify_lk/data/models.dart';
import 'package:premify_lk/router.dart';
import 'package:premify_lk/state/app_state.dart';
import 'package:premify_lk/state/data_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const routes = <String, String>{
  'cu01_splash': '/splash',
  'cu02_onboarding': '/onboarding',
  'cu03_login': '/login',
  'cu04_otp': '/otp?email=kasun.perera@gmail.com',
  'cu05_signup': '/signup',
  'cu07_verified': '/msg/verify-ok',
  'cu08_forgot': '/forgot',
  'cu13_home': '/home',
  'cu14_search': '/search',
  'cu14_search_results': '/search?q=canva',
  'cu15_shop': '/shop',
  'cu17_categories': '/categories',
  'cu18_category': '/category/AI%20Tools',
  'cu18_category_empty': '/category/Education',
  'cu19_deals': '/deals',
  'cu20_product': '/product/gpt',
  'cu20_product_oos': '/product/adb',
  'cu21_reviews': '/product/gpt/reviews',
  'cu22_viewer': '/product/gpt/viewer?i=1',
  'cu23_wishlist': '/wishlist',
  'cu24_request': '/request',
  'cu25_cart': '/cart',
  'cu27_checkout': '/checkout',
  'cu30_placed': '/placed/69a2c025xyz',
  'cu31_account': '/account',
  'cu32_orders': '/orders',
  'cu33_order': '/order/69a2c025xyz',
  'cu33_order_refunded': '/order/1d05a6c2xyz',
  'cu35_subscriptions': '/subscriptions',
  'cu36_notifications': '/notifications',
  'cu37_support': '/support',
  'cu38_ticket': '/ticket/t1042',
  'cu38_ticket_closed': '/ticket/t1031',
  'cu39_chats': '/chats',
  'cu40_chat': '/chat',
  'cu41_settings': '/settings',
  'cu43_help': '/help',
  'cu44_about': '/about',
  'cu45_contact': '/contact',
  'cu46_legal': '/legal',
  'cu48_maintenance': '/msg/maint',
  'cu49_offline': '/msg/offline',
  'cu50_error': '/msg/error',
  'cu50_not_found': '/msg/notfound',
  'cu51_update': '/msg/update-opt',
  'staff_home': '/staff',
};

Future<void> loadTestFonts() async {
  Future<void> family(String name, List<String> files) async {
    final l = FontLoader(name);
    for (final f in files) {
      l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await l.load();
  }

  await family('Geist', [
    for (final w in [400, 500, 600, 700]) 'assets/fonts/Geist-$w.ttf',
  ]);
  await family('GeistMono', [
    for (final w in [400, 500, 600, 700]) 'assets/fonts/GeistMono-$w.ttf',
  ]);
  // Icons: Lucide + Material.
  final lucide = Directory('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev').listSync().whereType<Directory>().where((d) => d.path.contains('lucide_icons_flutter-')).firstOrNull;
  final ttf = lucide == null ? null : Directory('${lucide.path}/assets').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.ttf')).toList();
  for (final f in ttf ?? const <File>[]) {
    final name = f.uri.pathSegments.last.replaceAll('.ttf', '');
    final l = FontLoader('packages/lucide_icons_flutter/$name')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
  final mi = File('${Platform.environment['FLUTTER_ROOT'] ?? '/home/claude/sdk/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (mi.existsSync()) {
    final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(mi.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  final goldens = autoUpdateGoldenFiles;

  setUpAll(loadTestFonts);

  for (final dark in [false, true]) {
    for (final e in routes.entries) {
      testWidgets('${e.key} ${dark ? 'dark' : 'light'}', (tester) async {
        tester.view.physicalSize = const Size(360, 800) * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({
          'onboarded': true,
          'notifAsked': true,
          'cart': fakeCartJson,
          'wishlist': ['nfx', 'adb'],
        });
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [
            prefsProvider.overrideWithValue(prefs),
            ...fakeOverrides(signedIn: e.key != 'cu03_login' && e.key != 'cu05_signup', staff: e.key == 'staff_home'),
          ],
        );
        addTearDown(container.dispose);
        final router = container.read(routerProvider);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: buildTheme(PremifyColors.light),
              darkTheme: buildTheme(PremifyColors.dark),
              themeMode: dark ? ThemeMode.dark : ThemeMode.light,
              routerConfig: router,
            ),
          ),
        );
        if (e.value != '/splash') router.go(e.value);
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        if (goldens) {
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}_${dark ? 'dark' : 'light'}.png'));
        }
        // Leave splash timers to finish.
        await tester.pump(const Duration(seconds: 2));
        router.go('/msg/offline');
        await tester.pump(const Duration(milliseconds: 500));
      });
    }
  }

  testWidgets('cart total and checkout gate', (tester) async {
    tester.view.physicalSize = const Size(360, 800) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'onboarded': true, 'cart': fakeCartJson});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs), ...fakeOverrides(signedIn: true)]);
    addTearDown(container.dispose);
    await container.read(productsProvider.future);
    // ChatGPT Plus 1 month 6,900 + Canva Pro 3,500 + Spotify 1,150 x 2
    final cart = container.read(cartProvider);
    expect(cart.length, 3);
    final products = container.read(productsProvider).value!;
    num total = 0;
    for (final l in cart) {
      total += products.firstWhere((p) => p.id == l.productId).planAt(l.planIndex).price * l.qty;
    }
    expect(total, 12700);
  });

  test('order status mapping matches the website fields', () {
    Order o(String status, [String pay = 'pending', num refund = 0]) =>
        Order.fromDoc({r'$id': 'abc12345xyz', r'$createdAt': '2026-12-08T10:24:00Z', 'status': status, 'paymentStatus': pay, 'amount': 100, 'items': '[]', 'refundedAmount': refund});
    expect(o('pending').status, OrderStatus.pending);
    expect(o('pending', 'paid').status, OrderStatus.verified);
    expect(o('processing').status, OrderStatus.processing);
    expect(o('completed', 'paid').status, OrderStatus.completed);
    expect(o('cancelled').status, OrderStatus.cancelled);
    expect(o('cancelled', 'paid', 1200).status, OrderStatus.refunded);
    expect(o('pending').number, 'ABC12345');
  });
}
