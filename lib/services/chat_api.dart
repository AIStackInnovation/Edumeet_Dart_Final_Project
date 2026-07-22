import '../models/chat_models.dart';
import 'api.dart';

class ChatApi {
  /// Teacher: list all conversations for a course (with optional student name search)
  static Future<List<Conversation>> listConversations(String courseId,
      {String? search}) async {
    final q = search != null && search.isNotEmpty ? '?search=$search' : '';
    final res = await Api.get('/courses/$courseId/conversations$q');
    return asList(asMap(res)['conversations'])
        .map((j) => Conversation.fromJson(Map<String, dynamic>.from(j)))
        .toList();
  }

  /// Student: get or lazy-create own conversation with course teacher
  static Future<Conversation> getMyConversation(String courseId) async {
    final res = await Api.get('/courses/$courseId/conversations/me');
    return Conversation.fromJson(asMap(asMap(res)['conversation']));
  }

  /// Get messages paginated (page 1 = newest batch)
  static Future<Map<String, dynamic>> getMessages(String conversationId,
      {int page = 1}) async {
    final res =
        await Api.get('/conversations/$conversationId/messages?page=$page');
    final map = asMap(res);
    return {
      'messages': asList(map['messages'])
          .map((j) => ChatMessage.fromJson(Map<String, dynamic>.from(j)))
          .toList(),
      'hasMore': map['hasMore'] == true,
      'page': map['page'],
    };
  }

  /// Send a text message
  static Future<ChatMessage> sendTextMessage(
      String conversationId, String text, {String? replyToMessageId}) async {
    final res = await Api.post('/conversations/$conversationId/messages', {
      'text': text,
      if (replyToMessageId != null) 'replyToMessageId': replyToMessageId,
    });
    return ChatMessage.fromJson(asMap(asMap(res)['message']));
  }

  /// Send a message with attachment
  static Future<ChatMessage> sendAttachmentMessage(
    String conversationId, {
    String? text,
    required String attachmentUrl,
    required String attachmentType,
    required String attachmentName,
    String? replyToMessageId,
  }) async {
    final res = await Api.post('/conversations/$conversationId/messages', {
      if (text != null) 'text': text,
      'attachmentUrl': attachmentUrl,
      'attachmentType': attachmentType,
      'attachmentName': attachmentName,
      if (replyToMessageId != null) 'replyToMessageId': replyToMessageId,
    });
    return ChatMessage.fromJson(asMap(asMap(res)['message']));
  }

  /// Mark all messages in conversation as read
  static Future<void> markRead(String conversationId) async {
    await Api.post('/conversations/$conversationId/read', {});
  }

  /// Forward a message to other conversations
  static Future<void> forwardMessage(String messageId, List<String> targetConversationIds) async {
    await Api.post('/messages/$messageId/forward', {
      'targetConversationIds': targetConversationIds,
    });
  }

  /// Delete a message for everyone or for self
  static Future<void> deleteMessage(String messageId, {required String type}) async {
    await Api.post('/messages/$messageId/delete', {
      'type': type,
    });
  }
}
