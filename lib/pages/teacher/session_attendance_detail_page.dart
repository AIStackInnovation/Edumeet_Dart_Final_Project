import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart';
import '../../models/attendance_models.dart';
import '../../services/attendance_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/navbar.dart';
import '../../widgets/particle_background.dart';
import '../../widgets/toast.dart';

class SessionAttendanceDetailPage extends StatefulWidget {
  final String sessionId;
  final String sessionTitle;
  final String sessionDate;

  const SessionAttendanceDetailPage({
    super.key,
    required this.sessionId,
    required this.sessionTitle,
    required this.sessionDate,
  });

  @override
  State<SessionAttendanceDetailPage> createState() => _SessionAttendanceDetailPageState();
}

class _SessionAttendanceDetailPageState extends State<SessionAttendanceDetailPage> {
  bool _loading = true;
  bool _error = false;
  AttendanceSession? _attendanceData;
  final Map<String, bool> _expandedRecords = {};

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    setState(() {
      _loading = true;
      _error = false;
      _attendanceData = null;
      _expandedRecords.clear();
    });

    try {
      final data = await AttendanceApi.getLectureAttendance(widget.sessionId);
      setState(() {
        _attendanceData = data;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = true;
      });
      toast.error('Failed to load session details: $e');
    }
  }

  Future<void> _exportCSV() async {
    final urlStr = AttendanceApi.getExportUrl(widget.sessionId);
    final uri = Uri.parse(urlStr);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        toast.error('Could not open download link.');
      }
    } catch (e) {
      toast.error('Error: $e');
    }
  }

  String _formatDuration(int sec) {
    if (sec <= 0) return '0 mins';
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    if (h > 0) {
      return '$h hr $m mins';
    }
    return '$m mins';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.sizeOf(context).width < 900;

    // Check if empty state: every student is Absent and has N/A as first check-in
    final hasNoData = _attendanceData != null &&
        (_attendanceData!.roster.isEmpty ||
            _attendanceData!.roster.every((r) => r.status == 'Absent' && r.firstIn == 'N/A'));

    return AppScaffold(
      body: AuroraBackground(
        child: ParticleBackground(
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 24, vertical: isMobile ? 16 : 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: GlassCard(
                  padding: EdgeInsets.all(isMobile ? 12 : 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_rounded),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.sessionTitle,
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    color: isDark ? Colors.white : AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  widget.sessionDate.isNotEmpty ? widget.sessionDate : 'Interactive Live Session',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 16),

                      if (_loading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (_error)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(40),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.error_outline_rounded, color: Colors.red, size: 40),
                                const SizedBox(height: 12),
                                Text(
                                  'Failed to load attendance logs.',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white70 : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                AppButton(
                                  size: ButtonSize.sm,
                                  onPressed: _fetchDetails,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (hasNoData)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF6366F1).withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.hourglass_empty_rounded,
                                    size: 48,
                                    color: Color(0xFF6366F1),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  'No attendance data for this session yet.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.poppins(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Auto attendance will be recorded from your next live session onwards.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: isDark ? Colors.white54 : AppColors.ink500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (_attendanceData != null) ...[
                        // Summary Header Metrics Row
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final boxWidth = (constraints.maxWidth - 24) / 3;
                            return Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                _buildSummaryBox(
                                  title: 'Session Duration',
                                  value: _formatDuration(_attendanceData!.sessionDurationSec),
                                  icon: Icons.timer,
                                  isDark: isDark,
                                  width: isMobile ? double.infinity : boxWidth,
                                ),
                                _buildSummaryBox(
                                  title: 'Enrolled Present',
                                  value: '${_attendanceData!.presentCount} / ${_attendanceData!.enrolledCount}',
                                  icon: Icons.people_alt_rounded,
                                  isDark: isDark,
                                  width: isMobile ? double.infinity : boxWidth,
                                ),
                                _buildSummaryBox(
                                  title: 'Avg. Attendance',
                                  value: '${_attendanceData!.avgAttendanceRate}%',
                                  icon: Icons.analytics_rounded,
                                  isDark: isDark,
                                  width: isMobile ? double.infinity : boxWidth,
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 28),

                        // Section Title & CSV Export Button
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Attendance Worksheet',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: isDark ? Colors.white : AppColors.textPrimary,
                                ),
                              ),
                            ),
                            AppButton(
                              icon: Icons.download_rounded,
                              size: ButtonSize.sm,
                              onPressed: _exportCSV,
                              child: const Text('Export CSV'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Student worksheet table/list
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _attendanceData!.roster.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (ctx, index) {
                            final r = _attendanceData!.roster[index];
                            final isExpanded = _expandedRecords[r.student.id] == true;

                            // Colors based on Status
                            Color statusColor;
                            switch (r.status) {
                              case 'Present':
                                statusColor = const Color(0xFF10B981);
                                break;
                              case 'Partial':
                                statusColor = const Color(0xFFF59E0B);
                                break;
                              default:
                                statusColor = const Color(0xFFEF4444);
                            }

                            return Container(
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E243A) : const Color(0xFFF8FAFF),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0),
                                  width: 1,
                                ),
                              ),
                              child: Theme(
                                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                                child: ExpansionTile(
                                  initiallyExpanded: isExpanded,
                                  onExpansionChanged: (val) {
                                    setState(() {
                                      _expandedRecords[r.student.id] = val;
                                    });
                                  },
                                  leading: CircleAvatar(
                                    backgroundColor: const Color(0xFF6366F1).withOpacity(0.1),
                                    radius: 18,
                                    child: Text(
                                      r.student.name.isNotEmpty ? r.student.name[0] : 'S',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF6366F1),
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    r.student.name,
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: isDark ? Colors.white : AppColors.textPrimary,
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Wrap(
                                      spacing: 12,
                                      runSpacing: 4,
                                      children: [
                                        Text('IN: ${r.firstIn}', style: const TextStyle(fontSize: 10.5)),
                                        Text('OUT: ${r.lastOut}', style: const TextStyle(fontSize: 10.5)),
                                        Text('Out count: ${r.timesLeft}', style: const TextStyle(fontSize: 10.5)),
                                      ],
                                    ),
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${r.totalTimeMins} mins (${r.attendancePct}%)',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12.5,
                                          color: isDark ? Colors.white70 : AppColors.ink700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: statusColor.withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          r.status,
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 9.5,
                                            color: statusColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  children: [
                                    const Divider(height: 1),
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Detailed Attendance Cycles:',
                                            style: GoogleFonts.poppins(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: const Color(0xFF6366F1),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          if (r.cycles.isEmpty)
                                            Text(
                                              'No active joins detected.',
                                              style: GoogleFonts.poppins(fontSize: 11.5, color: Colors.grey),
                                            )
                                          else
                                            ...r.cycles.map((c) => Padding(
                                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                                  child: Row(
                                                    children: [
                                                      const Icon(Icons.circle_notifications_rounded, size: 14, color: Color(0xFF6366F1)),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        c.label,
                                                        style: GoogleFonts.poppins(
                                                          fontSize: 11.5,
                                                          color: isDark ? Colors.white70 : AppColors.textPrimary,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                )),
                                        ],
                                      ),
                                    )
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryBox({
    required String title,
    required String value,
    required IconData icon,
    required bool isDark,
    required double width,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E243A) : const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF6366F1), size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500,
                  ),
                ),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : AppColors.textPrimary,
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
