import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'navigation/transitions.dart';
import 'models/models.dart';
import 'pages/catalog_page.dart';
import 'pages/course_detail_page.dart';
import 'pages/landing_page.dart';
import 'pages/library_page.dart';
import 'pages/lecture_player_page.dart';
import 'pages/live_class_room.dart';
import 'pages/lecture_recordings_player.dart';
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
import 'pages/teacher/course_plans_page.dart';
import 'pages/teacher/course_subscriptions_page.dart';
import 'pages/teacher/add_edit_lecture_page.dart';
import 'pages/teacher/create_assignment_page.dart';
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
import 'widgets/navbar.dart';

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
    Api.onUnauthenticated = () {
      auth.clearUser();
      final currentLoc = _router.routerDelegate.currentConfiguration.uri.toString();
      _router.go('/login?redirect=${Uri.encodeComponent(currentLoc)}');
    };
  }

  @override
  Widget build(BuildContext context) {
    final themeCtrl = context.watch<ThemeController>();
    final auth = context.watch<AuthProvider>();

    // Keep the global dark flag in sync.
    if (themeCtrl.themeMode == ThemeMode.system) {
      final brightness = MediaQuery.platformBrightnessOf(context);
      themeCtrl.updateSystemBrightness(brightness);
    } else {
      ThemeController.isDarkGlobal = themeCtrl.themeMode == ThemeMode.dark;
    }

    if (auth.loading) {
      return MaterialApp(
        title: 'EduMeet',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeCtrl.themeMode,
        home: const Scaffold(
          body: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      );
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

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

GoRouter _buildRouter(AuthProvider auth) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: auth,
    routes: [
      GoRoute(
        path: '/',
        pageBuilder: (c, s) => fadeThroughPage(
          context: c,
          state: s,
          child: const LandingPage(),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppScaffold(
            navigationShell: navigationShell,
            body: navigationShell,
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                pageBuilder: (c, s) => fadeThroughPage(
                  context: c,
                  state: s,
                  child: const HomePage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/catalog',
                pageBuilder: (c, s) => fadeThroughPage(
                  context: c,
                  state: s,
                  child: const CatalogPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                pageBuilder: (c, s) => fadeThroughPage(
                  context: c,
                  state: s,
                  child: const LibraryPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/teach',
                pageBuilder: (c, s) => fadeThroughPage(
                  context: c,
                  state: s,
                  child: const TeacherDashboard(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/notifications',
                pageBuilder: (c, s) => fadeThroughPage(
                  context: c,
                  state: s,
                  child: const NotificationsPage(),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/login',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: const LoginPage(),
        ),
      ),
      GoRoute(
        path: '/signup',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: const SignupPage(),
        ),
      ),
      GoRoute(
        path: '/courses/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideRightPage(
          context: c,
          state: s,
          child: CourseDetailPage(courseId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/lectures/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideRightPage(
          context: c,
          state: s,
          child: LecturePlayerPage(lectureId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/live/:lectureId',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => liveClassroomTransitionPage(
          context: c,
          state: s,
          child: LiveClassRoom(lectureId: s.pathParameters['lectureId']!),
        ),
      ),
      GoRoute(
        path: '/recordings/play',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) {
          final videoUrl = s.uri.queryParameters['videoUrl'] ?? '';
          final title = s.uri.queryParameters['title'] ?? 'Lecture Recording';
          return slideRightPage(
            context: c,
            state: s,
            child: LectureRecordingsPlayer(videoUrl: videoUrl, title: title),
          );
        },
      ),
      GoRoute(
        path: '/profile',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: const ProfilePage(),
        ),
      ),
      GoRoute(
        path: '/teach/courses/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideRightPage(
          context: c,
          state: s,
          child: CourseEditorPage(courseId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/teach/courses/:courseId/lectures/new',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) {
          final extra = s.extra as Map<String, dynamic>?;
          return slideUpPage(
            context: c,
            state: s,
            child: AddEditLecturePage(
              courseId: s.pathParameters['courseId']!,
              lecture: extra?['lecture'],
              nextOrderIndex: extra?['nextOrderIndex'] ?? 0,
            ),
          );
        },
      ),
      GoRoute(
        path: '/teach/attendance',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: const AttendanceLogsPage(),
        ),
      ),
      GoRoute(
        path: '/teach/attendance/detail/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) {
          final extra = s.extra as Map<String, dynamic>?;
          return slideRightPage(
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
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: AssignmentsPage(
            initialCourseId: s.uri.queryParameters['courseId'],
          ),
        ),
      ),
      GoRoute(
        path: '/teacher/assignments/create',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: CreateAssignmentPage(
            courseId: s.uri.queryParameters['courseId'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/subscriptions',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: const SubscriptionsPage(),
        ),
      ),
      GoRoute(
        path: '/expired/:courseId',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: ExpiredSubscriptionPage(courseId: s.pathParameters['courseId']!),
        ),
      ),
      GoRoute(
        path: '/workspace',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: WorkspaceChannelsPage(
            initialCourseId: s.uri.queryParameters['courseId'],
            initialConversationId: s.uri.queryParameters['conversationId'],
          ),
        ),
      ),
      GoRoute(
        path: '/workspace/chat',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideRightPage(
          context: c,
          state: s,
          child: WorkspaceChannelsPage(
            initialCourseId: s.uri.queryParameters['courseId'],
            initialConversationId: s.uri.queryParameters['conversationId'],
            chatOnly: true,
          ),
        ),
      ),
      GoRoute(
        path: '/pay/:courseId',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: CoursePaymentPage(courseId: s.pathParameters['courseId']!),
        ),
      ),
      GoRoute(
        path: '/courses/:courseId/plans',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: CoursePlansPage(courseId: s.pathParameters['courseId']!),
        ),
      ),
      GoRoute(
        path: '/courses/:courseId/subscriptions',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (c, s) => slideUpPage(
          context: c,
          state: s,
          child: CourseSubscriptionsPage(courseId: s.pathParameters['courseId']!),
        ),
      ),
    ],
    errorBuilder: (c, s) => const NotFoundPage(),
    redirect: (context, state) {
      if (auth.loading) return null;

      final loggedIn = auth.isAuthenticated;
      final isTeacher = auth.user != null &&
          (auth.user!.role == Role.teacher || auth.user!.role == Role.admin);
      final path = state.uri.path;

      const publicPaths = ['/', '/landing', '/login', '/signup', '/catalog'];
      final isPublic = publicPaths.contains(path);

      if (!loggedIn && !isPublic) {
        final location = state.uri.toString();
        return '/login?redirect=${Uri.encodeComponent(location)}';
      }

      final needsTeacher = path.startsWith('/teach');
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
