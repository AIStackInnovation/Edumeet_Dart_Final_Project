import 'models.dart';

class AttendanceCycle {
  final String joined;
  final String? left;
  final String label;

  AttendanceCycle({
    required this.joined,
    this.left,
    required this.label,
  });

  factory AttendanceCycle.fromJson(Map<String, dynamic> json) {
    return AttendanceCycle(
      joined: json['joined']?.toString() ?? '',
      left: json['left']?.toString(),
      label: json['label']?.toString() ?? '',
    );
  }
}

class AttendanceRecord {
  final User student;
  final String status;
  final String firstIn;
  final String lastOut;
  final int timesLeft;
  final int totalTimeMins;
  final int attendancePct;
  final List<AttendanceCycle> cycles;

  AttendanceRecord({
    required this.student,
    required this.status,
    required this.firstIn,
    required this.lastOut,
    required this.timesLeft,
    required this.totalTimeMins,
    required this.attendancePct,
    required this.cycles,
  });

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      student: User.fromJson(json['student'] ?? {}),
      status: json['status']?.toString() ?? 'Absent',
      firstIn: json['firstIn']?.toString() ?? 'N/A',
      lastOut: json['lastOut']?.toString() ?? 'N/A',
      timesLeft: int.tryParse(json['timesLeft']?.toString() ?? '') ?? 0,
      totalTimeMins: int.tryParse(json['totalTimeMins']?.toString() ?? '') ?? 0,
      attendancePct: int.tryParse(json['attendancePct']?.toString() ?? '') ?? 0,
      cycles: (json['cycles'] as List?)
          ?.map((c) => AttendanceCycle.fromJson(c))
          .toList() ?? [],
    );
  }
}

class AttendanceSession {
  final String courseId;
  final int sessionDurationSec;
  final int presentCount;
  final int partialCount;
  final int absentCount;
  final int enrolledCount;
  final int avgAttendanceRate;
  final List<AttendanceRecord> roster;

  AttendanceSession({
    required this.courseId,
    required this.sessionDurationSec,
    required this.presentCount,
    required this.partialCount,
    required this.absentCount,
    required this.enrolledCount,
    required this.avgAttendanceRate,
    required this.roster,
  });

  factory AttendanceSession.fromJson(Map<String, dynamic> json) {
    return AttendanceSession(
      courseId: json['courseId']?.toString() ?? '',
      sessionDurationSec: int.tryParse(json['sessionDurationSec']?.toString() ?? '') ?? 0,
      presentCount: int.tryParse(json['presentCount']?.toString() ?? '') ?? 0,
      partialCount: int.tryParse(json['partialCount']?.toString() ?? '') ?? 0,
      absentCount: int.tryParse(json['absentCount']?.toString() ?? '') ?? 0,
      enrolledCount: int.tryParse(json['enrolledCount']?.toString() ?? '') ?? 0,
      avgAttendanceRate: int.tryParse(json['avgAttendanceRate']?.toString() ?? '') ?? 0,
      roster: (json['roster'] as List?)
          ?.map((r) => AttendanceRecord.fromJson(r))
          .toList() ?? [],
    );
  }
}

class CourseAttendanceSummary {
  final String id;
  final String name;
  final String avatarColor;
  final int attendancePct;

  CourseAttendanceSummary({
    required this.id,
    required this.name,
    required this.avatarColor,
    required this.attendancePct,
  });

  factory CourseAttendanceSummary.fromJson(Map<String, dynamic> json) {
    return CourseAttendanceSummary(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      avatarColor: json['avatarColor']?.toString() ?? '',
      attendancePct: int.tryParse(json['attendancePct']?.toString() ?? '') ?? 0,
    );
  }
}
