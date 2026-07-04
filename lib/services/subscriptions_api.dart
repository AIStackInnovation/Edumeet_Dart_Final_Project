import '../models/models.dart';
import 'api.dart';

class SubscriptionsApi {
  static Future<List<Enrollment>> getSubscribers(String courseId) async {
    final res = await Api.get('/courses/$courseId/subscribers');
    return asList(asMap(res)['enrollments']).map(Enrollment.fromJson).toList();
  }

  static Future<Map<String, dynamic>> getStats(String courseId) async {
    final res = await Api.get('/courses/$courseId/subscriptions/stats');
    return asMap(res);
  }
}
