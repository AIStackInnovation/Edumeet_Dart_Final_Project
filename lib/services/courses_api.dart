import 'package:intl/intl.dart';

import '../models/models.dart';
import 'api.dart';

/// formatPrice() ported from services: 0 → 'Free', else INR with no decimals.
String formatPrice(int cents) {
  if (cents == 0) return 'Free';
  final rupees = cents / 100.0;
  final fmt = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '\u20B9',
    decimalDigits: 0,
  );
  return fmt.format(rupees);
}

class CourseDetail {
  final Course course;
  final bool isEnrolled;
  /// Date the current user purchased this course (null if not enrolled).
  final DateTime? purchasedAt;
  final String? enrollmentStatus;
  final DateTime? expiresAt;
  CourseDetail({
    required this.course,
    required this.isEnrolled,
    this.purchasedAt,
    this.enrollmentStatus,
    this.expiresAt,
  });
}

class LectureAccess {
  final bool allowed;
  final bool isHost;
  final Lecture lecture;
  final int watchedSeconds;
  LectureAccess({
    required this.allowed,
    required this.isHost,
    required this.lecture,
    required this.watchedSeconds,
  });
}

class CloudinarySignature {
  final String signature;
  final String cloudName;
  final String apiKey;
  final int timestamp;
  CloudinarySignature({
    required this.signature,
    required this.cloudName,
    required this.apiKey,
    required this.timestamp,
  });
}

class CoursesApi {
  static Future<List<Course>> list({String? category, String? search}) async {
    final params = <String, String>{};
    if (category != null && category.isNotEmpty && category != 'All') {
      params['category'] = category;
    }
    if (search != null && search.isNotEmpty) params['search'] = search;
    final qs = params.isEmpty
        ? ''
        : '?${params.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
    final res = await Api.get('/courses$qs');
    return asList(asMap(res)['courses']).map(Course.fromJson).toList();
  }

  static Future<CourseDetail> get(String id) async {
    final res = asMap(await Api.get('/courses/$id'));
    DateTime? purchasedAt;
    final pAt = res['purchasedAt'];
    if (pAt != null) purchasedAt = DateTime.tryParse(pAt.toString());
    DateTime? expiresAt;
    final eAt = res['expiresAt'];
    if (eAt != null) expiresAt = DateTime.tryParse(eAt.toString());
    return CourseDetail(
      course: Course.fromJson(asMap(res['course'])),
      isEnrolled: res['isEnrolled'] == true,
      purchasedAt: purchasedAt,
      enrollmentStatus: res['enrollmentStatus']?.toString(),
      expiresAt: expiresAt,
    );
  }

  static Future<List<Course>> mineTeaching() async {
    final res = await Api.get('/courses/mine/teaching');
    return asList(asMap(res)['courses']).map(Course.fromJson).toList();
  }

  static Future<List<dynamic>> mineStudents() async {
    final res = await Api.get('/courses/mine/students');
    return asList(asMap(res)['students']);
  }

  static Future<Course> create(Map<String, dynamic> body) async {
    final res = await Api.post('/courses', body);
    final map = asMap(res);
    return Course.fromJson(asMap(map['course'] ?? map));
  }

  static Future<Course> update(String id, Map<String, dynamic> body) async {
    final res = await Api.patch('/courses/$id', body);
    return Course.fromJson(asMap(res));
  }

  static Future<void> delete(String id) => Api.delete('/courses/$id');

  static Future<Lecture> addLecture(
      String courseId, Map<String, dynamic> body) async {
    final res = asMap(await Api.post('/courses/$courseId/lectures', body));
    // Server returns { lecture: { ... } }
    final lectureMap = res.containsKey('lecture') ? asMap(res['lecture']) : res;
    return Lecture.fromJson(lectureMap);
  }

  static Future<Map<String, dynamic>> getTeacherOverview() async {
    final res = await Api.get('/users/teacher/overview');
    return asMap(res);
  }

  static Future<List<dynamic>> getTeacherStudents() async {
    final res = await Api.get('/users/teacher/students');
    return asList(asMap(res)['students']);
  }
}

class LecturesApi {
  static Future<Lecture> update(String id, Map<String, dynamic> body) async {
    final res = await Api.patch('/lectures/$id', body);
    return Lecture.fromJson(asMap(res));
  }

  static Future<void> delete(String id) => Api.delete('/lectures/$id');

  static Future<Lecture> goLive(String id) async {
    final res = asMap(await Api.post('/lectures/$id/go-live'));
    final lectureMap = res.containsKey('lecture') ? asMap(res['lecture']) : res;
    return Lecture.fromJson(lectureMap);
  }

  static Future<void> end(String id) => Api.post('/lectures/$id/end');

  static Future<LectureAccess> access(String id) async {
    final res = asMap(await Api.get('/lectures/$id/access'));
    return LectureAccess(
      allowed: res['allowed'] == true,
      isHost: res['isHost'] == true,
      lecture: Lecture.fromJson(asMap(res['lecture'])),
      watchedSeconds: int.tryParse(res['watchedSeconds']?.toString() ?? '') ?? 0,
    );
  }

  static Future<void> reportProgress(String id, int watchedSeconds, int durationSeconds) =>
      Api.post('/lectures/$id/progress', {
        'watchedSeconds': watchedSeconds,
        'durationSeconds': durationSeconds,
      });
}

class EnrollmentsApi {
  static Future<List<Enrollment>> library() async {
    final res = asMap(await Api.get('/enrollments/library'));
    return asList(res['enrollments']).map(Enrollment.fromJson).toList();
  }
}

class NotificationsResult {
  final List<AppNotification> notifications;
  final int unread;
  NotificationsResult({required this.notifications, required this.unread});
}

class NotificationsApi {
  static Future<NotificationsResult> list() async {
    final res = asMap(await Api.get('/notifications'));
    return NotificationsResult(
      notifications:
          asList(res['notifications']).map(AppNotification.fromJson).toList(),
      unread: int.tryParse(res['unread']?.toString() ?? '') ?? 0,
    );
  }

  static Future<void> markRead(String id) =>
      Api.post('/notifications/$id/read');

  static Future<void> markAllRead() => Api.post('/notifications/read-all');

  static Future<void> clear() => Api.delete('/notifications');
}

class CloudinaryApi {
  static Future<CloudinarySignature> signature() async {
    final res = asMap(await Api.get('/cloudinary/signature'));
    return CloudinarySignature(
      signature: res['signature']?.toString() ?? '',
      cloudName: res['cloudName']?.toString() ?? '',
      apiKey: res['apiKey']?.toString() ?? '',
      timestamp: int.tryParse(res['timestamp']?.toString() ?? '') ?? 0,
    );
  }
}
