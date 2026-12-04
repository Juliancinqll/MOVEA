import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'pages/admin_course_page.dart';
import 'pages/admin_page.dart';
import 'pages/auth_page.dart';
import 'pages/cart_page.dart';
import 'pages/catalog_page.dart';
import 'pages/course_detail_page.dart';
import 'pages/home_page.dart';
import 'pages/learn_page.dart';
import 'pages/my_courses_page.dart';
import 'pages/profile_page.dart';
import 'pages/shop_page.dart';
import 'pages/subscription_page.dart';
import 'state/auth_controller.dart';
import 'widgets/site_shell.dart';

/// Rutas equivalentes a `parseRoute` de src/lib/router.tsx.
/// En web se usa la URL con hash (`/#/catalog`), igual que el proyecto React.
GoRouter buildRouter(AuthController auth) {
  const protectedPrefixes = ['/my-courses', '/learn', '/profile', '/admin'];

  Page<void> page(GoRouterState state, Widget child, {LocalKey? key}) =>
      NoTransitionPage<void>(key: key ?? state.pageKey, child: child);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: auth,
    redirect: (context, state) {
      final path = state.uri.path;
      final needsAuth = protectedPrefixes.any(path.startsWith);
      if (needsAuth && !auth.loading && !auth.isLoggedIn) return '/auth';
      if (path.startsWith('/admin') && auth.profile != null && !auth.isAdmin) return '/';
      return null;
    },
    // Cualquier ruta desconocida vuelve al inicio (como el router web).
    onException: (context, state, router) => router.go('/'),
    routes: [
      ShellRoute(
        builder: (context, state, child) => SiteShell(location: state.uri.toString(), child: child),
        routes: [
          GoRoute(path: '/', pageBuilder: (c, s) => page(s, const HomePage())),
          GoRoute(
            path: '/catalog',
            pageBuilder: (c, s) => page(s, CatalogPage(initialQuery: s.uri.queryParameters['q'] ?? '')),
          ),
          GoRoute(
            path: '/course/:id',
            pageBuilder: (c, s) => page(s, CourseDetailPage(courseId: s.pathParameters['id']!)),
          ),
          GoRoute(path: '/auth', pageBuilder: (c, s) => page(s, const AuthPage())),
          GoRoute(path: '/shop', pageBuilder: (c, s) => page(s, const ShopPage())),
          GoRoute(
            path: '/shop/:id',
            pageBuilder: (c, s) => page(s, ProductDetailPage(productId: s.pathParameters['id']!)),
          ),
          GoRoute(path: '/subscription', pageBuilder: (c, s) => page(s, const SubscriptionPage())),
          GoRoute(path: '/cart', pageBuilder: (c, s) => page(s, const CartPage())),
          GoRoute(path: '/my-courses', pageBuilder: (c, s) => page(s, const MyCoursesPage())),
          // Rutas hermanas con la misma key: al cambiar de lección se conserva
          // el estado de LearnPage (no se recarga todo el curso).
          GoRoute(
            path: '/learn/:courseId',
            pageBuilder: (c, s) => page(
              s,
              LearnPage(courseId: s.pathParameters['courseId']!),
              key: const ValueKey('learn'),
            ),
          ),
          GoRoute(
            path: '/learn/:courseId/:lessonId',
            pageBuilder: (c, s) => page(
              s,
              LearnPage(courseId: s.pathParameters['courseId']!, lessonId: s.pathParameters['lessonId']),
              key: const ValueKey('learn'),
            ),
          ),
          GoRoute(path: '/profile', pageBuilder: (c, s) => page(s, const ProfilePage())),
          GoRoute(path: '/admin', pageBuilder: (c, s) => page(s, const AdminPage())),
          GoRoute(
            path: '/admin/course/:id',
            pageBuilder: (c, s) => page(s, AdminCoursePage(courseId: s.pathParameters['id']!)),
          ),
        ],
      ),
    ],
  );
}
