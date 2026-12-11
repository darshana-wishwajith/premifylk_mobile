// Renders every Admin and Manager route at 360 x 800 dp, light and dark,
// against fake data; fails on any exception or layout overflow. Also checks
// that managers never reach owner-only screens or see owner-only controls.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:premify_lk/core/theme/app_theme.dart';
import 'package:premify_lk/core/theme/tokens.dart';
import 'package:premify_lk/data/models.dart';
import 'package:premify_lk/features/staff/order_actions.dart';
import 'package:premify_lk/router.dart';
import 'package:premify_lk/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'screens_test.dart' show loadTestFonts;

const both = <String, String>{
  'dashboard': '/staff',
  'notifications': '/staff/notifications',
  'orders': '/staff/orders',
  'range': '/staff/range',
  'order_pending': '/staff/order/69a2c025aa',
  'order_no_slip': '/staff/order/7c3d9a12bb',
  'order_verified': '/staff/order/5e1f0b77cc',
  'order_processing': '/staff/order/2a9c4d10dd',
  'order_completed': '/staff/order/3b7e9f14ee',
  'order_refunded': '/staff/order/1d05a6c2ff',
  'order_history': '/staff/order/1d05a6c2ff/history',
  'tab3': '/staff/p',
  'inventory': '/staff/inventory',
  'support': '/staff/support',
  'ticket': '/staff/ticket/t1042',
  'chat_inbox': '/staff/chat',
  'chat_thread': '/staff/chat/u1',
  'more': '/staff/more',
  'settings': '/staff/settings',
  'set_password': '/staff/set-password',
};

const adminOnly = <String, String>{
  'new_order': '/staff/new-order',
  'order_saved': '/staff/order-saved/3b7e9f14ee',
  'product_new': '/staff/product/new',
  'product_edit': '/staff/product/gpt/edit',
  'customers': '/staff/customers',
  'customer': '/staff/customer/c2',
  'users': '/staff/users',
  'managers': '/staff/managers',
  'manager_new': '/staff/manager/new',
  'manager': '/staff/manager/m1',
  'manager_edit': '/staff/manager/m1/edit',
  'subscribers': '/staff/subscribers',
  'newsletter': '/staff/newsletter',
};

const managerOnly = <String, String>{'catalogue': '/staff/catalogue'};

Future<(ProviderContainer, GoRouter)> _pump(WidgetTester tester, AppUser me, String path, {bool dark = false}) async {
  tester.view.physicalSize = const Size(360, 800) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'onboarded': true, 'notifAsked': true});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs), ...staffOverrides(me)]);
  addTearDown(container.dispose);
  await container.read(sessionProvider.future);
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
  router.go(path);
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return (container, router);
}

Future<void> _finish(WidgetTester tester, GoRouter router) async {
  await tester.pump(const Duration(seconds: 2));
  router.go('/msg/offline');
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUpAll(loadTestFonts);

  for (final (role, me, routes) in [
    ('admin', fakeAdmin, {...both, ...adminOnly}),
    ('manager', fakeManager, {...both, ...managerOnly}),
  ]) {
    for (final dark in [false, true]) {
      for (final e in routes.entries) {
        testWidgets('$role ${e.key} ${dark ? 'dark' : 'light'}', (tester) async {
          final (_, router) = await _pump(tester, me, e.value, dark: dark);
          expect(tester.takeException(), isNull);
          if (autoUpdateGoldenFiles) {
            await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/staff_${role}_${e.key}_${dark ? 'dark' : 'light'}.png'));
          }
          await _finish(tester, router);
        });
      }
    }
  }

  testWidgets('manager is sent back from owner-only screens', (tester) async {
    for (final path in adminOnly.values) {
      final (_, router) = await _pump(tester, fakeManager, path);
      expect(router.routerDelegate.currentConfiguration.uri.path, '/staff', reason: path);
      await _finish(tester, router);
    }
  });

  testWidgets('customer cannot open staff screens', (tester) async {
    final (_, router) = await _pump(tester, fakeUser, '/staff/orders');
    expect(router.routerDelegate.currentConfiguration.uri.path, '/home');
    await _finish(tester, router);
  });

  testWidgets('manager dashboard shows no money figures and no + button', (tester) async {
    final (_, router) = await _pump(tester, fakeManager, '/staff');
    expect(find.text('Revenue'), findsNothing);
    expect(find.text('Profit'), findsNothing);
    expect(find.bySemanticsLabel('New manual order'), findsNothing);
    expect(find.text('Your queue'), findsOneWidget);
    await _finish(tester, router);
  });

  testWidgets('admin dashboard shows revenue and the + button', (tester) async {
    final (_, router) = await _pump(tester, fakeAdmin, '/staff');
    expect(find.text('Revenue'), findsOneWidget);
    expect(find.bySemanticsLabel('New manual order'), findsOneWidget);
    await _finish(tester, router);
  });

  testWidgets('order detail shows the single next step', (tester) async {
    for (final (path, label) in [('/staff/order/5e1f0b77cc', 'Start processing'), ('/staff/order/2a9c4d10dd', 'Complete & send details')]) {
      final (_, router) = await _pump(tester, fakeAdmin, path);
      expect(find.text(label), findsOneWidget, reason: path);
      await _finish(tester, router);
    }
    final (_, router) = await _pump(tester, fakeManager, '/staff/order/2a9c4d10dd');
    expect(find.text('Send details & complete'), findsOneWidget);
    expect(find.textContaining('Cost Rs.'), findsNothing);
    expect(find.text('Financial summary'), findsNothing);
    await _finish(tester, router);
  });

  test('pro-rata refund and staff status values', () {
    final now = DateTime.now();
    final o = Order.fromDoc({
      r'$id': 'abc12345',
      r'$createdAt': now.toIso8601String(),
      'status': 'completed',
      'amount': 3000,
      'items':
          '[{"id":"x","name":"X - 1 Month","price":3000,"qty":1,"startDate":"${now.subtract(const Duration(days: 10)).toUtc().toIso8601String()}","endDate":"${now.add(const Duration(days: 20)).toUtc().toIso8601String()}"}]',
    });
    expect(proRata(o), closeTo(2000, 100));
    expect(o.isPaid, isTrue);
    expect(monthsOf('1 Year'), 12);
    expect(monthsOf('3 Months'), 3);
  });
}
