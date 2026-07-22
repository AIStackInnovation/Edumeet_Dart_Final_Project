import '../models/models.dart';
import 'api.dart';

class UserApi {
  static Future<User> updateProfile({
    required String name,
    String? about,
    String? phone,
    DateTime? dateOfBirth,
    String? qualification,
    String? institution,
    String? avatarUrl,
  }) async {
    final res = asMap(await Api.patch('/users/me', {
      'name': name,
      if (about != null) 'about': about,
      if (phone != null) 'phone': phone,
      if (dateOfBirth != null) 'dateOfBirth': dateOfBirth.toIso8601String(),
      if (qualification != null) 'qualification': qualification,
      if (institution != null) 'institution': institution,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
    }));
    return User.fromJson(asMap(res['user']));
  }

  static Future<User> getMiniProfile(String userId) async {
    final res = asMap(await Api.get('/users/$userId/profile'));
    return User.fromJson(asMap(res['profile']));
  }

  static Future<User> getMyProfile() async {
    final res = asMap(await Api.get('/users/me'));
    return User.fromJson(asMap(res['user']));
  }

  static Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await Api.post('/auth/change-password', {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
  }
}
