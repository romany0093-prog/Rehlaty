import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/i18n.dart';
import 'core/theme.dart';
import 'data/app_state.dart';
import 'screens/account_screens.dart';
import 'screens/auth_screens.dart';
import 'screens/booking_screens.dart';
import 'screens/checkout_screen.dart';
import 'screens/home_screen.dart';
import 'screens/info_screens.dart';
import 'screens/request_screens.dart';
import 'screens/trip_screen.dart';
import 'screens/trips_screen.dart';

/// Same paths as the web app's hash routes (src/10-router.js), so links stored in
/// notifications ("#/me/booking/RH-…") open the right screen.
GoRouter buildRouter(AppState st) {
  const needsLogin = ['/me', '/plan', '/book'];
  return GoRouter(
    refreshListenable: st,
    redirect: (context, state) {
      final p = state.uri.path;
      if (!st.loggedIn && needsLogin.any((x) => p == x || p.startsWith('$x/'))) {
        return '/login?next=${Uri.encodeComponent(state.uri.toString())}';
      }
      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) => _Shell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
          GoRoute(path: '/trips', builder: (_, s) => TripsScreen(query: s.uri.queryParameters)),
          GoRoute(path: '/me', builder: (_, __) => const AccountScreen()),
          GoRoute(path: '/me/bookings', builder: (_, __) => const BookingsScreen()),
          GoRoute(path: '/me/notifications', builder: (_, __) => const NotificationsScreen()),
          GoRoute(path: '/compare', builder: (_, s) => CompareScreen(ids: s.uri.queryParameters['ids'])),
          GoRoute(path: '/offers', builder: (_, __) => const OffersScreen()),
        ],
      ),
      GoRoute(path: '/trip/:id', builder: (_, s) => TripScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/book/:id', builder: (_, s) => CheckoutScreen(tripId: s.pathParameters['id']!, depId: s.uri.queryParameters['dep'], n: int.tryParse(s.uri.queryParameters['n'] ?? ''), bookingId: s.uri.queryParameters['booking'])),
      GoRoute(path: '/me/booking/:ref', builder: (_, s) => BookingScreen(ref: s.pathParameters['ref']!, isNew: s.uri.queryParameters['new'] == '1')),
      GoRoute(path: '/me/payments', redirect: (_, __) => '/me/bookings'),
      GoRoute(path: '/me/cancellations', redirect: (_, __) => '/me/bookings'),
      GoRoute(path: '/me/favorites', builder: (_, __) => const FavoritesScreen()),
      GoRoute(path: '/me/reviews', builder: (_, __) => const MyReviewsScreen()),
      GoRoute(path: '/me/profile', builder: (_, __) => const ProfileScreen()),
      GoRoute(path: '/me/requests', builder: (_, __) => const MyRequestsScreen()),
      GoRoute(path: '/me/request/:id', builder: (_, s) => RequestScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/plan', builder: (_, __) => const PlanScreen()),
      GoRoute(path: '/login', builder: (_, s) => LoginScreen(next: s.uri.queryParameters['next'])),
      GoRoute(path: '/register', builder: (_, s) => RegisterScreen(next: s.uri.queryParameters['next'])),
      GoRoute(path: '/forgot', builder: (_, s) => ForgotScreen(initial: s.uri.queryParameters['u'])),
      GoRoute(path: '/company/:id', builder: (_, s) => CompanyScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/destinations', builder: (_, __) => const DestinationsScreen()),
      GoRoute(path: '/companies', builder: (_, __) => const CompaniesScreen()),
      GoRoute(path: '/page/:slug', builder: (_, s) => PageScreen(slug: s.pathParameters['slug']!)),
    ],
    errorBuilder: (context, state) => Scaffold(appBar: AppBar(), body: Center(child: Text(tr('الصفحة غير موجودة', 'Page not found')))),
  );
}

/// Opens a link saved by the server ("#/me/booking/RH-2512-1234") inside the app.
void openAppLink(BuildContext context, String link) {
  if (!link.startsWith('#/')) return;
  final path = link.substring(1);
  if (!RegExp(r'^/[A-Za-z0-9/_?=&.%,:-]{0,200}$').hasMatch(path)) return;
  context.push(path);
}

class _Shell extends StatelessWidget {
  final String location;
  final Widget child;
  const _Shell({required this.location, required this.child});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final items = st.loggedIn
        ? [
            ('/', Icons.home_outlined, Icons.home, tr('الرئيسية', 'Home'), 0),
            ('/trips', Icons.search, Icons.search, tr('الرحلات', 'Trips'), 0),
            ('/me/bookings', Icons.confirmation_number_outlined, Icons.confirmation_number, tr('رحلاتي', 'My trips'), 0),
            ('/me/notifications', Icons.notifications_none, Icons.notifications, tr('الإشعارات', 'Alerts'), st.unread),
            ('/me', Icons.person_outline, Icons.person, tr('حسابي', 'Account'), 0),
          ]
        : [
            ('/', Icons.home_outlined, Icons.home, tr('الرئيسية', 'Home'), 0),
            ('/trips', Icons.search, Icons.search, tr('الرحلات', 'Trips'), 0),
            ('/offers', Icons.local_offer_outlined, Icons.local_offer, tr('العروض', 'Offers'), 0),
            ('/compare', Icons.compare_arrows, Icons.compare_arrows, tr('قارن', 'Compare'), st.compare.length),
            ('/login', Icons.person_outline, Icons.person, tr('دخول', 'Log in'), 0),
          ];
    var sel = items.indexWhere((x) => x.$1 == location);
    if (sel < 0) sel = 0;
    if (st.notice != null) {
      final msg = st.notice!;
      st.notice = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: C.bad)));
    }
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: sel,
        height: 64,
        onDestinationSelected: (k) {
          if (items[k].$1 == '/login') {
            context.push('/login');
          } else {
            context.go(items[k].$1);
          }
        },
        destinations: [
          for (final x in items)
            NavigationDestination(
              icon: Badge(isLabelVisible: x.$5 > 0, label: Text('${x.$5}'), child: Icon(x.$2)),
              selectedIcon: Badge(isLabelVisible: x.$5 > 0, label: Text('${x.$5}'), child: Icon(x.$3, color: C.navy)),
              label: x.$4,
            ),
        ],
      ),
    );
  }
}
