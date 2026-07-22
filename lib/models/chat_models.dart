// Chat data models for direct 1-to-1 conversations between students and teachers.

class ChatUser {
  final String id;
  final String name;
  final String avatarColor;
  final String? avatarUrl;

  ChatUser({required this.id, required this.name, required this.avatarColor, this.avatarUrl});

  factory ChatUser.fromJson(Map<String, dynamic> json) => ChatUser(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        avatarColor: json['avatarColor']?.toString() ?? '#6366f1',
        avatarUrl: json['avatarUrl']?.toString(),
      );
}

class ChatMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final ChatUser? sender;
  final String? text;
  final String? attachmentUrl;
  final String? attachmentType; // 'image' | 'pdf' | 'file'
  final String? attachmentName;
  final DateTime createdAt;
  final DateTime? readAt;

  final String? replyToMessageId;
  final ChatMessage? replyToMessage;
  final String? forwardedFromMessageId;
  final bool deletedForEveryone;
  final List<String> deletedFor;

  ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    this.sender,
    this.text,
    this.attachmentUrl,
    this.attachmentType,
    this.attachmentName,
    required this.createdAt,
    this.readAt,
    this.replyToMessageId,
    this.replyToMessage,
    this.forwardedFromMessageId,
    this.deletedForEveryone = false,
    this.deletedFor = const [],
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id']?.toString() ?? '',
        conversationId: json['conversationId']?.toString() ?? '',
        senderId: json['senderId']?.toString() ?? '',
        sender: json['sender'] != null
            ? ChatUser.fromJson(Map<String, dynamic>.from(json['sender']))
            : null,
        text: json['text']?.toString(),
        attachmentUrl: json['attachmentUrl']?.toString(),
        attachmentType: json['attachmentType']?.toString(),
        attachmentName: json['attachmentName']?.toString(),
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
            DateTime.now(),
        readAt: json['readAt'] != null
            ? DateTime.tryParse(json['readAt'].toString())
            : null,
        replyToMessageId: json['replyToMessageId']?.toString(),
        replyToMessage: json['replyToMessage'] != null
            ? ChatMessage.fromJson(Map<String, dynamic>.from(json['replyToMessage']))
            : null,
        forwardedFromMessageId: json['forwardedFromMessageId']?.toString(),
        deletedForEveryone: json['deletedForEveryone'] == true,
        deletedFor: (json['deletedFor'] as List?)?.map((d) => d.toString()).toList() ?? [],
      );
}

class Conversation {
  final String id;
  final String courseId;
  final String studentId;
  final String teacherId;
  final ChatUser? student;
  final ChatUser? teacher;
  final DateTime lastMessageAt;
  final int studentUnread;
  final int teacherUnread;
  final ChatMessage? lastMessage; // populated from messages[0] in list view

  Conversation({
    required this.id,
    required this.courseId,
    required this.studentId,
    required this.teacherId,
    this.student,
    this.teacher,
    required this.lastMessageAt,
    this.studentUnread = 0,
    this.teacherUnread = 0,
    this.lastMessage,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    final msgs = json['messages'] as List?;
    return Conversation(
      id: json['id']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? '',
      studentId: json['studentId']?.toString() ?? '',
      teacherId: json['teacherId']?.toString() ?? '',
      student: json['student'] != null
          ? ChatUser.fromJson(Map<String, dynamic>.from(json['student']))
          : null,
      teacher: json['teacher'] != null
          ? ChatUser.fromJson(Map<String, dynamic>.from(json['teacher']))
          : null,
      lastMessageAt:
          DateTime.tryParse(json['lastMessageAt']?.toString() ?? '') ??
              DateTime.now(),
      studentUnread: int.tryParse(json['studentUnread']?.toString() ?? '') ?? 0,
      teacherUnread: int.tryParse(json['teacherUnread']?.toString() ?? '') ?? 0,
      lastMessage: (msgs != null && msgs.isNotEmpty)
          ? ChatMessage.fromJson(Map<String, dynamic>.from(msgs.first))
          : null,
    );
  }
}
