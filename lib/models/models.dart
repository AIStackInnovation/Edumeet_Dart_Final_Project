// Domain models ported from apps/web/src/services/types.ts

enum Role { student, teacher, admin }

Role roleFromString(String? v) {
  switch (v) {
    case 'TEACHER':
      return Role.teacher;
    case 'ADMIN':
      return Role.admin;
    default:
      return Role.student;
  }
}

String roleToString(Role r) {
  switch (r) {
    case Role.teacher:
      return 'TEACHER';
    case Role.admin:
      return 'ADMIN';
    case Role.student:
      return 'STUDENT';
  }
}

// ── Subscription / Validity / Renewal enums ──────────────────────────────────

enum SubscriptionType { free, paid, subscription, lifetime }

SubscriptionType subscriptionTypeFromString(String? v) {
  switch (v) {
    case 'PAID':         return SubscriptionType.paid;
    case 'SUBSCRIPTION': return SubscriptionType.subscription;
    case 'LIFETIME':     return SubscriptionType.lifetime;
    default:             return SubscriptionType.free;
  }
}

String subscriptionTypeToString(SubscriptionType t) {
  switch (t) {
    case SubscriptionType.paid:         return 'PAID';
    case SubscriptionType.subscription: return 'SUBSCRIPTION';
    case SubscriptionType.lifetime:     return 'LIFETIME';
    case SubscriptionType.free:         return 'FREE';
  }
}

enum ValidityPeriod { oneMonth, threeMonths, sixMonths, twelveMonths, custom, lifetime }

ValidityPeriod validityPeriodFromString(String? v) {
  switch (v) {
    case '3M':       return ValidityPeriod.threeMonths;
    case '6M':       return ValidityPeriod.sixMonths;
    case '12M':      return ValidityPeriod.twelveMonths;
    case 'CUSTOM':   return ValidityPeriod.custom;
    case 'LIFETIME': return ValidityPeriod.lifetime;
    default:         return ValidityPeriod.oneMonth;
  }
}

String validityPeriodToString(ValidityPeriod p) {
  switch (p) {
    case ValidityPeriod.threeMonths:  return '3M';
    case ValidityPeriod.sixMonths:    return '6M';
    case ValidityPeriod.twelveMonths: return '12M';
    case ValidityPeriod.custom:       return 'CUSTOM';
    case ValidityPeriod.lifetime:     return 'LIFETIME';
    case ValidityPeriod.oneMonth:     return '1M';
  }
}

/// Returns validity in days for display/storage. Lifetime → null.
int? validityPeriodToDays(ValidityPeriod p, {int? customDays}) {
  switch (p) {
    case ValidityPeriod.oneMonth:     return 30;
    case ValidityPeriod.threeMonths:  return 90;
    case ValidityPeriod.sixMonths:    return 180;
    case ValidityPeriod.twelveMonths: return 365;
    case ValidityPeriod.custom:       return customDays;
    case ValidityPeriod.lifetime:     return null;
  }
}

String validityPeriodLabel(ValidityPeriod p) {
  switch (p) {
    case ValidityPeriod.oneMonth:     return '1 Month';
    case ValidityPeriod.threeMonths:  return '3 Months';
    case ValidityPeriod.sixMonths:    return '6 Months';
    case ValidityPeriod.twelveMonths: return '12 Months';
    case ValidityPeriod.custom:       return 'Custom';
    case ValidityPeriod.lifetime:     return 'Lifetime';
  }
}

enum RenewalPolicy { enabled, disabled, auto, manual }

RenewalPolicy renewalPolicyFromString(String? v) {
  switch (v) {
    case 'AUTO':     return RenewalPolicy.auto;
    case 'MANUAL':   return RenewalPolicy.manual;
    case 'DISABLED': return RenewalPolicy.disabled;
    default:         return RenewalPolicy.enabled;
  }
}

String renewalPolicyToString(RenewalPolicy r) {
  switch (r) {
    case RenewalPolicy.auto:     return 'AUTO';
    case RenewalPolicy.manual:   return 'MANUAL';
    case RenewalPolicy.disabled: return 'DISABLED';
    case RenewalPolicy.enabled:  return 'ENABLED';
  }
}

enum LectureType { recorded, live, stream, document }

LectureType lectureTypeFromString(String? v) {
  switch (v) {
    case 'LIVE':
      return LectureType.live;
    case 'STREAM':
      return LectureType.stream;
    case 'DOCUMENT':
      return LectureType.document;
    default:
      return LectureType.recorded;
  }
}

String lectureTypeToString(LectureType t) {
  switch (t) {
    case LectureType.live:
      return 'LIVE';
    case LectureType.stream:
      return 'STREAM';
    case LectureType.document:
      return 'DOCUMENT';
    case LectureType.recorded:
      return 'RECORDED';
  }
}

