import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'services/api.dart';
import 'services/auth_provider.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.init();

  final auth = AuthProvider();
  await auth.bootstrap();

  final themeController = ThemeController();
  await themeController.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<ThemeController>.value(value: themeController),
      ],
      child: const EduMeetApp(),
    ),
  );
}
