import 'api.dart';

class DashboardApi {
  static Future<Map<String, dynamic>> getTeacherDashboard() async {
    final res = await Api.get('/users/teacher/dashboard');
    return asMap(res);
  }

  static Future<Map<String, dynamic>> getStudentWeeklyProgress() async {
    final res = await Api.get('/users/student/weekly-progress');
    return asMap(res);
  }
}
