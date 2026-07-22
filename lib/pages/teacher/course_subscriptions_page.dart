import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/subscriptions_api.dart';
import '../../services/socket_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/badge.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/spinner.dart';
import '../../widgets/toast.dart';

class CourseSubscriptionsPage extends StatefulWidget {
  final String courseId;
  const CourseSubscriptionsPage({super.key, required this.courseId});

  @override
  State<CourseSubscriptionsPage> createState() => _CourseSubscriptionsPageState();
}

class _CourseSubscriptionsPageState extends State<CourseSubscriptionsPage> {
  bool _loading = true;

  // Stats
  int _activeCount = 0;
  int _expiringSoon = 0;
  int _expired30Days = 0;
  double _totalRevenue = 0;

  // Chart data
  List<dynamic> _trend = [];

  // Roster
  List<dynamic> _allSubscribers = [];
  List<dynamic> _filteredSubscribers = [];

  // Controls
  final TextEditingController _searchCtrl = TextEditingController();
  String _statusFilter = 'all';

  @override
  void initState() {
    super.initState();
    _loadAllData();
    _initSocket();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _leaveSocket();
    super.dispose();
  }

  void _initSocket() {
    try {
      final socket = getSocket();
      // Join the teacher room for this course
      socket.emit('room:join', 'course:${widget.courseId}:teacher');

      socket.on('subscription:changed:${widget.courseId}', (data) {
        if (mounted && data != null) {
          setState(() {
            if (data['stats'] != null) {
              _activeCount = int.tryParse(data['stats']['active']?.toString() ?? '0') ?? 0;
              _expiringSoon = int.tryParse(data['stats']['expiring7d']?.toString() ?? '0') ?? 0;
              _expired30Days = int.tryParse(data['stats']['expired30d']?.toString() ?? '0') ?? 0;
              _totalRevenue = (double.tryParse(data['stats']['totalRevenue']?.toString() ?? '0') ?? 0.0) / 100.0;
            }
            if (data['monthlyRevenue'] != null) {
              _trend = data['monthlyRevenue'] as List<dynamic>;
            } else if (data['trend'] != null) {
              _trend = data['trend'] as List<dynamic>;
            }
            if (data['enrollment'] != null) {
              final newEn = data['enrollment'];
              final studentId = newEn['studentId']?.toString();
              if (studentId != null) {
                final idx = _allSubscribers.indexWhere((x) => x['studentId']?.toString() == studentId);
                if (idx != -1) {
                  _allSubscribers[idx] = newEn;
                } else {
                  _allSubscribers.insert(0, newEn);
                }
                _applyFilters();
              }
            }
          });
        }
      });
    } catch (e) {
      debugPrint('[Socket] CourseSubscriptionsPage error: $e');
    }
  }

  void _leaveSocket() {
    try {
      final socket = getSocket();
      socket.emit('room:leave', 'course:${widget.courseId}:teacher');
      socket.off('subscription:changed:${widget.courseId}');
    } catch (_) {}
  }

