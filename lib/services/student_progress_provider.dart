import 'package:flutter/material.dart';
import '../models/models.dart';
import 'auth_provider.dart';
import 'courses_api.dart';
import 'socket_service.dart';

class StudentProgressProvider extends ChangeNotifier {
  List<Enrollment> _enrollments = [];
  bool _loading = false;
  bool _disposed = false;

  List<Enrollment> get enrollments => _enrollments;
  bool get loading => _loading;

  double get averageProgress {
    if (_enrollments.isEmpty) return 0.0;
    final total = _enrollments.fold<double>(0.0, (sum, e) => sum + e.progressPct);
    return total / _enrollments.length;
  }

  StudentProgressProvider() {
    _initSocket();
  }

  void _initSocket() {
    try {
      getSocket().on('progress:updated', (data) {
        if (data is Map) {
          final courseId = data['courseId']?.toString();
          final progressPercent = double.tryParse(data['progressPercent']?.toString() ?? '') ?? 0.0;
          final completed = data['completed'] == true;

          if (courseId != null) {
            bool patched = false;
            for (int i = 0; i < _enrollments.length; i++) {
              if (_enrollments[i].courseId == courseId) {
                final old = _enrollments[i];
                _enrollments[i] = Enrollment(
                  id: old.id,
                  courseId: old.courseId,
                  progressPct: progressPercent,
                  purchasedAt: old.purchasedAt,
                  course: old.course,
                  startAt: old.startAt,
                  expiresAt: old.expiresAt,
                  status: old.status,
                  renewCount: old.renewCount,
                  lastPaymentAmount: old.lastPaymentAmount,
                  student: old.student,
                  planId: old.planId,
                  plan: old.plan,
                  completedLectures: old.completedLectures,
                  totalLectures: old.totalLectures,
                  lastWatchedLectureId: old.lastWatchedLectureId,
                  completed: completed,
                );
                patched = true;
                break;
              }
            }
            if (patched) {
              notifyListeners();
            }
          }
        }
      });
      getSocket().on('enrollment:changed', (data) {
        fetchProgress();
      });
    } catch (e) {
      debugPrint('[StudentProgressProvider] Socket listener setup error: $e');
    }
  }

  String? _lastUserId;

  void updateAuth(AuthProvider authProvider) {
    final userId = authProvider.user?.id;
    if (authProvider.isAuthenticated) {
      if (_lastUserId != userId) {
        _lastUserId = userId;
        Future.microtask(() => fetchProgress());
      }
    } else {
      if (_lastUserId != null) {
        _lastUserId = null;
        _enrollments = [];
        Future.microtask(() => notifyListeners());
      }
    }
  }

  Future<void> fetchProgress() async {
    _loading = true;
    Future.microtask(() => notifyListeners());
    try {
      _enrollments = await EnrollmentsApi.library();
    } catch (e) {
      debugPrint('[StudentProgressProvider] Failed to fetch library: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    try {
      getSocket().off('progress:updated');
    } catch (_) {}
    super.dispose();
  }
}
