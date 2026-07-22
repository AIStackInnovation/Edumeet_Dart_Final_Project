import '../models/chat_models.dart';
import 'api.dart';

class RecordingsApi {
  /// Save recording metadata after Cloudinary upload
  static Future<Map<String, dynamic>> saveRecording({
    required String lectureId,
    required String cloudinaryUrl,
    int? durationSec,
    double? fileSizeMb,
  }) async {
    final res = await Api.post('/lectures/$lectureId/recordings', {
      'cloudinaryUrl': cloudinaryUrl,
      if (durationSec != null) 'durationSec': durationSec,
      if (fileSizeMb != null) 'fileSizeMb': fileSizeMb,
    });
    return asMap(res);
  }

  /// List recordings for a course
  static Future<List<Map<String, dynamic>>> listRecordings(
      String courseId) async {
    final res = await Api.get('/courses/$courseId/recordings');
    return asList(asMap(res)['recordings'])
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  /// List recordings for a lecture
  static Future<List<Map<String, dynamic>>> listLectureRecordings(
      String lectureId) async {
    final res = await Api.get('/lectures/$lectureId/recordings');
    return asList(asMap(res)['recordings'])
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  /// Delete a recording (host only)
  static Future<void> deleteRecording(String recordingId) async {
    await Api.delete('/recordings/$recordingId');
  }
}