String lectureTypeToUiString(LectureType t) {
  switch (t) {
    case LectureType.live:
      return 'INTERACTIVE SESSION';
    case LectureType.stream:
      return 'LIVE STREAM';
    case LectureType.document:
      return 'DOCUMENT';
    case LectureType.recorded:
      return 'RECORDED VIDEOS';
  }
}

enum LectureStatus { scheduled, live, ended }

LectureStatus lectureStatusFromString(String? v) {
  switch (v) {
    case 'LIVE':
      return LectureStatus.live;
    case 'ENDED':
      return LectureStatus.ended;
    default:
      return LectureStatus.scheduled;
  }
}

String lectureStatusToString(LectureStatus s) {
  switch (s) {
    case LectureStatus.live:
      return 'LIVE';
    case LectureStatus.ended:
      return 'ENDED';
    case LectureStatus.scheduled:
      return 'SCHEDULED';
  }
}

class User {
  final String id;
  final String name;
  final String email;
  final Role role;
  final String? avatarColor;
  final String? avatarUrl;
  final String about;
  final String? phone;
  final DateTime? dateOfBirth;
  final String? qualification;
  final String? institution;
  final Map<String, dynamic>? stats;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarColor,
    this.avatarUrl,
    this.about = 'Hey there! I am using EduMeet.',
    this.phone,
    this.dateOfBirth,
    this.qualification,
    this.institution,
    this.stats,
  });

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        role: roleFromString(j['role']?.toString()),
        avatarColor: j['avatarColor']?.toString(),
        avatarUrl: j['avatarUrl']?.toString(),
        about: j['about']?.toString() ?? 'Hey there! I am using EduMeet.',
        phone: j['phone']?.toString(),
        dateOfBirth: j['dateOfBirth'] != null
            ? DateTime.tryParse(j['dateOfBirth'].toString())
            : null,
        qualification: j['qualification']?.toString(),
        institution: j['institution']?.toString(),
        stats: j['stats'] is Map ? Map<String, dynamic>.from(j['stats'] as Map) : null,
      );
}

class Teacher {
  final String id;
  final String name;
  final String? avatarColor;
  final String? avatarUrl;

  Teacher({required this.id, required this.name, this.avatarColor, this.avatarUrl});

  factory Teacher.fromJson(Map<String, dynamic> j) => Teacher(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        avatarColor: j['avatarColor']?.toString(),
        avatarUrl: j['avatarUrl']?.toString(),
      );
}

class Lecture {
  final String id;
  final String courseId;
  final String title;
  final String? description;
  final LectureType type;
  final String? videoUrl;
  final String? documentUrl;
  final int? durationSec;
  final String? roomName;
  final DateTime? scheduledAt;
  final LectureStatus status;
  final int orderIndex;
  final bool isFreePreview;
  final DateTime? createdAt;
  final bool? locked;
  final bool hasAttendance;
  final bool completed;

  Lecture({
    required this.id,
    required this.courseId,
    required this.title,
    this.description,
    required this.type,
    this.videoUrl,
    this.documentUrl,
    this.durationSec,
    this.roomName,
    this.scheduledAt,
    required this.status,
    required this.orderIndex,
    required this.isFreePreview,
    this.createdAt,
    this.locked,
    this.hasAttendance = false,
    this.completed = false,
  });

  factory Lecture.fromJson(Map<String, dynamic> j) => Lecture(
        id: j['id']?.toString() ?? '',
        courseId: j['courseId']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        description: j['description']?.toString(),
        type: lectureTypeFromString(j['type']?.toString()),
        videoUrl: j['videoUrl']?.toString(),
        documentUrl: j['documentUrl']?.toString(),
        durationSec: _safeInt(j['durationSec']),
        roomName: j['roomName']?.toString(),
        scheduledAt: _parseDate(j['scheduledAt']),
        status: lectureStatusFromString(j['status']?.toString()),
        orderIndex: _safeInt(j['orderIndex']) ?? 0,
        isFreePreview: j['isFreePreview'] == true,
        createdAt: _parseDate(j['createdAt']),
        locked: j['locked'] is bool ? j['locked'] as bool : null,
        hasAttendance: j['hasAttendance'] == true,
        completed: j['completed'] == true,
      );
}

class CourseCount {
  final int lectures;
  final int enrollments;
  CourseCount({required this.lectures, required this.enrollments});
  factory CourseCount.fromJson(Map<String, dynamic> j) => CourseCount(
        lectures: _safeInt(j['lectures']) ?? 0,
        enrollments: _safeInt(j['enrollments']) ?? 0,
      );
}

