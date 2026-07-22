import 'api.dart';

class PaymentsApi {
  static Future<Map<String, dynamic>> createOrder(String courseId, String type, {String? planId}) async {
    final res = await Api.post('/payments/create-order', {
      'courseId': courseId,
      'type': type,
      if (planId != null) 'planId': planId,
    });
    return asMap(res);
  }

  static Future<Map<String, dynamic>> verifyPayment({
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    final res = await Api.post('/payments/verify', {
      'razorpayOrderId': razorpayOrderId,
      'razorpayPaymentId': razorpayPaymentId,
      'razorpaySignature': razorpaySignature,
    });
    return asMap(res);
  }

  static Future<String> getStatus(String orderId) async {
    final res = await Api.get('/payments/$orderId/status');
    return asMap(res)['status']?.toString() ?? 'created';
  }

  static Future<List<dynamic>> getHistory() async {
    final res = await Api.get('/payments/history');
    return asList(asMap(res)['history']);
  }
}
