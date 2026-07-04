import '../config.dart';
import '../models/attendance_models.dart';
import 'api.dart';

class AttendanceApi {
  static Future<AttendanceSession> getLectureAttendance(String lectureId) async {
    final res = await Api.get('/lectures/$lectureId/attendance');
    return AttendanceSession.fromJson(asMap(res));
  }

  static Future<List<CourseAttendanceSummary>> getCourseAttendanceSummary(String courseId) async {
    final res = await Api.get('/courses/$courseId/attendance/summary');
    return asList(asMap(res)['summaries']).map(CourseAttendanceSummary.fromJson).toList();
  }

  static String getExportUrl(String lectureId) {
    return '${AppConfig.apiBase}/lectures/$lectureId/attendance/export?token=${Api.token ?? ''}';
  }
}