class CourseStudent {
  final String id;
  final String name;
  final String? avatarColor;
  final DateTime? purchasedAt;
  final double progressPct;

  CourseStudent({
    required this.id,
    required this.name,
    this.avatarColor,
    this.purchasedAt,
    required this.progressPct,
  });

  factory CourseStudent.fromJson(Map<String, dynamic> j) => CourseStudent(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        avatarColor: j['avatarColor']?.toString(),
        purchasedAt: _parseDate(j['purchasedAt']),
        progressPct: _safeDouble(j['progressPct']) ?? 0,
      );
}

class Course {
  final String id;
  final String teacherId;
  final Teacher? teacher;
  final String title;
  final String? subtitle;
  final String? description;
  final String category;
  final String level;
  final String? thumbnailUrl;
  final int priceCents;
  final bool isPublished;
  final DateTime? createdAt;
  final List<Lecture> lectures;
  final CourseCount? count;
  final List<CourseStudent> students;
  final int? revenueThisMonth;

  // ── Subscription fields ──────────────────────────────────────────────────
  final SubscriptionType subscriptionType;
  /// null means lifetime (no expiry). Otherwise number of days of access.
  final int? validityDays;
  final RenewalPolicy renewalPolicy;
  final int? renewalPrice;
  final int? renewalDiscountPercent;

  Course({
    required this.id,
    required this.teacherId,
    this.teacher,
    required this.title,
    this.subtitle,
    this.description,
    required this.category,
    required this.level,
    this.thumbnailUrl,
    required this.priceCents,
    required this.isPublished,
    this.createdAt,
    this.lectures = const [],
    this.count,
    this.students = const [],
    this.revenueThisMonth,
    this.subscriptionType = SubscriptionType.paid,
    this.validityDays = 30,
    this.renewalPolicy = RenewalPolicy.enabled,
    this.renewalPrice,
    this.renewalDiscountPercent,
  });

  /// Human-readable validity label for this course.
  String get validityLabel {
    if (validityDays == null) return 'Lifetime Access';
    if (validityDays! >= 365) return '${(validityDays! / 365).round()} Year';
    if (validityDays! >= 30)  return '${(validityDays! / 30).round()} Month';
    return '$validityDays Days';
  }

  factory Course.fromJson(Map<String, dynamic> j) => Course(
        id: j['id']?.toString() ?? '',
        teacherId: j['teacherId']?.toString() ?? '',
        teacher: j['teacher'] is Map<String, dynamic>
            ? Teacher.fromJson(j['teacher'] as Map<String, dynamic>)
            : null,
        title: j['title']?.toString() ?? '',
        subtitle: j['subtitle']?.toString(),
        description: j['description']?.toString(),
        category: j['category']?.toString() ?? '',
        level: j['level']?.toString() ?? '',
        thumbnailUrl: j['thumbnailUrl']?.toString(),
        priceCents: _safeInt(j['priceCents']) ?? 0,
        isPublished: j['isPublished'] == true,
        createdAt: _parseDate(j['createdAt']),
        lectures: (j['lectures'] as List?)
                ?.whereType<Map<String, dynamic>>()
                .map(Lecture.fromJson)
                .toList() ??
            const [],
        count: j['_count'] is Map<String, dynamic>
            ? CourseCount.fromJson(j['_count'] as Map<String, dynamic>)
            : null,
        students: (j['students'] as List?)
                ?.whereType<Map<String, dynamic>>()
                .map(CourseStudent.fromJson)
                .toList() ??
            const [],
        revenueThisMonth: _safeInt(j['revenueThisMonth']),
        subscriptionType: subscriptionTypeFromString(j['subscriptionType']?.toString()),
        validityDays: _safeInt(j['validityDays']),
        renewalPolicy: renewalPolicyFromString(j['renewalPolicy']?.toString()),
        renewalPrice: _safeInt(j['renewalPrice']),
        renewalDiscountPercent: _safeInt(j['renewalDiscountPercent']),
      );
}

class Enrollment {
  final String id;
  final String courseId;
  final double progressPct;
  final DateTime? purchasedAt;
  final Course course;

  // New fields
  final DateTime? startAt;
  final DateTime? expiresAt;
  final String status;
  final int renewCount;
  final int lastPaymentAmount;
  final User? student;
  final String? planId;
  final CoursePlan? plan;
  final int completedLectures;
  final int totalLectures;
  final String? lastWatchedLectureId;
  final bool completed;

  Enrollment({
    required this.id,
    required this.courseId,
    required this.progressPct,
    this.purchasedAt,
    required this.course,
    this.startAt,
    this.expiresAt,
    this.status = 'active',
    this.renewCount = 0,
    this.lastPaymentAmount = 0,
    this.student,
    this.planId,
    this.plan,
    this.completedLectures = 0,
    this.totalLectures = 0,
    this.lastWatchedLectureId,
    this.completed = false,
  });

