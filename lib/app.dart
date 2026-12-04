import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/pin_lock_screen.dart';
import 'features/cms/bundling_page.dart';
import 'features/cms/cms_shell.dart';
import 'features/cms/discounts_page.dart';
import 'features/cms/expenses_page.dart';
import 'features/cms/menu_page.dart';
import 'features/cms/reports_page.dart';
import 'features/cms/users_page.dart';
import 'features/pos/pos_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final _routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen<AuthState>(authControllerProvider, (_, _) {
    refreshNotifier.refresh();
  });
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/lock',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (!auth.isAuthenticated) {
        return loc == '/lock' ? null : '/lock';
      }

      if (loc == '/lock' || loc == '/') {
        return '/pos';
      }

      // Role guard: Staff is strictly blocked from all /cms routes
      if (loc.startsWith('/cms') && !(auth.session?.isAdmin ?? false)) {
        return '/pos';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/lock',
        builder: (context, state) => const PinLockScreen(),
      ),
      GoRoute(
        path: '/pos',
        builder: (context, state) => const PosScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => CmsShell(
          currentLocation: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/cms/menu',
            builder: (context, state) => const MenuPage(),
          ),
          GoRoute(
            path: '/cms/bundling',
            builder: (context, state) => const BundlingPage(),
          ),
          GoRoute(
            path: '/cms/discounts',
            builder: (context, state) => const DiscountsPage(),
          ),
          GoRoute(
            path: '/cms/expenses',
            builder: (context, state) => const ExpensesPage(),
          ),
          GoRoute(
            path: '/cms/reports',
            builder: (context, state) => const ReportsPage(),
          ),
          GoRoute(
            path: '/cms/users',
            builder: (context, state) => const UsersPage(),
          ),
        ],
      ),
    ],
  );
});

class SeporsiApp extends ConsumerWidget {
  const SeporsiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(_routerProvider);
    return MaterialApp.router(
      title: 'Kafe Seporsi — Mini POS & CMS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      routerConfig: router,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [
        Locale('id', 'ID'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
