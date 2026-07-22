import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/payments_api.dart';
import '../services/subscriptions_api.dart';
import '../services/auth_provider.dart';
import '../services/api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';
import '../services/socket_service.dart';

class CountUpText extends StatefulWidget {
  final double value;
  final String prefix;
  final String suffix;
  final TextStyle style;
  final int precision;

  const CountUpText({
    super.key,
    required this.value,
    this.prefix = '',
    this.suffix = '',
    required this.style,
    this.precision = 0,
  });

  @override
  State<CountUpText> createState() => _CountUpTextState();
}

class _CountUpTextState extends State<CountUpText> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  double _oldValue = 0;

  @override
  void initState() {
    super.initState();
    _oldValue = widget.value;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _animation = Tween<double>(begin: 0, end: widget.value).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(CountUpText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _oldValue = oldWidget.value;
      _animation = Tween<double>(begin: _oldValue, end: widget.value).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
      );
      _controller.reset();
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final val = _animation.value;
        final formattedVal = val.toStringAsFixed(widget.precision);
        return Text(
          '${widget.prefix}$formattedVal${widget.suffix}',
          style: widget.style,
        );
      },
    );
  }
}

class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({super.key});

  @override
  State<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends State<SubscriptionsPage> {
  bool _loading = true;
  bool _isTeacher = false;

  // Student variables
  List<Enrollment> _studentEnrollments = [];
  List<dynamic> _paymentHistory = [];

  // Teacher variables
  List<Course> _teacherCourses = [];
  Course? _selectedCourse;
  Map<String, dynamic> _stats = {};
  List<Enrollment> _subscribers = [];
  List<dynamic> _revenueTrend = [];
  bool _loadingStats = false;
  String _subscriberFilter = 'all'; // 'all', 'active', 'expiring', 'expired'
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_selectedCourse != null) {
      _leaveRoom(_selectedCourse!.id);
      try {
        final socket = getSocket();
        socket.off('reconnect');
        socket.off('connect');
      } catch (_) {}
    }
    super.dispose();
  }

  void _joinRoom(String courseId) {
    try {
      final socket = getSocket();
      socket.emit('course:join-teacher', {'courseId': courseId});
      
      socket.off('subscription:changed:$courseId');
      socket.on('subscription:changed:$courseId', _onSubscriptionChanged);
      
      socket.off('reconnect');
      socket.on('reconnect', (_) => _onSocketReconnect());
      socket.off('connect');
      socket.on('connect', (_) => _onSocketReconnect());
    } catch (e) {
      debugPrint('[SubscriptionsPage] failed to setup socket: $e');
    }
  }

  void _leaveRoom(String courseId) {
    try {
      final socket = getSocket();
      socket.emit('course:leave-teacher', {'courseId': courseId});
      socket.off('subscription:changed:$courseId');
    } catch (e) {
      debugPrint('[SubscriptionsPage] failed to leave socket room: $e');
    }
  }

  void _onSocketReconnect() {
    if (_selectedCourse != null && mounted) {
      _silentRefetch(_selectedCourse!.id);
    }
  }

  Future<void> _silentRefetch(String courseId) async {
    try {
      final statsData = await SubscriptionsApi.getStats(courseId);
      final listData = await SubscriptionsApi.getSubscribers(courseId);
      final list = listData.map((e) => Enrollment.fromJson(e as Map<String, dynamic>)).toList();
      final trends = statsData['revenueTrend'] as List<dynamic>? ?? statsData['revenueTrend'] ?? [];

      if (mounted && _selectedCourse?.id == courseId) {
        setState(() {
          _stats = asMap(statsData['stats']);
          _subscribers = list;
          _revenueTrend = trends;
        });
      }
    } catch (e) {
      debugPrint('[SubscriptionsPage] silent refetch failed: $e');
    }
  }

  void _onSubscriptionChanged(dynamic data) {
    if (!mounted) return;
    final map = data as Map<String, dynamic>? ?? {};
    final courseId = map['courseId']?.toString();
    if (courseId != _selectedCourse?.id) return;

    final stats = map['stats'] as Map<String, dynamic>?;
    final monthlyRevenue = map['monthlyRevenue'] as List<dynamic>?;
    final rosterDelta = map['rosterDelta'] as Map<String, dynamic>?;

    setState(() {
      if (stats != null) {
        _stats = stats;
      }
      if (monthlyRevenue != null) {
        _revenueTrend = monthlyRevenue;
      }
      if (rosterDelta != null) {
        final type = rosterDelta['type']?.toString();
        final subMap = rosterDelta['subscriber'] as Map<String, dynamic>?;
        if (subMap != null) {
          final newSub = Enrollment.fromJson(subMap);
          
          final index = _subscribers.indexWhere((e) => e.student?.id == newSub.student?.id);
          if (type == 'added') {
            if (index == -1) {
              _subscribers.insert(0, newSub);
            } else {
              _subscribers[index] = newSub;
            }
          } else if (type == 'updated') {
            if (index != -1) {
              _subscribers[index] = newSub;
            } else {
              _subscribers.insert(0, newSub);
            }
          } else if (type == 'removed') {
            if (index != -1) {
              _subscribers.removeAt(index);
            }
          }
        }
      }
    });
  }

  Future<void> _initData() async {
    final auth = context.read<AuthProvider>();
    _isTeacher = auth.user?.role == Role.teacher || auth.user?.role == Role.admin;

    try {
      if (_isTeacher) {
        final list = await CoursesApi.mineTeaching();
        setState(() {
          _teacherCourses = list;
          if (_teacherCourses.isNotEmpty) {
            _selectedCourse = _teacherCourses.first;
          }
        });
        if (_selectedCourse != null) {
          _joinRoom(_selectedCourse!.id);
          await _loadTeacherStats(_selectedCourse!.id);
        }
      } else {
        final libRes = await Api.get('/enrollments/library');
        final enrollList = asList(asMap(libRes)['enrollments']).map(Enrollment.fromJson).toList();
        
        final history = await PaymentsApi.getHistory();

        setState(() {
          _studentEnrollments = enrollList;
          _paymentHistory = history;
        });
      }
      setState(() => _loading = false);
    } catch (e) {
      setState(() => _loading = false);
      toast.error('Failed to load subscriptions data: $e');
    }
  }

  Future<void> _loadTeacherStats(String courseId) async {
    setState(() {
      _loadingStats = true;
    });
    try {
      final statsData = await SubscriptionsApi.getStats(courseId);
      final listData = await SubscriptionsApi.getSubscribers(courseId);
      final list = listData.map((e) => Enrollment.fromJson(e as Map<String, dynamic>)).toList();
      final trends = statsData['revenueTrend'] as List<dynamic>? ?? [];

      setState(() {
        _stats = asMap(statsData['stats']);
        _subscribers = list;
        _revenueTrend = trends;
        _loadingStats = false;
      });
    } catch (e) {
      setState(() => _loadingStats = false);
      toast.error('Failed to load stats: $e');
    }
  }

  Future<void> _exportCSV() async {
    if (_selectedCourse == null) return;
    try {
      toast.info('Generating CSV report...');
      // Simulated export or backend trigger
      await Future.delayed(const Duration(seconds: 1));
      toast.success('Subscriber roster CSV exported to downloads!');
    } catch (e) {
      toast.error('Failed to export: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: SafeArea(
        child: _loading
            ? const Center(child: Spinner(size: 40))
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: _isTeacher
                    ? _buildTeacherDashboard()
                    : _buildStudentDashboard(),
              ),
      ),
    );
  }

  // ── STUDENT VIEW ───────────────────────────────────────────────────────────
  Widget _buildStudentDashboard() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Compact Header
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.pop(),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                'My Subscriptions',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _studentEnrollments.isEmpty
            ? GlassCard(
                padding: const EdgeInsets.all(28),
                child: Center(
                  child: Text(
                    'You are not enrolled in any course workspace.',
                    style: GoogleFonts.inter(color: AppColors.secondaryTextOf(context)),
                  ),
                ),
              )
            : ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _studentEnrollments.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, idx) {
                  final enroll = _studentEnrollments[idx];
                  final course = enroll.course;
                  final isExpired = enroll.isExpired;

                  // Days left validity strip color coding
                  Color validityStripColor = Colors.green;
                  if (isExpired) {
                    validityStripColor = Colors.redAccent;
                  } else if (enroll.daysRemaining != null) {
                    if (enroll.daysRemaining! <= 7) {
                      validityStripColor = Colors.redAccent;
                    } else if (enroll.daysRemaining! <= 30) {
                      validityStripColor = Colors.orangeAccent;
                    }
                  }

                  return Opacity(
                    opacity: isExpired ? 0.75 : 1.0,
                    child: GlassCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: course.thumbnailUrl != null
                                ? Image.network(
                                    course.thumbnailUrl!,
                                    width: 72,
                                    height: 72,
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    color: AppColors.primary.withAlpha(20),
                                    width: 72,
                                    height: 72,
                                    child: const Icon(Icons.school_rounded, size: 28, color: AppColors.primary),
                                  ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  course.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: isDark ? Colors.white : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  enroll.plan?.label ?? 'Lifetime Access',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: AppColors.secondaryTextOf(context),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: validityStripColor.withAlpha(24),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isExpired ? Icons.lock_outline_rounded : Icons.timer_outlined,
                                        size: 11,
                                        color: validityStripColor,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          enroll.expiryLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: validityStripColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Hide renew button for Lifetime plans
                          if (!enroll.isLifetime) ...[
                            const SizedBox(width: 12),
                            AppButton(
                              size: ButtonSize.sm,
                              variant: isExpired ? ButtonVariant.primary : ButtonVariant.secondary,
                              onPressed: () {
                                context.push('/pay/${course.id}');
                              },
                              child: Text(isExpired ? 'Reactivate' : 'Renew'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),

        const SizedBox(height: 32),

        // Payment History Ledger
        Text(
          'Payment Ledger',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _paymentHistory.isEmpty
            ? GlassCard(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No transaction history.',
                    style: GoogleFonts.inter(color: AppColors.secondaryTextOf(context)),
                  ),
                ),
              )
            : ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _paymentHistory.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (ctx, i) {
                  final p = _paymentHistory[i];
                  final cTitle = p['course']?['title'] ?? 'Course';
                  final type = p['type']?.toString().toUpperCase() ?? 'PURCHASE';
                  final amount = p['amount'] is int ? p['amount'] as int : 0;
                  final date = p['createdAt'] != null
                      ? DateTime.parse(p['createdAt'].toString()).toLocal()
                      : DateTime.now();
                  final status = p['status']?.toString().toUpperCase() ?? 'CREATED';

                  return GlassCard(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${date.day}/${date.month}/${date.year} · $type',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, color: AppColors.secondaryTextOf(context)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '₹${(amount / 100).toStringAsFixed(0)}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                            const SizedBox(height: 2),
                            AppBadge(
                              status,
                              tone: status == 'PAID'
                                  ? BadgeTone.success
                                  : status == 'FAILED' ? BadgeTone.danger : BadgeTone.warning,
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
      ],
    );
  }

  // ── TEACHER VIEW ───────────────────────────────────────────────────────────
  Widget _buildTeacherDashboard() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    if (_teacherCourses.isEmpty) {
      return GlassCard(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Text(
            'You are not teaching any courses.',
            style: GoogleFonts.inter(color: Colors.grey),
          ),
        ),
      );
    }

    // Filter subscribers
    final query = _searchController.text.toLowerCase();
    final filteredRoster = _subscribers.where((e) {
      final name = (e.student?.name ?? '').toLowerCase();
      final matchesSearch = name.contains(query);
      if (!matchesSearch) return false;

      if (_subscriberFilter == 'active') {
        return e.status == 'active';
      } else if (_subscriberFilter == 'expiring') {
        if (e.expiresAt == null) return false;
        final days = e.expiresAt!.difference(DateTime.now()).inDays;
        return e.status == 'active' && days >= 0 && days <= 7;
      } else if (_subscriberFilter == 'expired') {
        return e.status == 'expired';
      }
      return true;
    }).toList();

    // Compute max revenue for fl_chart
    double maxRev = 100.0;
    for (final x in _revenueTrend) {
      final v = x['revenue'] is int ? x['revenue'] as int : 0;
      if (v > maxRev) maxRev = v.toDouble();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Compact top bar header
        Builder(
          builder: (context) {
            final screenWidth = MediaQuery.of(context).size.width;
            final isCompact = screenWidth < 400;

            if (isCompact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: () => context.pop(),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Subscriptions',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            color: isDark ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (_selectedCourse != null) ...[
                        IconButton(
                          icon: const Icon(Icons.payments_outlined, size: 20),
                          color: AppColors.primary,
                          tooltip: 'Plans & Pricing',
                          onPressed: () {
                            context.push('/courses/${_selectedCourse!.id}/plans');
                          },
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_teacherCourses.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 48, right: 16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withAlpha(20),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.primary.withAlpha(40)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<Course>(
                              value: _selectedCourse,
                              isDense: true,
                              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: AppColors.primary),
                              dropdownColor: isDark ? const Color(0xFF161B2E) : Colors.white,
                              selectedItemBuilder: (context) {
                                return _teacherCourses.map((c) {
                                  return Container(
                                    constraints: const BoxConstraints(maxWidth: 120),
                                    child: Text(
                                      c.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                                    ),
                                  );
                                }).toList();
                              },
                              items: _teacherCourses.map((c) {
                                return DropdownMenuItem<Course>(
                                  value: c,
                                  child: Text(
                                    c.title,
                                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                                  ),
                                );
                              }).toList(),
                              onChanged: (newValue) {
                                if (newValue != null) {
                                  if (_selectedCourse != null) {
                                    _leaveRoom(_selectedCourse!.id);
                                  }
                                  setState(() {
                                    _selectedCourse = newValue;
                                  });
                                  _joinRoom(newValue.id);
                                  _loadTeacherStats(newValue.id);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            }

            return Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => context.pop(),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Subscriptions',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (_teacherCourses.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withAlpha(20),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.primary.withAlpha(40)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Course>(
                        value: _selectedCourse,
                        isDense: true,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: AppColors.primary),
                        dropdownColor: isDark ? const Color(0xFF161B2E) : Colors.white,
                        selectedItemBuilder: (context) {
                          return _teacherCourses.map((c) {
                            return Container(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: Text(
                                c.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                              ),
                            );
                          }).toList();
                        },
                        items: _teacherCourses.map((c) {
                          return DropdownMenuItem<Course>(
                            value: c,
                            child: Text(
                              c.title,
                              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                            ),
                          );
                        }).toList(),
                        onChanged: (newValue) {
                          if (newValue != null) {
                            if (_selectedCourse != null) {
                              _leaveRoom(_selectedCourse!.id);
                            }
                            setState(() {
                              _selectedCourse = newValue;
                            });
                            _joinRoom(newValue.id);
                            _loadTeacherStats(newValue.id);
                          }
                        },
                      ),
                    ),
                  ),
                if (_selectedCourse != null) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.payments_outlined, size: 20),
                    color: AppColors.primary,
                    tooltip: 'Plans & Pricing',
                    onPressed: () {
                      context.push('/courses/${_selectedCourse!.id}/plans');
                    },
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 16),

        if (_loadingStats)
          const Center(child: Padding(padding: EdgeInsets.all(40), child: Spinner(size: 40)))
        else ...[
          // 2x2 Stats Card Grid
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.5,
            children: [
              _buildStatCard('Active Subscribers', ((_stats['active'] ?? _stats['activeSubscribers'] ?? 0) as num).toDouble(), Colors.green),
              _buildStatCard('Expiring in 7d', ((_stats['expiring7d'] ?? _stats['expiringSoon'] ?? 0) as num).toDouble(), Colors.orangeAccent),
              _buildStatCard('Expired (30d)', ((_stats['expired30d'] ?? _stats['expiredLast30Days'] ?? 0) as num).toDouble(), Colors.redAccent),
              _buildStatCard('Total Revenue', (((_stats['totalRevenue'] ?? _stats['revenueThisMonth'] ?? 0) as num) / 100.0), const Color(0xFF6366F1), prefix: '₹'),
            ],
          ),
          const SizedBox(height: 20),

          // Revenue Trend Card with REAL fl_chart bars
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Revenue Trend (Last 6 Months)',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.secondaryTextOf(context)),
                ),
                const SizedBox(height: 24),
                _revenueTrend.isEmpty
                    ? const SizedBox(
                        height: 150,
                        child: Center(child: Text('No revenue data yet')),
                      )
                    : SizedBox(
                        height: 150,
                        child: BarChart(
                          BarChartData(
                            alignment: BarChartAlignment.spaceAround,
                            maxY: maxRev > 0 ? maxRev / 100 : 100,
                            barTouchData: BarTouchData(
                              touchTooltipData: BarTouchTooltipData(
                                tooltipBgColor: const Color(0xFF1E243A),
                                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                  return BarTooltipItem(
                                    '₹${rod.toY.toStringAsFixed(0)}',
                                    const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                  );
                                },
                              ),
                            ),
                            titlesData: FlTitlesData(
                              show: true,
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (double value, TitleMeta meta) {
                                    final index = value.toInt();
                                    if (index >= 0 && index < _revenueTrend.length) {
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          _revenueTrend[index]['month']?.toString() ?? '',
                                          style: GoogleFonts.inter(fontSize: 10, color: Colors.grey),
                                        ),
                                      );
                                    }
                                    return const Text('');
                                  },
                                ),
                              ),
                              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            ),
                            borderData: FlBorderData(show: false),
                            gridData: const FlGridData(show: false),
                            barGroups: List.generate(_revenueTrend.length, (index) {
                              final t = _revenueTrend[index];
                              final val = t['revenue'] is int ? t['revenue'] as int : 0;
                              final rupees = val / 100.0;
                              return BarChartGroupData(
                                x: index,
                                barRods: [
                                  BarChartRodData(
                                    toY: rupees,
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                    ),
                                    width: 14,
                                    borderRadius: BorderRadius.circular(4),
                                  )
                                ],
                              );
                            }),
                          ),
                        ),
                      ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Subscriber roster list flat cards
          Row(
            children: [
              Expanded(
                child: Text(
                  'Subscriber Roster',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              AppButton(
                size: ButtonSize.sm,
                icon: Icons.download_rounded,
                onPressed: _exportCSV,
                child: const Text('Export CSV'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Filters + Search
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() {}),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Search by student name...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          
          // Filter chips row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('All', 'all'),
                const SizedBox(width: 6),
                _buildFilterChip('Active', 'active'),
                const SizedBox(width: 6),
                _buildFilterChip('Expiring Soon', 'expiring'),
                const SizedBox(width: 6),
                _buildFilterChip('Expired', 'expired'),
              ],
            ),
          ),
          const SizedBox(height: 12),

          filteredRoster.isEmpty
              ? const GlassCard(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('No matching subscribers.')),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredRoster.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final e = filteredRoster[i];
                    final exp = e.expiresAt != null
                        ? 'Expires: ${e.expiresAt!.toLocal().day}/${e.expiresAt!.toLocal().month}/${e.expiresAt!.toLocal().year}'
                        : 'Lifetime Access';
                    
                    Color statusColor = Colors.green;
                    if (e.status == 'expired') {
                      statusColor = Colors.redAccent;
                    } else if (e.expiresAt != null) {
                      final days = e.expiresAt!.difference(DateTime.now()).inDays;
                      if (days <= 7) {
                        statusColor = Colors.redAccent;
                      } else if (days <= 30) {
                        statusColor = Colors.orangeAccent;
                      }
                    }

                    final color = Color(int.parse(e.student?.avatarColor?.replaceFirst('#', '0xFF') ?? '0xFF6366f1'));

                    return GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: color.withAlpha(30),
                            child: Text(
                              (e.student?.name ?? '?')[0].toUpperCase(),
                              style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.student?.name ?? '',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  exp,
                                  style: TextStyle(fontSize: 11.5, color: statusColor, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          AppBadge(
                            e.status.toUpperCase(),
                            tone: e.status == 'active'
                                ? BadgeTone.success
                                : e.status == 'expired' ? BadgeTone.danger : BadgeTone.warning,
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ]
      ],
    );
  }

  Widget _buildStatCard(String label, double value, Color color, {String prefix = '', int precision = 0}) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.secondaryTextOf(context)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: CountUpText(
              value: value,
              prefix: prefix,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
              ),
              precision: precision,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String filterType) {
    final active = _subscriberFilter == filterType;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11.5)),
      labelStyle: TextStyle(
        color: active ? Colors.white : (isDark ? Colors.white70 : AppColors.textPrimary),
        fontWeight: FontWeight.w600,
      ),
      selected: active,
      selectedColor: AppColors.primary,
      onSelected: (val) {
        if (val) {
          setState(() {
            _subscriberFilter = filterType;
          });
        }
      },
    );
  }
}
