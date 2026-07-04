import 'dart:typed_data';

enum DoubtStatus { open, answered, resolved, pending, urgent }

String doubtStatusLabel(DoubtStatus s) {
  switch (s) {
    case DoubtStatus.open:     return 'Open';
    case DoubtStatus.answered: return 'Answered';
    case DoubtStatus.resolved: return 'Resolved';
    case DoubtStatus.pending:  return 'Pending';
    case DoubtStatus.urgent:   return 'Urgent';
  }
}

class DoubtReply {
  final String id;
  final String doubtId;
  final String authorName;
  final String? authorAvatar;
  final bool isTeacher;
  final String content;
  final DateTime createdAt;
  bool isCorrectAnswer;
  final bool isPrivate;
  final String? targetStudentName; // for private mentions
  final String? attachmentName;
  final String? attachmentUrl;
  final List<String> reactions;

  DoubtReply({
    required this.id,
    required this.doubtId,
    required this.authorName,
    this.authorAvatar,
    required this.isTeacher,
    required this.content,
    required this.createdAt,
    this.isCorrectAnswer = false,
    this.isPrivate = false,
    this.targetStudentName,
    this.attachmentName,
    this.attachmentUrl,
    this.reactions = const [],
  });

  factory DoubtReply.fromJson(Map<String, dynamic> json) {
    return DoubtReply(
      id: json['id']?.toString() ?? '',
      doubtId: json['doubtId']?.toString() ?? '',
      authorName: json['author']?['name']?.toString() ?? json['authorName']?.toString() ?? '',
      authorAvatar: json['author']?['avatarColor']?.toString(),
      isTeacher: json['author']?['role'] == 'TEACHER' || json['isTeacher'] == true,
      content: json['text']?.toString() ?? json['content']?.toString() ?? '',
      createdAt: DateTime.parse(json['createdAt']?.toString() ?? DateTime.now().toIso8601String()),
      isCorrectAnswer: json['isCorrectAnswer'] == true,
      isPrivate: json['isPrivate'] == true,
      targetStudentName: json['targetStudentName']?.toString(),
      attachmentName: json['attachmentName']?.toString(),
      attachmentUrl: json['attachmentUrl']?.toString(),
    );
  }
}

class DoubtThread {
  final String id;
  final String courseId;
  final String title;
  final String description;
  final String authorName;
  final String? authorAvatar;
  DoubtStatus status;
  final DateTime createdAt;
  bool isPinned;
  final List<String> tags;
  final List<DoubtReply> replies;
  final String? attachmentName;
  final String? attachmentUrl;

  DoubtThread({
    required this.id,
    required this.courseId,
    required this.title,
    required this.description,
    required this.authorName,
    this.authorAvatar,
    required this.status,
    required this.createdAt,
    this.isPinned = false,
    this.tags = const [],
    this.replies = const [],
    this.attachmentName,
    this.attachmentUrl,
  });

  factory DoubtThread.fromJson(Map<String, dynamic> json) {
    DoubtStatus parsedStatus = DoubtStatus.open;
    final statStr = json['status']?.toString().toLowerCase();
    if (statStr == 'resolved') {
      parsedStatus = DoubtStatus.resolved;
    } else if (statStr == 'answered') {
      parsedStatus = DoubtStatus.answered;
    }

    final tagsList = (json['tags'] as List?)?.map((t) => t.toString()).toList() ?? [];

    return DoubtThread(
      id: json['id']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? '',
      title: json['text']?.toString() ?? json['title']?.toString() ?? '',
      description: json['text']?.toString() ?? json['description']?.toString() ?? '',
      authorName: json['student']?['name']?.toString() ?? json['authorName']?.toString() ?? '',
      authorAvatar: json['student']?['avatarColor']?.toString(),
      status: parsedStatus,
      createdAt: DateTime.parse(json['createdAt']?.toString() ?? DateTime.now().toIso8601String()),
      isPinned: json['isPinned'] == true,
      tags: tagsList.isEmpty ? (json['imageUrl'] != null ? ['Image'] : []) : tagsList,
      replies: (json['replies'] as List?)?.map((r) => DoubtReply.fromJson(r)).toList() ?? [],
      attachmentName: json['imageUrl'] != null ? 'attached_image.png' : null,
      attachmentUrl: json['imageUrl']?.toString(),
    );
  }
}

class QnaAnnouncement {
  final String id;
  final String courseId;
  final String title;
  final String content;
  final DateTime createdAt;
  final bool isPinned;

  QnaAnnouncement({
    required this.id,
    required this.courseId,
    required this.title,
    required this.content,
    required this.createdAt,
    this.isPinned = true,
  });
}
