import 'models.dart';

class Assignment {
  final String id;
  final String courseId;
  final String teacherId;
  final String title;
  final String instructions;
  final String? attachmentUrl;
  final String? attachmentName;
  final DateTime deadline;
  final int maxMarks;
  final bool allowLate;
  final DateTime createdAt;
  final int enrolledCount;
  final int submittedCount;
  final List<Submission> submissions;

  Assignment({
    required this.id,
    required this.courseId,
    required this.teacherId,
    required this.title,
    required this.instructions,
    this.attachmentUrl,
    this.attachmentName,
    required this.deadline,
    required this.maxMarks,
    required this.allowLate,
    required this.createdAt,
    this.enrolledCount = 0,
    this.submittedCount = 0,
    this.submissions = const [],
  });

  factory Assignment.fromJson(Map<String, dynamic> json) {
    return Assignment(
      id: json['id']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? '',
      teacherId: json['teacherId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      instructions: json['instructions']?.toString() ?? '',
      attachmentUrl: json['attachmentUrl']?.toString(),
      attachmentName: json['attachmentName']?.toString(),
      deadline: DateTime.parse(json['deadline']?.toString() ?? DateTime.now().toIso8601String()),
      maxMarks: int.tryParse(json['maxMarks']?.toString() ?? '') ?? 100,
      allowLate: json['allowLate'] != false,
      createdAt: DateTime.parse(json['createdAt']?.toString() ?? DateTime.now().toIso8601String()),
      enrolledCount: int.tryParse(json['enrolledCount']?.toString() ?? '') ?? 0,
      submittedCount: int.tryParse(json['submittedCount']?.toString() ?? '') ?? 0,
      submissions: json['submission'] != null
          ? [Submission.fromJson(Map<String, dynamic>.from(json['submission']))]
          : (json['submissions'] as List?)
              ?.map((s) => Submission.fromJson(Map<String, dynamic>.from(s)))
              .toList() ??
          [],
    );
  }
}

class Submission {
  final String id;
  final String assignmentId;
  final String studentId;
  final String fileUrl;
  final String fileName;
  final DateTime submittedAt;
  final String status;
  final bool isLate;
  final int? grade;
  final String? feedback;
  final DateTime? gradedAt;
  final User? student;

  Submission({
    required this.id,
    required this.assignmentId,
    required this.studentId,
    required this.fileUrl,
    required this.fileName,
    required this.submittedAt,
    required this.status,
    this.isLate = false,
    this.grade,
    this.feedback,
    this.gradedAt,
    this.student,
  });

  factory Submission.fromJson(Map<String, dynamic> json) {
    return Submission(
      id: json['id']?.toString() ?? '',
      assignmentId: json['assignmentId']?.toString() ?? '',
      studentId: json['studentId']?.toString() ?? '',
      fileUrl: json['fileUrl']?.toString() ?? '',
      fileName: json['fileName']?.toString() ?? '',
      submittedAt: DateTime.parse(json['submittedAt']?.toString() ?? DateTime.now().toIso8601String()),
      status: json['status']?.toString() ?? 'submitted',
      isLate: json['isLate'] == true,
      grade: int.tryParse(json['grade']?.toString() ?? ''),
      feedback: json['feedback']?.toString(),
      gradedAt: json['gradedAt'] != null ? DateTime.tryParse(json['gradedAt'].toString()) : null,
      student: json['student'] != null ? User.fromJson(json['student']) : null,
    );
  }
}
