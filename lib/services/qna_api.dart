import '../models/qna_models.dart';
import 'api.dart';

class QnaApi {
  static Future<List<DoubtThread>> list(String courseId) async {
    final res = await Api.get('/courses/$courseId/doubts');
    return asList(asMap(res)['doubts']).map(DoubtThread.fromJson).toList();
  }

  static Future<DoubtThread> create(String courseId, String text, String? imageUrl) async {
    final res = await Api.post('/courses/$courseId/doubts', {
      'text': text,
      if (imageUrl != null) 'imageUrl': imageUrl,
    });
    return DoubtThread.fromJson(asMap(asMap(res)['doubt']));
  }

  static Future<DoubtThread> getDetail(String id) async {
    final res = await Api.get('/doubts/$id');
    return DoubtThread.fromJson(asMap(asMap(res)['doubt']));
  }

  static Future<DoubtReply> reply(String doubtId, String text, List<String> mentions) async {
    final res = await Api.post('/doubts/$doubtId/replies', {
      'text': text,
      'mentions': mentions,
    });
    return DoubtReply.fromJson(asMap(asMap(res)['reply']));
  }

  static Future<DoubtThread> resolve(String doubtId, bool resolved) async {
    final res = await Api.patch('/doubts/$doubtId/resolve', {
      'resolved': resolved,
    });
    return DoubtThread.fromJson(asMap(asMap(res)['doubt']));
  }

  static Future<List<dynamic>> getRoster(String courseId) async {
    final res = await Api.get('/courses/$courseId/roster');
    return asList(asMap(res)['roster']);
  }
}
