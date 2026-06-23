// Domain models ported from apps/web/src/services/types.ts

enum Role { student, teacher, admin }

Role roleFromString(String? v) {
  switch (v) {
    case 'TEACHER':
      return Role.teacher;
    case 'ADMIN':
      return Role.admin;
    default:
      return Role.student;
  }
}

String roleToString(Role r) {
  switch (r) {
    case Role.teacher:
      return 'TEACHER';
    case Role.admin:
      return 'ADMIN';
    case Role.student:
      return 'STUDENT';
  }
}

enum LectureType { recorded, live, stream, document }

LectureType lectureTypeFromString(String? v) {
  switch (v) {
    case 'LIVE':
      return LectureType.live;
    case 'STREAM':
      return LectureType.stream;
    case 'DOCUMENT':
      return LectureType.document;
    default:
      return LectureType.recorded;
  }
}

String lectureTypeToString(LectureType t) {
  switch (t) {
    case LectureType.live:
      return 'LIVE';
    case LectureType.stream:
      return 'STREAM';
    case LectureType.document:
      return 'DOCUMENT';
    case LectureType.recorded:
      return 'RECORDED';
  }
}

enum LectureStatus { scheduled, live, ended }

LectureStatus lectureStatusFromString(String? v) {
  switch (v) {
    case 'LIVE':
      return LectureStatus.live;
    case 'ENDED':
      return LectureStatus.ended;
    default:
      return LectureStatus.scheduled;
  }
}

String lectureStatusToString(LectureStatus s) {
  switch (s) {
    case LectureStatus.live:
      return 'LIVE';
    case LectureStatus.ended:
      return 'ENDED';
    case LectureStatus.scheduled:
      return 'SCHEDULED';
  }
}

class User {
  final String id;
  final String name;
  final String email;
  final Role role;
  final String? avatarColor;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarColor,
  });

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        role: roleFromString(j['role']?.toString()),
        avatarColor: j['avatarColor']?.toString(),
      );
}

class Teacher {
  final String id;
  final String name;
  final String? avatarColor;

  Teacher({required this.id, required this.name, this.avatarColor});

  factory Teacher.fromJson(Map<String, dynamic> j) => Teacher(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        avatarColor: j['avatarColor']?.toString(),
      );
}

class Lecture {
  final String id;
  final String courseId;
  final String title;
  final String? description;
  final LectureType type;
  final String? videoUrl;
  final String? documentUrl;
  final int? durationSec;
  final String? roomName;
  final DateTime? scheduledAt;
  final LectureStatus status;
  final int orderIndex;
  final bool isFreePreview;
  final DateTime? createdAt;
  final bool? locked;

  Lecture({
    required this.id,
    required this.courseId,
    required this.title,
    this.description,
    required this.type,
    this.videoUrl,
    this.documentUrl,
    this.durationSec,
    this.roomName,
    this.scheduledAt,
    required this.status,
    required this.orderIndex,
    required this.isFreePreview,
    this.createdAt,
    this.locked,
  });

  factory Lecture.fromJson(Map<String, dynamic> j) => Lecture(
        id: j['id']?.toString() ?? '',
        courseId: j['courseId']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        description: j['description']?.toString(),
        type: lectureTypeFromString(j['type']?.toString()),
        videoUrl: j['videoUrl']?.toString(),
        documentUrl: j['documentUrl']?.toString(),
        durationSec: (j['durationSec'] as num?)?.toInt(),
        roomName: j['roomName']?.toString(),
        scheduledAt: _parseDate(j['scheduledAt']),
        status: lectureStatusFromString(j['status']?.toString()),
        orderIndex: (j['orderIndex'] as num?)?.toInt() ?? 0,
        isFreePreview: j['isFreePreview'] == true,
        createdAt: _parseDate(j['createdAt']),
        locked: j['locked'] is bool ? j['locked'] as bool : null,
      );
}

class CourseCount {
  final int lectures;
  final int enrollments;
  CourseCount({required this.lectures, required this.enrollments});
  factory CourseCount.fromJson(Map<String, dynamic> j) => CourseCount(
        lectures: (j['lectures'] as num?)?.toInt() ?? 0,
        enrollments: (j['enrollments'] as num?)?.toInt() ?? 0,
      );
}

