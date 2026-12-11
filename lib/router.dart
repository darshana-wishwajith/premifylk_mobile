import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'features/account/account_screen.dart';
import 'features/account/notifications_screen.dart';
import 'features/account/order_detail_screen.dart';
import 'features/account/orders_screen.dart';
import 'features/account/settings_screen.dart';
import 'features/account/slip_screen.dart';
import 'features/account/subscriptions_screen.dart';
import 'features/auth/forgot_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/onboarding_screen.dart';
import 'features/auth/otp_screen.dart';
import 'features/auth/signup_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/auth/verify_screen.dart';
import 'features/buy/cart_screen.dart';
import 'features/buy/checkout_screen.dart';
import 'features/buy/placed_screen.dart';
import 'features/help/chat_screens.dart';
import 'features/help/info_screens.dart';
import 'features/help/support_screens.dart';
import 'features/shell.dart';
import 'features/shop/browse_screens.dart';
import 'features/shop/home_screen.dart';
import 'features/shop/product_screens.dart';
import 'features/shop/search_screen.dart';
import 'features/shop/shop_screen.dart';
import 'data/models.dart';
import 'features/staff/catalog_screens.dart';
import 'features/staff/dashboard_screen.dart';
import 'features/staff/engage_screens.dart';
import 'features/staff/manual_order.dart';
import 'features/staff/more_screens.dart';
import 'features/staff/order_actions.dart';
import 'features/staff/orders_screens.dart';
import 'features/staff/people_screens.dart';
import 'features/staff/product_form.dart';
import 'features/staff/staff_shell.dart';
import 'features/staff/staff_state.dart';
import 'state/app_state.dart';
import 'features/system/message_screen.dart';

final rootKey = GlobalKey<NavigatorState>();

CustomTransitionPage<void> _rise(GoRouterState s, Widget child) => CustomTransitionPage(
  key: s.pageKey,
  child: child,
  transitionDuration: const Duration(milliseconds: 250),
  reverseTransitionDuration: const Duration(milliseconds: 200),
  transitionsBuilder: (_, a, _, child) {
    final c = CurvedAnimation(parent: a, curve: const Cubic(.2, 0, 0, 1));
    return FadeTransition(
      opacity: c,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, .02), end: Offset.zero).animate(c),
        child: child,
      ),
    );
  },
);

final _adminOnly = <String>{};

GoRoute _r(String path, Widget Function(GoRouterState) b, {List<RouteBase> routes = const [], bool admin = false}) {
  if (admin) _adminOnly.add(path);
  return GoRoute(path: path, parentNavigatorKey: rootKey, pageBuilder: (_, s) => _rise(s, b(s)), routes: routes);
}

