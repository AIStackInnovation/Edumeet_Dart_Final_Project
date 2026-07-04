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
import 'pages/profile_page.dart';
import 'pages/home_page.dart';
import 'pages/assignments_page.dart';
import 'pages/subscriptions_page.dart';
import 'pages/workspace_channels_page.dart';
import 'pages/teacher/attendance_logs_page.dart';
import 'pages/teacher/course_editor_page.dart';
import 'pages/teacher/session_attendance_detail_page.dart';
import 'pages/teacher/teacher_dashboard.dart';
import 'pages/course_payment_page.dart';
import 'pages/expired_subscription_page.dart';
import 'services/api.dart';
import 'services/auth_provider.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'theme/motion.dart';
import 'widgets/toast.dart';

class EduMeetApp extends StatefulWidget {
  const EduMeetApp({super.key});

  @override
  State<EduMeetApp> createState() => _EduMeetAppState();
}

class _EduMeetAppState extends State<EduMeetApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    // Build the router ONCE. Theme changes must never recreate it,
    // otherwise GoRouter resets to initialLocation (= /home) on every toggle.
    final auth = context.read<AuthProvider>();
    _router = _buildRouter(auth);
    Api.onSubscriptionExpired = (courseId) {
      _router.go('/expired/$courseId');
    };
  }

  @override
  Widget build(BuildContext context) {
    final themeCtrl = context.watch<ThemeController>();

    // Keep the global dark flag in sync without rebuilding the router.
    if (themeCtrl.themeMode == ThemeMode.system) {
      final brightness = MediaQuery.platformBrightnessOf(context);
      themeCtrl.updateSystemBrightness(brightness);
    } else {
      ThemeController.isDarkGlobal = themeCtrl.themeMode == ThemeMode.dark;
    }

    return MaterialApp.router(
      title: 'EduMeet',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeCtrl.themeMode,
      routerConfig: _router,
      builder: (context, child) => ToastHost(child: child ?? const SizedBox()),
    );
  }
}

/// Smooth fade+slide transition for all page navigations.
/// Uses Motion constants — do NOT inline magic numbers here.
CustomTransitionPage<T> _fadeSlide<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: Motion.base,
    reverseTransitionDuration: Motion.fast,
    transitionsBuilder: Motion.fadeSlideTransition,
  );
}

GoRouter _buildRouter(AuthProvider auth) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: auth,
    routes: [
      GoRoute(
        path: '/',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const LandingPage(),
        ),
      ),
      GoRoute(
        path: '/home',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const HomePage(),
        ),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const LoginPage(),
        ),
      ),
      GoRoute(
        path: '/signup',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const SignupPage(),
        ),
      ),
      GoRoute(
        path: '/catalog',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const CatalogPage(),
        ),
      ),
      GoRoute(
        path: '/courses/:id',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: CourseDetailPage(courseId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/library',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const LibraryPage(),
        ),
      ),
      GoRoute(
        path: '/lectures/:id',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: LecturePlayerPage(lectureId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/live/:lectureId',
        // Live room: no transition (direct replace)
        builder: (c, s) =>
            LiveClassRoom(lectureId: s.pathParameters['lectureId']!),
      ),
      GoRoute(
        path: '/notifications',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const NotificationsPage(),
        ),
      ),
      GoRoute(
        path: '/profile',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const ProfilePage(),
        ),
      ),
      GoRoute(
        path: '/teach',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const TeacherDashboard(),
        ),
      ),
      GoRoute(
        path: '/teach/courses/:id',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: CourseEditorPage(courseId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/teach/attendance',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const AttendanceLogsPage(),
        ),
      ),
      GoRoute(
        path: '/teach/attendance/detail/:id',
        pageBuilder: (c, s) {
          final extra = s.extra as Map<String, dynamic>?;
          return _fadeSlide(
            context: c,
            state: s,
            child: SessionAttendanceDetailPage(
              sessionId: s.pathParameters['id']!,
              sessionTitle: extra?['title'] ?? 'Session Detail',
              sessionDate: extra?['date'] ?? '',
            ),
          );
        },
      ),
      GoRoute(
        path: '/assignments',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: AssignmentsPage(
            initialCourseId: s.uri.queryParameters['courseId'],
          ),
        ),
      ),
      GoRoute(
        path: '/subscriptions',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const SubscriptionsPage(),
        ),
      ),
      GoRoute(
        path: '/expired/:courseId',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: ExpiredSubscriptionPage(courseId: s.pathParameters['courseId']!),
        ),
      ),
      GoRoute(
        path: '/workspace',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: const WorkspaceChannelsPage(),
        ),
      ),
      GoRoute(
        path: '/pay/:courseId',
        pageBuilder: (c, s) => _fadeSlide(
          context: c,
          state: s,
          child: CoursePaymentPage(courseId: s.pathParameters['courseId']!),
        ),
      ),
    ],
    errorBuilder: (c, s) => const NotFoundPage(),
    redirect: (context, state) {
      final loggedIn = auth.isAuthenticated;
      final isTeacher = auth.user != null &&
          (auth.user!.role == Role.teacher || auth.user!.role == Role.admin);
      final path = state.uri.path;

      const authRoutes = ['/home', '/library', '/notifications', '/lectures', '/live', '/profile', '/assignments', '/subscriptions', '/expired', '/workspace', '/pay'];
      final needsAuth = authRoutes.any((r) => path.startsWith(r));
      final needsTeacher = path.startsWith('/teach');

      if (!loggedIn && path != '/login' && path != '/signup') {
        return '/login';
      }
      if (needsTeacher && !isTeacher) {
        return '/catalog';
      }
      if (path == '/' && loggedIn) {
        return '/home';
      }
      if ((path == '/login' || path == '/signup') && loggedIn) {
        return '/home';
      }
      return null;
    },
  );
}
