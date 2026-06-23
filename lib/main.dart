import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'services/api.dart';
import 'services/auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.init();
  final auth = AuthProvider();
  await auth.bootstrap();
  runApp(
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: const EduMeetApp(),
    ),
  );
}
