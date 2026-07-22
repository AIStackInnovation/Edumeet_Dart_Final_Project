import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'services/api.dart';
import 'services/auth_provider.dart';
import 'services/notifications_provider.dart';
import 'services/student_progress_provider.dart';
import 'services/sound_service.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.init();
  // Load sound preferences
  await SoundService.loadPrefs();


  final auth = AuthProvider();
  await auth.bootstrap();

  final themeController = ThemeController();
  await themeController.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<ThemeController>.value(value: themeController),
        ChangeNotifierProxyProvider<AuthProvider, NotificationsProvider>(
          create: (context) => NotificationsProvider(),
          update: (context, authProvider, notificationsProvider) {
            notificationsProvider ??= NotificationsProvider();
            notificationsProvider.updateAuth(authProvider);
            return notificationsProvider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, StudentProgressProvider>(
          create: (context) => StudentProgressProvider(),
          update: (context, authProvider, studentProgressProvider) {
            studentProgressProvider ??= StudentProgressProvider();
            studentProgressProvider.updateAuth(authProvider);
            return studentProgressProvider;
          },
        ),
      ],
      child: const EduMeetApp(),
    ),
  );
}
