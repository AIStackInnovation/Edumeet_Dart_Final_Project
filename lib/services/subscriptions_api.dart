import 'api.dart';

class SubscriptionsApi {
  static Future<List<dynamic>> getPlans(String courseId) async {
    final res = await Api.get('/courses/$courseId/plans');
    return asList(asMap(res)['plans']);
  }

  static Future<Map<String, dynamic>> updatePlans(
      String courseId, List<Map<String, dynamic>> plans) async {
    final res = await Api.patch('/courses/$courseId/plans', {
      'plans': plans,
    });
    return asMap(res);
  }

  static Future<List<dynamic>> getSubscribers(String courseId) async {
    final res = await Api.get('/courses/$courseId/subscribers');
    return asList(asMap(res)['enrollments']);
  }

  static Future<Map<String, dynamic>> getStats(String courseId) async {
    final res = await Api.get('/courses/$courseId/subscriptions/stats');
    return asMap(res);
  }
}