  // ── Computed subscription/expiry helpers ────────────────────────────────

  /// True when course has no expiry (lifetime or free).
  bool get isLifetime => expiresAt == null;

  /// Computed expiry date from server.
  DateTime? get expiryDate => expiresAt;

  /// Days remaining until expiry. Negative means already expired.
  int? get daysRemaining {
    final exp = expiresAt;
    if (exp == null) return null;
    return exp.difference(DateTime.now()).inDays;
  }

  /// True when course access is expired.
  bool get isExpired => status == 'expired' || (expiresAt != null && expiresAt!.isBefore(DateTime.now()));

  /// Human-readable expiry status label shown on cards.
  String get expiryLabel {
    if (isLifetime) return 'Lifetime Access';
    final d = daysRemaining;
    if (d == null) return 'Lifetime Access';
    if (d < 0)  return 'Expired';
    if (d == 0) return 'Expires Today';
    if (d == 1) return 'Expires Tomorrow';
    return '$d Days Remaining';
  }

  /// True when renewal reminder should be shown (expired or ≤ 7 days).
  bool get needsRenewal {
    if (isLifetime) return false;
    final d = daysRemaining;
    return d != null && d <= 7;
  }

  factory Enrollment.fromJson(Map<String, dynamic> j) => Enrollment(
        id: j['id']?.toString() ?? '',
        courseId: j['courseId']?.toString() ?? '',
        progressPct: _safeDouble(j['progressPct']) ?? 0,
        purchasedAt: _parseDate(j['purchasedAt']),
        course: Course.fromJson(
            (j['course'] as Map<String, dynamic>?) ?? const {}),
        startAt: _parseDate(j['startAt']),
        expiresAt: _parseDate(j['expiresAt']),
        status: j['status']?.toString() ?? 'active',
        renewCount: _safeInt(j['renewCount']) ?? 0,
        lastPaymentAmount: _safeInt(j['lastPaymentAmount']) ?? 0,
        student: j['student'] != null
            ? User.fromJson(j['student'] as Map<String, dynamic>)
            : null,
        planId: j['planId']?.toString(),
        plan: j['plan'] != null
            ? CoursePlan.fromJson(j['plan'] as Map<String, dynamic>)
            : null,
        completedLectures: _safeInt(j['completedLectures']) ?? 0,
        totalLectures: _safeInt(j['totalLectures']) ?? 0,
        lastWatchedLectureId: j['lastWatchedLectureId']?.toString(),
        completed: j['completed'] == true,
      );
}

class AppNotification {
  final String id;
  final String type;
  final String title;
  final String? body;
  final String? lectureId;
  final bool isRead;
  final DateTime? createdAt;

  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    this.body,
    this.lectureId,
    required this.isRead,
    this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id']?.toString() ?? '',
        type: j['type']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        body: j['body']?.toString(),
        lectureId: j['lectureId']?.toString(),
        isRead: j['isRead'] == true,
        createdAt: _parseDate(j['createdAt']),
      );
}

DateTime? _parseDate(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  return DateTime.tryParse(v.toString());
}

/// Safely parse an int from a dynamic value that may be num or String.
int? _safeInt(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

/// Safely parse a double from a dynamic value that may be num or String.
double? _safeDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

class CoursePlan {
  final String id;
  final String courseId;
  final String durationKey; // '1m' | '3m' | '6m' | '12m' | 'lifetime'
  final int? durationDays;
  final int pricePaise;
  final int discountPercent;
  final bool isEnabled;

  CoursePlan({
    required this.id,
    required this.courseId,
    required this.durationKey,
    this.durationDays,
    required this.pricePaise,
    required this.discountPercent,
    required this.isEnabled,
  });

  factory CoursePlan.fromJson(Map<String, dynamic> j) => CoursePlan(
        id: j['id']?.toString() ?? '',
        courseId: j['courseId']?.toString() ?? '',
        durationKey: j['durationKey']?.toString() ?? '',
        durationDays: _safeInt(j['durationDays']),
        pricePaise: _safeInt(j['pricePaise']) ?? 0,
        discountPercent: _safeInt(j['discountPercent']) ?? 0,
        isEnabled: j['isEnabled'] == true,
      );

  double get price => pricePaise / 100.0;
  double get discountedPrice => price * (1 - discountPercent / 100.0);

  String get label {
    switch (durationKey) {
      case '1m':
        return '1 Month';
      case '3m':
        return '3 Months';
      case '6m':
        return '6 Months';
      case '12m':
        return '12 Months';
      case 'lifetime':
        return 'Lifetime';
      default:
        return durationKey;
    }
  }
}
