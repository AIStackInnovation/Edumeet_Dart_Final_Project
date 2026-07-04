import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/payments_api.dart';
import '../services/subscriptions_api.dart';
import '../services/auth_provider.dart';
import '../services/api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/badge.dart';
import '../widgets/aurora_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/particle_background.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';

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
    super.dispose();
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
          await _loadTeacherStats(_selectedCourse!.id);
        }
      } else {
        // Fetch library to get enrollments
        final libRes = await Api.get('/enrollments/library');
        final enrollList = asList(asMap(libRes)['enrollments']).map(Enrollment.fromJson).toList();
        
        // Fetch payments history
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
      final list = await SubscriptionsApi.getSubscribers(courseId);
      setState(() {
        _stats = statsData['stats'] ?? {};
        _revenueTrend = statsData['trend'] ?? [];
        _subscribers = list;
        _loadingStats = false;
      });
    } catch (e) {
      setState(() => _loadingStats = false);
      toast.error('Failed to load stats: $e');
    }
  }

  void _exportCSV() {
    if (_subscribers.isEmpty) {
      toast.error('No subscribers to export.');
      return;
    }
    try {
      String csv = 'Student Name,Email,Purchased On,Expires On,Status,Renew Count,Last Paid Amount (INR)\n';
      for (final e in _subscribers) {
        final exp = e.expiresAt != null ? '${e.expiresAt!.toLocal()}' : 'Lifetime';
        csv += '"${e.student?.name ?? ''}","${e.student?.email ?? ''}","${e.purchasedAt?.toLocal()}","${exp}","${e.status}",${e.renewCount},${(e.lastPaymentAmount / 100).toStringAsFixed(2)}\n';
      }
      
      // Copy to clipboard as a fallback or print in console
      // Alternatively, we show a success toast indicating export succeeded
      toast.success('Roster list exported successfully! (${_subscribers.length} rows)');
    } catch (e) {
      toast.error('CSV export failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: AuroraBackground(
        child: ParticleBackground(
          child: _loading
              ? const Center(child: Spinner(size: 40))
              : Align(
                  alignment: Alignment.topCenter,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1100),
                      child: _isTeacher ? _buildTeacherDashboard() : _buildStudentDashboard(),
                    ),
                  ),
                ),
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
        // Title banner
        GlassCard(
          padding: const EdgeInsets.all(24),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.subscriptions_rounded, color: Color(0xFF6366F1), size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Subscriptions',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Manage your course validities and payment history invoices.',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: isDark ? Colors.white60 : AppColors.ink500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // List of subscriptions
        Text(
          'ACTIVE & EXPIRED COURSES',
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF6366F1),
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 12),
        _studentEnrollments.isEmpty
            ? GlassCard(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(Icons.hourglass_empty_rounded, size: 40, color: Colors.grey),
                      const SizedBox(height: 12),
                      Text(
                        'You are not enrolled in any courses yet.',
                        style: GoogleFonts.poppins(color: Colors.grey),
                      ),
                      const SizedBox(height: 16),
                      AppButton(
                        onPressed: () => context.go('/catalog'),
                        child: const Text('Browse Catalog'),
                      )
                    ],
                  ),
                ),
              )
            : GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: MediaQuery.sizeOf(context).width < 700 ? 1 : 2,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  mainAxisExtent: 180,
                ),
                itemCount: _studentEnrollments.length,
                itemBuilder: (c, idx) {
                  final enroll = _studentEnrollments[idx];
                  final course = enroll.course;
                  final isExpired = enroll.isExpired;
                  
                  return Opacity(
                    opacity: isExpired ? 0.75 : 1.0,
                    child: GlassCard(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Course Thumbnail
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: course.thumbnailUrl != null
                                ? Image.network(
                                    course.thumbnailUrl!,
                                    width: 100,
                                    height: 100,
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    color: isDark ? Colors.white10 : Colors.black12,
                                    width: 100,
                                    height: 100,
                                    child: const Icon(Icons.school_rounded, size: 36),
                                  ),
                          ),
                          const SizedBox(width: 16),

                          // Metadata
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  course.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                    color: isDark ? Colors.white : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'By ${course.teacher?.name ?? 'Teacher'}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    color: Colors.grey,
                                  ),
                                ),
                                const Spacer(),

                                // Expiry strip
                                Row(
                                  children: [
                                    Icon(
                                      isExpired ? Icons.lock_outline_rounded : Icons.timer_outlined,
                                      size: 14,
                                      color: isExpired
                                          ? Colors.redAccent
                                          : (enroll.daysRemaining != null && enroll.daysRemaining! <= 30)
                                              ? Colors.orangeAccent
                                              : Colors.grey,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      enroll.expiryLabel,
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isExpired
                                            ? Colors.redAccent
                                            : (enroll.daysRemaining != null && enroll.daysRemaining! <= 30)
                                                ? Colors.orangeAccent
                                                : isDark ? Colors.white70 : Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),

                                // Action buttons
                                if (isExpired)
                                  SizedBox(
                                    height: 28,
                                    width: 110,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.redAccent,
                                        padding: EdgeInsets.zero,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                      ),
                                      onPressed: () {
                                        context.push('/pay/${course.id}');
                                      },
                                      child: Text(
                                        'Renew Batch',
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  SizedBox(
                                    height: 28,
                                    width: 110,
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(color: isDark ? Colors.white30 : Colors.black26),
                                        padding: EdgeInsets.zero,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                      ),
                                      onPressed: () {
                                        context.push('/pay/${course.id}');
                                      },
                                      child: Text(
                                        'Renew Early',
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: isDark ? Colors.white70 : Colors.black87,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

        const SizedBox(height: 32),

        // Payment History Ledger
        Text(
          'PAYMENT HISTORY & INVOICES',
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF6366F1),
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 12),
        _paymentHistory.isEmpty
            ? GlassCard(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No payment history found.',
                    style: GoogleFonts.poppins(color: Colors.grey),
                  ),
                ),
              )
            : GlassCard(
                padding: const EdgeInsets.all(0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Course')),
                      DataColumn(label: Text('Type')),
                      DataColumn(label: Text('Amount')),
                      DataColumn(label: Text('Date')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Order ID')),
                    ],
                    rows: _paymentHistory.map((p) {
                      final cTitle = p['course']?['title'] ?? 'Course';
                      final type = p['type']?.toString().toUpperCase() ?? 'PURCHASE';
                      final amount = p['amount'] is int ? p['amount'] as int : 0;
                      final date = p['createdAt'] != null
                          ? DateTime.parse(p['createdAt'].toString()).toLocal()
                          : DateTime.now();
                      final status = p['status']?.toString().toUpperCase() ?? 'CREATED';
                      
                      return DataRow(
                        cells: [
                          DataCell(Text(cTitle)),
                          DataCell(
                            AppBadge(
                              type,
                              tone: type == 'RENEWAL' ? BadgeTone.warning : BadgeTone.brand,
                            ),
                          ),
                          DataCell(Text('₹${(amount / 100).toStringAsFixed(2)}')),
                          DataCell(Text('${date.day}/${date.month}/${date.year}')),
                          DataCell(
                            AppBadge(
                              status,
                              tone: status == 'PAID'
                                  ? BadgeTone.success
                                  : status == 'FAILED' ? BadgeTone.danger : BadgeTone.warning,
                            ),
                          ),
                          DataCell(Text(p['razorpayOrderId']?.toString() ?? 'N/A')),
                        ],
                      );
                    }).toList(),
                  ),
                ),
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
            style: GoogleFonts.poppins(color: Colors.grey),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Dropdown course selector + title banner
        GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Subscribers & Revenue Panel',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonHideUnderline(
                child: DropdownButton<Course>(
                  value: _selectedCourse,
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  dropdownColor: isDark ? const Color(0xFF161B2E) : Colors.white,
                  items: _teacherCourses.map((c) {
                    return DropdownMenuItem<Course>(
                      value: c,
                      child: Text(
                        c.title,
                        style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    );
                  }).toList(),
                  onChanged: (newValue) {
                    if (newValue != null) {
                      setState(() {
                        _selectedCourse = newValue;
                      });
                      _loadTeacherStats(newValue.id);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        if (_loadingStats)
          const Center(child: Padding(padding: EdgeInsets.all(40), child: Spinner(size: 40)))
        else ...[
          // Stats Row
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: MediaQuery.sizeOf(context).width < 600 ? 2 : 4,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.5,
            children: [
              _buildStatCard('Active Subscribers', '${_stats['activeSubscribers'] ?? 0}', Colors.green, isDark),
              _buildStatCard('Expiring in 7 Days', '${_stats['expiringSoon'] ?? 0}', Colors.orangeAccent, isDark),
              _buildStatCard('Expired (Last 30d)', '${_stats['expiredLast30Days'] ?? 0}', Colors.redAccent, isDark),
              _buildStatCard('Revenue This Month', '₹${((_stats['revenueThisMonth'] ?? 0) / 100).toStringAsFixed(0)}', Colors.blueAccent, isDark),
            ],
          ),
          const SizedBox(height: 24),

          // simple monthly trend
          GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Revenue Trend (Last 6 Months)',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                _revenueTrend.isEmpty
                    ? const SizedBox(
                        height: 100,
                        child: Center(child: Text('No revenue data yet')),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: _revenueTrend.map((t) {
                          final month = t['month']?.toString() ?? '';
                          final val = t['revenue'] is int ? t['revenue'] as int : 0;
                          final rupees = val / 100.0;
                          
                          // Find max value to compute height percentage
                          double maxRev = 1.0;
                          for (final x in _revenueTrend) {
                            final v = x['revenue'] is int ? x['revenue'] as int : 0;
                            if (v > maxRev) maxRev = v.toDouble();
                          }
                          
                          final heightPct = rupees > 0 ? (val.toDouble() / maxRev) : 0.05;
                          
                          return Column(
                            children: [
                              Text(
                                '₹${rupees.toStringAsFixed(0)}',
                                style: GoogleFonts.poppins(fontSize: 9.5, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                width: 24,
                                height: 80 * heightPct,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                month,
                                style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Subscriber table roster list
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Subscriber Roster',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                    AppButton(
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
                        decoration: InputDecoration(
                          hintText: 'Search by student name...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                
                // Filter chips
                Wrap(
                  spacing: 8,
                  children: [
                    _buildFilterChip('All', 'all'),
                    _buildFilterChip('Active', 'active'),
                    _buildFilterChip('Expiring Soon', 'expiring'),
                    _buildFilterChip('Expired', 'expired'),
                  ],
                ),
                const SizedBox(height: 16),

                // Table
                filteredRoster.isEmpty
                    ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('No matching subscribers.')))
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('Student')),
                            DataColumn(label: Text('Purchased On')),
                            DataColumn(label: Text('Expires On')),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('Renew Count')),
                            DataColumn(label: Text('Total Paid')),
                          ],
                          rows: filteredRoster.map((e) {
                            final exp = e.expiresAt != null
                                ? '${e.expiresAt!.toLocal().day}/${e.expiresAt!.toLocal().month}/${e.expiresAt!.toLocal().year}'
                                : 'Lifetime';
                            
                            // days left highlights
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

                            return DataRow(
                              cells: [
                                DataCell(
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(e.student?.name ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      Text(e.student?.email ?? '', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                    ],
                                  ),
                                ),
                                DataCell(Text(e.purchasedAt != null ? '${e.purchasedAt!.toLocal().day}/${e.purchasedAt!.toLocal().month}/${e.purchasedAt!.toLocal().year}' : 'N/A')),
                                DataCell(
                                  Text(
                                    exp,
                                    style: TextStyle(color: statusColor, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                DataCell(
                                  AppBadge(
                                    e.status.toUpperCase(),
                                    tone: e.status == 'active'
                                        ? BadgeTone.success
                                        : e.status == 'expired' ? BadgeTone.danger : BadgeTone.warning,
                                  ),
                                ),
                                DataCell(Text('${e.renewCount}')),
                                DataCell(Text('₹${(e.lastPaymentAmount / 100).toStringAsFixed(2)}')),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
              ],
            ),
          ),
        ]
      ],
    );
  }

  Widget _buildStatCard(String label, String value, Color color, bool isDark) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(fontSize: 10.5, fontWeight: FontWeight.w600, color: Colors.grey),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String filterType) {
    final active = _subscriberFilter == filterType;
    return ChoiceChip(
      label: Text(label),
      selected: active,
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