  Future<void> _loadAllData({bool silent = false}) async {
    if (!silent) {
      setState(() => _loading = true);
    }
    try {
      final statsRes = await SubscriptionsApi.getStats(widget.courseId);
      final rosterList = await SubscriptionsApi.getSubscribers(widget.courseId);

      final stats = statsRes['stats'] as Map<String, dynamic>? ?? {};
      final activeSubscribers = int.tryParse(stats['activeSubscribers']?.toString() ?? '0') ?? 0;
      final expiringSoon = int.tryParse(stats['expiringSoon']?.toString() ?? '0') ?? 0;
      final expiredLast30Days = int.tryParse(stats['expiredLast30Days']?.toString() ?? '0') ?? 0;
      final totalRevenue = double.tryParse(stats['totalRevenue']?.toString() ?? '0') ?? 0.0;

      if (mounted) {
        setState(() {
          _activeCount = activeSubscribers;
          _expiringSoon = expiringSoon;
          _expired30Days = expiredLast30Days;
          _totalRevenue = totalRevenue / 100.0; // convert paise to INR
          _trend = statsRes['trend'] as List<dynamic>? ?? [];

          _allSubscribers = rosterList;
          _applyFilters();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        toast.error('Failed to load dashboard data: $e');
      }
    }
  }

  void _applyFilters() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredSubscribers = _allSubscribers.where((sub) {
        final student = sub['student'] as Map<String, dynamic>? ?? {};
        final name = (student['name']?.toString() ?? '').toLowerCase();
        final email = (student['email']?.toString() ?? '').toLowerCase();
        final status = sub['status']?.toString().toLowerCase() ?? 'active';

        // Check search query
        final matchesSearch = name.contains(query) || email.contains(query);

        // Check status filter
        bool matchesStatus = true;
        if (_statusFilter == 'active') {
          matchesStatus = status == 'active';
        } else if (_statusFilter == 'expired') {
          matchesStatus = status == 'expired';
        } else if (_statusFilter == 'expiring') {
          final expiresAtStr = sub['expiresAt']?.toString();
          if (expiresAtStr != null) {
            final exp = DateTime.tryParse(expiresAtStr);
            if (exp != null) {
              final diff = exp.difference(DateTime.now()).inDays;
              matchesStatus = (status == 'active' || status == 'expiring') && diff >= 0 && diff <= 7;
            } else {
              matchesStatus = false;
            }
          } else {
            matchesStatus = false;
          }
        }

        return matchesSearch && matchesStatus;
      }).toList();
    });
  }

  Future<void> _exportCSV() async {
    if (_allSubscribers.isEmpty) {
      toast.info('No subscribers to export');
      return;
    }

    final StringBuffer buffer = StringBuffer();
    buffer.writeln('Name,Email,Status,Plan,Expires At,Total Paid (INR)');

    for (final sub in _allSubscribers) {
      final student = sub['student'] as Map<String, dynamic>? ?? {};
      final name = student['name']?.toString() ?? 'Student';
      final email = student['email']?.toString() ?? '';
      final status = sub['status']?.toString() ?? 'active';

      final plan = sub['plan'] as Map<String, dynamic>?;
      final planLabel = plan != null
          ? (plan['durationKey'] == 'lifetime' ? 'Lifetime' : plan['durationKey'])
          : 'Custom';

      final expiresAtStr = sub['expiresAt']?.toString();
      final expiresLabel = expiresAtStr != null
          ? DateFormat('yyyy-MM-dd').format(DateTime.parse(expiresAtStr).toLocal())
          : 'Lifetime';

      final totalPaidPaise = double.tryParse(sub['totalPaid']?.toString() ?? '0') ?? 0;
      final totalPaidInr = totalPaidPaise / 100.0;

      buffer.writeln('"$name","$email","$status","$planLabel","$expiresLabel",$totalPaidInr');
    }

    try {
      await Share.share(
        buffer.toString(),
        subject: 'subscribers_course_${widget.courseId}.csv',
        sharePositionOrigin: const Rect.fromLTWH(0, 0, 10, 10),
      );
      toast.success('Roster exported successfully!');
    } catch (e) {
      toast.error('Export failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        elevation: 0.5,
        title: Text(
          'Subscriber Analytics',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => _loadAllData(),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: AuroraBackground(
        child: _loading
            ? const Center(child: Spinner(size: 32))
            : SafeArea(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  children: [
                    // 2x2 Stats Dashboard Grid
                    _buildStatsGrid(isDark),
                    const SizedBox(height: 20),

                    // Revenue Trend Chart Card
                    _buildChartCard(isDark),
                    const SizedBox(height: 20),

                    // Subscriber Roster
                    _buildRosterCard(isDark),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildStatsGrid(bool isDark) {
    final stats = [
      _StatItem(
        label: 'Active Subscribers',
        value: '$_activeCount',
        icon: Icons.people_alt_rounded,
        color: Colors.green,
      ),
      _StatItem(
        label: 'Expiring Soon (≤ 7d)',
        value: '$_expiringSoon',
        icon: Icons.hourglass_empty_rounded,
        color: Colors.amber,
      ),
      _StatItem(
        label: 'Expired (Last 30d)',
        value: '$_expired30Days',
        icon: Icons.cancel_presentation_rounded,
        color: Colors.red,
      ),
      _StatItem(
        label: 'Total Revenue',
        value: '₹${_totalRevenue.toStringAsFixed(0)}',
        icon: Icons.account_balance_wallet_rounded,
        color: Colors.indigo,
      ),
    ];

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.2,
      children: stats,
    );
  }

  Widget _buildChartCard(bool isDark) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Revenue Trend',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Gross monthly earnings (last 6 months)',
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 220,
            child: _trend.isEmpty
                ? Center(
                    child: Text(
                      'No revenue history found',
                      style: GoogleFonts.inter(
                          color: AppColors.textSecondary, fontSize: 13),
                    ),
                  )
                : BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      maxY: _getMaxY(),
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          tooltipBgColor: Colors.black87,
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            return BarTooltipItem(
                              '₹${rod.toY.toStringAsFixed(0)}',
                              GoogleFonts.poppins(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            );
                          },
                        ),
                      ),
                      titlesData: FlTitlesData(
                        show: true,
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (val, meta) {
                              final idx = val.toInt();
                              if (idx >= 0 && idx < _trend.length) {
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    _trend[idx]['month']?.toString() ?? '',
                                    style: GoogleFonts.poppins(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                );
                              }
                              return const SizedBox.shrink();
                            },
                          ),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 36,
                            getTitlesWidget: (val, meta) {
                              return Text(
                                '₹${val.toStringAsFixed(0)}',
                                style: GoogleFonts.poppins(
                                  fontSize: 8.5,
                                  color: AppColors.textSecondary,
                                ),
                              );
                            },
                          ),
                        ),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      barGroups: List.generate(_trend.length, (idx) {
                        final valPaise = double.tryParse(_trend[idx]['revenue']?.toString() ?? '0') ?? 0;
                        final valInr = valPaise / 100.0;
                        return BarChartGroupData(
                          x: idx,
                          barRods: [
                            BarChartRodData(
                              toY: valInr,
                              color: AppColors.primary,
                              width: 14,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(4),
                                topRight: Radius.circular(4),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  double _getMaxY() {
    double maxVal = 100;
    for (final t in _trend) {
      final valPaise = double.tryParse(t['revenue']?.toString() ?? '0') ?? 0;
      final valInr = valPaise / 100.0;
      if (valInr > maxVal) maxVal = valInr;
    }
    return maxVal * 1.15;
  }

  Widget _buildRosterCard(bool isDark) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Subscriber Roster',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              TextButton.icon(
                onPressed: _exportCSV,
                icon: const Icon(Icons.download_rounded, size: 16),
                label: Text(
                  'CSV Export',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Search student...',
              prefixIcon: const Icon(Icons.search, size: 18),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onChanged: (_) => _applyFilters(),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('all', 'All'),
                const SizedBox(width: 6),
                _buildFilterChip('active', 'Active'),
                const SizedBox(width: 6),
                _buildFilterChip('expiring', 'Expiring Soon'),
                const SizedBox(width: 6),
                _buildFilterChip('expired', 'Expired'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_filteredSubscribers.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Text(
                  'No subscribers match filters.',
                  style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _filteredSubscribers.length,
              separatorBuilder: (_, __) => const Divider(height: 16),
              itemBuilder: (_, i) => _buildSubscriberRow(_filteredSubscribers[i], isDark),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String filter, String label) {
    final active = _statusFilter == filter;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ChoiceChip(
      label: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: active ? FontWeight.bold : FontWeight.w500,
          color: active
              ? Colors.white
              : (isDark ? Colors.white70 : AppColors.textPrimary),
        ),
      ),
      selected: active,
      selectedColor: AppColors.primary,
      backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
      onSelected: (val) {
        if (val) {
          setState(() => _statusFilter = filter);
          _applyFilters();
        }
      },
    );
  }

  Widget _buildSubscriberRow(dynamic sub, bool isDark) {
    final student = sub['student'] as Map<String, dynamic>? ?? {};
    final name = student['name']?.toString() ?? 'Student';
    final email = student['email']?.toString() ?? '';
    final status = sub['status']?.toString() ?? 'active';

    final plan = sub['plan'] as Map<String, dynamic>?;
    final planLabel = plan != null
        ? (plan['durationKey'] == 'lifetime' ? 'Lifetime' : plan['durationKey'])
        : 'Custom';

    final expiresAtStr = sub['expiresAt']?.toString();
    final expiresLabel = expiresAtStr != null
        ? DateFormat('yyyy-MM-dd').format(DateTime.parse(expiresAtStr).toLocal())
        : 'Lifetime';

    final totalPaidPaise = double.tryParse(sub['totalPaid']?.toString() ?? '0') ?? 0;
    final totalPaidInr = totalPaidPaise / 100.0;

    return Row(
      children: [
        CircleAvatar(
          backgroundColor: AppColors.primary.withOpacity(0.08),
          child: Text(
            name[0].toUpperCase(),
            style: GoogleFonts.poppins(
                color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              Text(
                email,
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              children: [
                AppBadge(
                  planLabel.toUpperCase(),
                  tone: BadgeTone.info,
                ),
                const SizedBox(width: 4),
                AppBadge(
                  status.toUpperCase(),
                  tone: status == 'active' ? BadgeTone.success : BadgeTone.danger,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Expiry: $expiresLabel',
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 10.5,
              ),
            ),
            Text(
              'Total: ₹${totalPaidInr.toStringAsFixed(0)}',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
                color: const Color(0xFF10B981),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
