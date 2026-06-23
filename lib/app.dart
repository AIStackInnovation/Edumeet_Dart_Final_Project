import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'models/models.dart';
import 'pages/catalog_page.dart';
import 'pages/course_detail_page.dart';
import 'pages/landing_page.dart';
import 'pages/library_page.dart';
import 'pages/lecture_player_page.dart';
import 'pages/live_class_room.dart';
import 'pages/login_page.dart';
import 'pages/not_found_page.dart';
import 'pages/notifications_page.dart';
import 'pages/signup_page.dart';
import 'pages/teacher/course_editor_page.dart';
import 'pages/teacher/teacher_dashboard.dart';
import 'services/auth_provider.dart';
import 'theme/app_theme.dart';
import 'widgets/toast.dart';

class EduMeetApp extends StatelessWidget {
  const EduMeetApp({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final router = _buildRouter(auth);
    return MaterialApp.router(
      title: 'EduMeet',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
      builder: (context, child) => ToastHost(child: child ?? const SizedBox()),
    );
  }
}

GoRouter _buildRouter(AuthProvider auth) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: auth,
    routes: [
      GoRoute(path: '/', builder: (c, s) => const LandingPage()),
      GoRoute(path: '/login', builder: (c, s) => const LoginPage()),
      GoRoute(path: '/signup', builder: (c, s) => const SignupPage()),
      GoRoute(path: '/catalog', builder: (c, s) => const CatalogPage()),
      GoRoute(
        path: '/courses/:id',
        builder: (c, s) => CourseDetailPage(courseId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/library', builder: (c, s) => const LibraryPage()),
      GoRoute(
        path: '/lectures/:id',
        builder: (c, s) =>
            LecturePlayerPage(lectureId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/live/:lectureId',
        builder: (c, s) =>
            LiveClassRoom(lectureId: s.pathParameters['lectureId']!),
      ),
      GoRoute(
          path: '/notifications', builder: (c, s) => const NotificationsPage()),
      GoRoute(path: '/teach', builder: (c, s) => const TeacherDashboard()),
      GoRoute(
        path: '/teach/courses/:id',
        builder: (c, s) => CourseEditorPage(courseId: s.pathParameters['id']!),
      ),
    ],
    errorBuilder: (c, s) => const NotFoundPage(),
    redirect: (context, state) {
      final loggedIn = auth.isAuthenticated;
      final isTeacher = auth.user != null &&
          (auth.user!.role == Role.teacher || auth.user!.role == Role.admin);
      final path = state.uri.path;

      const authRoutes = ['/library', '/notifications', '/lectures', '/live'];
      final needsAuth = authRoutes.any((r) => path.startsWith(r));
      final needsTeacher = path.startsWith('/teach');

      if ((needsAuth || needsTeacher) && !loggedIn) {
        return '/login?from=${Uri.encodeComponent(path)}';
      }
      if (needsTeacher && !isTeacher) {
        return '/catalog';
      }
      if ((path == '/login' || path == '/signup') && loggedIn) {
        return '/catalog';
      }
      return null;
    },
  );
}
