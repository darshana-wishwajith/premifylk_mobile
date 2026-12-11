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
import 'features/staff/staff_home.dart';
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

GoRoute _r(String path, Widget Function(GoRouterState) b, {List<RouteBase> routes = const []}) =>
    GoRoute(path: path, parentNavigatorKey: rootKey, pageBuilder: (_, s) => _rise(s, b(s)), routes: routes);

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/splash',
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
      _r('/staff', (_) => const StaffHome()),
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