/// The Products tab for the owner, Inventory for managers.
class _CatalogTab extends ConsumerWidget {
  const _CatalogTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(isAdminProvider) ? const StaffProductsScreen() : const InventoryScreen(asTab: true);
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/splash',
    // Staff screens need a staff session; owner-only screens need the admin label.
    // (Appwrite enforces the same rules on the server.)
    redirect: (_, state) {
      final path = state.uri.path;
      if (!path.startsWith('/staff')) return null;
      final u = ref.read(userProvider);
      if (u == null) return '/login';
      if (u.role == UserRole.customer) return '/home';
      final route = state.fullPath ?? path;
      if (u.role != UserRole.admin && _adminOnly.contains(route)) return '/staff';
      return null;
    },
    routes: [
      _r('/splash', (_) => const SplashScreen()),
      _r('/onboarding', (_) => const OnboardingScreen()),
      _r('/login', (s) => LoginScreen(next: s.uri.queryParameters['next'])),
      _r('/otp', (s) => OtpScreen(email: s.uri.queryParameters['email'] ?? '', next: s.uri.queryParameters['next'])),
      _r('/signup', (s) => SignupScreen(next: s.uri.queryParameters['next'])),
      _r('/forgot', (_) => const ForgotScreen()),
      // Appwrite email verification link: /verify?userId=…&secret=…
      _r('/verify', (s) => VerifyScreen(userId: s.uri.queryParameters['userId'], secret: s.uri.queryParameters['secret'])),
      _r('/msg/:kind', (s) => MessageScreen(kind: s.pathParameters['kind']!)),
      // ---------------------------------------------------------------- Staff (Admin + Manager)
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => StaffShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/staff', builder: (_, _) => const StaffDashboard())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/staff/orders', builder: (_, _) => const StaffOrdersScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/staff/p', builder: (_, _) => const _CatalogTab())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/staff/chat', builder: (_, _) => const StaffChatInbox())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/staff/more', builder: (_, _) => const StaffMoreScreen())],
          ),
        ],
      ),
      _r('/staff/notifications', (_) => const StaffNotificationsScreen()),
      _r('/staff/range', (_) => const DateRangeScreen()),
      _r(
        '/staff/order/:id',
        (s) => StaffOrderDetail(id: s.pathParameters['id']!),
        routes: [
          _r('slip', (s) => SlipCheckScreen(orderId: s.pathParameters['id']!)),
          _r('history', (s) => OrderHistoryScreen(id: s.pathParameters['id']!)),
        ],
      ),
      _r('/staff/new-order', (_) => const ManualOrderScreen(), admin: true),
      _r('/staff/order-saved/:id', (s) => OrderSavedScreen(id: s.pathParameters['id']!), admin: true),
      _r('/staff/product/new', (_) => const ProductFormScreen(), admin: true),
      _r('/staff/product/:id/edit', (s) => ProductFormScreen(id: s.pathParameters['id']), admin: true),
      _r('/staff/inventory', (s) => InventoryScreen(restockId: s.uri.queryParameters['restock'])),
      _r('/staff/catalogue', (_) => const CatalogueRoute()),
      _r('/staff/customers', (_) => const CustomersScreen(), admin: true),
      _r('/staff/customer/:id', (s) => CustomerDetailScreen(id: s.pathParameters['id']!), admin: true),
      _r('/staff/users', (_) => const UsersScreen(), admin: true),
      _r('/staff/managers', (_) => const ManagersScreen(), admin: true),
      _r('/staff/manager/new', (_) => const ManagerFormScreen(), admin: true),
      _r('/staff/manager/:id', (s) => ManagerDetailScreen(id: s.pathParameters['id']!), admin: true),
      _r('/staff/manager/:id/edit', (s) => ManagerFormScreen(id: s.pathParameters['id']), admin: true),
      _r('/staff/support', (_) => const SupportDeskScreen()),
      _r('/staff/ticket/:id', (s) => StaffTicketScreen(id: s.pathParameters['id']!)),
      _r('/staff/subscribers', (_) => const SubscribersScreen(), admin: true),
      _r('/staff/newsletter', (_) => const NewsletterScreen(), admin: true),
      _r('/staff/chat/:userId', (s) => StaffChatThread(userId: s.pathParameters['userId']!)),
      _r('/staff/settings', (_) => const StaffSettingsScreen()),
      _r('/staff/set-password', (_) => const SetPasswordScreen()),
      // Manager invite link from the owner's email (MG-05).
      _r('/manager/verify', (s) => ManagerVerifyScreen(email: s.uri.queryParameters['email'], token: s.uri.queryParameters['token'])),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/home', builder: (_, s) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/shop',
                builder: (_, s) => ShopScreen(category: s.uri.queryParameters['cat']),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/cart', builder: (_, _) => const CartScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/orders', builder: (_, _) => const OrdersScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/account', builder: (_, _) => const AccountScreen())],
          ),
        ],
      ),
      _r('/search', (s) => SearchScreen(initial: s.uri.queryParameters['q'] ?? '')),
      _r('/categories', (_) => const CategoriesScreen()),
      _r('/category/:name', (s) => CategoryScreen(name: s.pathParameters['name']!)),
      _r('/deals', (_) => const DealsScreen()),
      _r(
        '/product/:id',
        (s) => ProductScreen(id: s.pathParameters['id']!),
        routes: [
          _r('reviews', (s) => ReviewsScreen(id: s.pathParameters['id']!)),
          _r('viewer', (s) => ImageViewerScreen(id: s.pathParameters['id']!, start: int.tryParse(s.uri.queryParameters['i'] ?? '') ?? 0)),
        ],
      ),
      _r('/wishlist', (_) => const WishlistScreen()),
      _r('/request', (s) => RequestScreen(initial: s.uri.queryParameters['q'] ?? '')),
      _r('/checkout', (_) => const CheckoutScreen()),
      _r('/placed/:id', (s) => PlacedScreen(orderId: s.pathParameters['id']!)),
      _r(
        '/order/:id',
        (s) => OrderDetailScreen(id: s.pathParameters['id']!),
        routes: [_r('slip', (s) => SlipScreen(orderId: s.pathParameters['id']!))],
      ),
      _r('/subscriptions', (_) => const SubscriptionsScreen()),
      _r('/notifications', (_) => const NotificationsScreen()),
      _r('/settings', (_) => const SettingsScreen()),
      _r('/support', (_) => const SupportScreen()),
      _r('/ticket/:id', (s) => TicketScreen(id: s.pathParameters['id']!)),
      _r('/chats', (_) => const ChatListScreen()),
      _r('/chat', (_) => const ChatThreadScreen()),
      _r('/help', (_) => const HelpScreen()),
      _r('/about', (_) => const AboutScreen()),
      _r('/contact', (_) => const ContactScreen()),
      _r('/legal', (s) => LegalScreen(doc: s.uri.queryParameters['doc'] ?? 'returns')),
    ],
    errorPageBuilder: (_, s) => _rise(s, const MessageScreen(kind: 'notfound')),
  );
});
