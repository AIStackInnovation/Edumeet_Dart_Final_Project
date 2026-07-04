import '../models/assignment_models.dart';
import 'api.dart';

class AssignmentsApi {
  static Future<List<Assignment>> list(String courseId) async {
    final res = await Api.get('/courses/$courseId/assignments');
    return asList(asMap(res)['assignments']).map(Assignment.fromJson).toList();
  }

  static Future<Assignment> create(String courseId, Map<String, dynamic> body) async {
    final res = await Api.post('/courses/$courseId/assignments', body);
    return Assignment.fromJson(asMap(asMap(res)['assignment']));
  }

  static Future<Assignment> update(String id, Map<String, dynamic> body) async {
    final res = await Api.patch('/assignments/$id', body);
    return Assignment.fromJson(asMap(asMap(res)['assignment']));
  }

  static Future<void> delete(String id) async {
    await Api.delete('/assignments/$id');
  }

  /// Returns map with keys: 'assignment' (Assignment) and 'roster' (List of Map with student and submission keys)
  /// or student: 'assignment' (Assignment) and 'submission' (Submission?).
  static Future<Map<String, dynamic>> getDetail(String id) async {
    final res = asMap(await Api.get('/assignments/$id'));
    final assignment = Assignment.fromJson(asMap(res['assignment']));
    
    if (res.containsKey('roster')) {
      final rosterList = asList(res['roster']).map((item) {
        return {
          'student': asMap(item['student']),
          'submission': item['submission'] != null ? Submission.fromJson(asMap(item['submission'])) : null,
        };
      }).toList();
      return {'assignment': assignment, 'roster': rosterList};
    } else {
      final sub = res['submission'] != null ? Submission.fromJson(asMap(res['submission'])) : null;
      return {'assignment': assignment, 'submission': sub};
    }
  }

  static Future<Submission> submit(String assignmentId, String fileUrl, String fileName) async {
    final res = await Api.post('/assignments/$assignmentId/submissions', {
      'fileUrl': fileUrl,
      'fileName': fileName,
    });
    return Submission.fromJson(asMap(asMap(res)['submission']));
  }

  static Future<Submission> grade(String submissionId, int grade, String feedback) async {
    final res = await Api.patch('/submissions/$submissionId/grade', {
      'grade': grade,
      'feedback': feedback,
    });
    return Submission.fromJson(asMap(asMap(res)['submission']));
  }
}
