import 'dart:typed_data';

import 'package:dio/dio.dart' as dio;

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

  /// Downloads the attendance CSV using the authenticated Dio client
  /// and returns the raw bytes. Throws [ApiError] on 4xx/5xx.
  static Future<Uint8List> downloadAttendanceCSV({
    required String courseId,
    String? lectureId,
    String? from,
    String? to,
  }) async {
    final dioClient = dio.Dio(
      dio.BaseOptions(
        baseUrl: AppConfig.apiBase,
        headers: {
          'Authorization': 'Bearer ${Api.token ?? ''}',
          'ngrok-skip-browser-warning': 'true',
        },
        responseType: dio.ResponseType.bytes,
      ),
    );

    final queryParams = {
      'courseId': courseId,
      if (lectureId != null) 'lectureId': lectureId,
      if (from != null) 'from': from,
      if (to != null) 'to': to,
    };

    final response = await dioClient.get<List<int>>(
      '/attendance/export',
      queryParameters: queryParams,
    );

    if (response.statusCode != null && response.statusCode! >= 400) {
      throw ApiError('Export failed (${response.statusCode})', response.statusCode!);
    }

    return Uint8List.fromList(response.data ?? []);
  }
}
