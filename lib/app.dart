import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_text_styles.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/platform_file.dart';
import 'core/widgets/seporsi_logo.dart';
import 'data/repositories/backup_repository.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/pin_lock_screen.dart';
import 'features/cms/bundling_page.dart';
import 'features/cms/cms_shell.dart';
import 'features/cms/discounts_page.dart';
import 'features/cms/expenses_page.dart';
import 'features/cms/menu_page.dart';
import 'features/cms/reports_page.dart';
import 'features/cms/settings_page.dart';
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
          GoRoute(
            path: '/cms/settings',
            builder: (context, state) => const SettingsPage(),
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
    final brandAsync = ref.watch(brandSettingsProvider);
    final brand = brandAsync.value ?? const BrandSettings();
    final appTitle = '${brand.storeName} - ${brand.storeTagline}';

    if (brandAsync.hasValue) {
      updateBrowserBranding(
        title: appTitle,
        logoDataUrl: brand.logoPath,
      );
    }

    return MaterialApp.router(
      title: appTitle,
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
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final size = mq.size;
        final isPortrait = size.height > size.width;
        if (isPortrait) {
          return const _LandscapeRequiredGuard();
        }

        // Adaptive landscape viewport scaling for compact 8"–9" tablets
        // (e.g. Realme Pad Mini: 1340x800px @ 1.5x DPR = 893x533dp) so the full
        // split-view POS & CMS UI never looks zoomed-in while preserving exact aspect ratio.
        const double targetMinWidth = 1180;
        const double targetMinHeight = 700;
        final double widthScale = size.width / targetMinWidth;
        final double heightScale = size.height / targetMinHeight;
        final double scale = (widthScale < heightScale ? widthScale : heightScale)
            .clamp(0.68, 1.0);

        final currentTextScale = mq.textScaler.scale(1.0);
        final clampedTextScaler =
            TextScaler.linear(currentTextScale.clamp(0.85, 1.05));

        if (scale >= 0.999) {
          return MediaQuery(
            data: mq.copyWith(textScaler: clampedTextScaler),
            child: child ?? const SizedBox.shrink(),
          );
        }

        final logicalSize = Size(size.width / scale, size.height / scale);
        EdgeInsets scaleInsets(EdgeInsets e) => EdgeInsets.fromLTRB(
              e.left / scale,
              e.top / scale,
              e.right / scale,
              e.bottom / scale,
            );

        return FittedBox(
          fit: BoxFit.fill,
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: logicalSize.width,
            height: logicalSize.height,
            child: MediaQuery(
              data: mq.copyWith(
                size: logicalSize,
                padding: scaleInsets(mq.padding),
                viewPadding: scaleInsets(mq.viewPadding),
                viewInsets: scaleInsets(mq.viewInsets),
                textScaler: clampedTextScaler,
              ),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
    );
  }
}

class _LandscapeRequiredGuard extends ConsumerWidget {
  const _LandscapeRequiredGuard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = ref.watch(brandSettingsProvider).value ?? const BrandSettings();
    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SeporsiLogo(large: true),
                const SizedBox(height: 20),
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.brandAccentSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.screen_rotation_rounded,
                    size: 28,
                    color: AppColors.brandAccent,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Putar Perangkat ke Mode Landscape',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.h2,
                ),
                const SizedBox(height: 8),
                Text(
                  'Aplikasi ${brand.storeName} hanya dapat digunakan dalam orientasi mendatar (landscape).',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