class CourseStudent {
  final String id;
  final String name;
  final String? avatarColor;
  final DateTime? purchasedAt;
  final double progressPct;

  CourseStudent({
    required this.id,
    required this.name,
    this.avatarColor,
    this.purchasedAt,
    required this.progressPct,
  });

  factory CourseStudent.fromJson(Map<String, dynamic> j) => CourseStudent(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        avatarColor: j['avatarColor']?.toString(),
        purchasedAt: _parseDate(j['purchasedAt']),
        progressPct: (j['progressPct'] as num?)?.toDouble() ?? 0,
      );
}

class Course {
  final String id;
  final String teacherId;
  final Teacher? teacher;
  final String title;
  final String? subtitle;
  final String? description;
  final String category;
  final String level;
  final String? thumbnailUrl;
  final int priceCents;
  final bool isPublished;
  final DateTime? createdAt;
  final List<Lecture> lectures;
  final CourseCount? count;
  final List<CourseStudent> students;

  Course({
    required this.id,
    required this.teacherId,
    this.teacher,
    required this.title,
    this.subtitle,
    this.description,
    required this.category,
    required this.level,
    this.thumbnailUrl,
    required this.priceCents,
    required this.isPublished,
    this.createdAt,
    this.lectures = const [],
    this.count,
    this.students = const [],
  });

  factory Course.fromJson(Map<String, dynamic> j) => Course(
        id: j['id']?.toString() ?? '',
        teacherId: j['teacherId']?.toString() ?? '',
        teacher: j['teacher'] is Map<String, dynamic>
            ? Teacher.fromJson(j['teacher'] as Map<String, dynamic>)
            : null,
        title: j['title']?.toString() ?? '',
        subtitle: j['subtitle']?.toString(),
        description: j['description']?.toString(),
        category: j['category']?.toString() ?? '',
        level: j['level']?.toString() ?? '',
        thumbnailUrl: j['thumbnailUrl']?.toString(),
        priceCents: (j['priceCents'] as num?)?.toInt() ?? 0,
        isPublished: j['isPublished'] == true,
        createdAt: _parseDate(j['createdAt']),
        lectures: (j['lectures'] as List?)
                ?.whereType<Map<String, dynamic>>()
                .map(Lecture.fromJson)
                .toList() ??
            const [],
        count: j['_count'] is Map<String, dynamic>
            ? CourseCount.fromJson(j['_count'] as Map<String, dynamic>)
            : null,
        students: (j['students'] as List?)
                ?.whereType<Map<String, dynamic>>()
                .map(CourseStudent.fromJson)
                .toList() ??
            const [],
      );
}

class Enrollment {
  final String id;
  final String courseId;
  final double progressPct;
  final DateTime? purchasedAt;
  final Course course;

  Enrollment({
    required this.id,
    required this.courseId,
    required this.progressPct,
    this.purchasedAt,
    required this.course,
  });

  factory Enrollment.fromJson(Map<String, dynamic> j) => Enrollment(
        id: j['id']?.toString() ?? '',
        courseId: j['courseId']?.toString() ?? '',
        progressPct: (j['progressPct'] as num?)?.toDouble() ?? 0,
        purchasedAt: _parseDate(j['purchasedAt']),
        course: Course.fromJson(
            (j['course'] as Map<String, dynamic>?) ?? const {}),
      );
}

class AppNotification {
  final String id;
  final String type;
  final String title;
  final String? body;
  final String? lectureId;
  final bool isRead;
  final DateTime? createdAt;

  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    this.body,
    this.lectureId,
    required this.isRead,
    this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id']?.toString() ?? '',
        type: j['type']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        body: j['body']?.toString(),
        lectureId: j['lectureId']?.toString(),
        isRead: j['isRead'] == true,
        createdAt: _parseDate(j['createdAt']),
      );
}

DateTime? _parseDate(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  return DateTime.tryParse(v.toString());
}
