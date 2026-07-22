import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/models.dart';
import '../../models/attendance_models.dart';
import '../../services/attendance_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/navbar.dart';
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
  State<SessionAttendanceDetailPage> createState() =>
      _SessionAttendanceDetailPageState();
}

class _SessionAttendanceDetailPageState
    extends State<SessionAttendanceDetailPage> {
  bool _loading = true;
  bool _error = false;
  bool _exporting = false;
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
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await AttendanceApi.downloadAttendanceCSV(
        courseId: _attendanceData?.courseId ?? '',
        lectureId: widget.sessionId,
      );

      // Build filename matching backend pattern
      final now = DateTime.now();
      final dateStr = '${now.year}-${now.month.toString().padLeft(2,'0')}-${now.day.toString().padLeft(2,'0')}';
      final safeTitle = widget.sessionTitle.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
      final filename = 'attendance_${safeTitle}_$dateStr.csv';

      // Write to a temp file
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$filename');
      await file.writeAsBytes(bytes, flush: true);

      if (bytes.length <= 3) {
        // Header-only (BOM + header row only means no data rows)
        toast.info('No attendance records for the selected session.');
      }

      // Open native share sheet
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'text/csv', name: filename)],
        subject: filename,
      );

      if (mounted) toast.success('Attendance exported ✓');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            content: Text('Export failed: $e', style: const TextStyle(color: Colors.white)),
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _exportCSV,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _formatDuration(int sec) {
    if (sec <= 0) return '0 mins';
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    if (h > 0) return '$h hr $m mins';
    return '$m mins';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.sizeOf(context).width < 900;

    final hasNoData = _attendanceData != null &&
        (_attendanceData!.roster.isEmpty ||
            _attendanceData!.roster
                .every((r) => r.status == 'Absent' && r.firstIn == 'N/A'));

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: kBrandGradient,
          ),
        ),
        foregroundColor: Colors.white,
        leading: const BackButton(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              widget.sessionTitle,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            Text(
              widget.sessionDate.isNotEmpty
                  ? widget.sessionDate
                  : 'Interactive Live Session',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: AuroraBackground(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ── Scrollable body ─────────────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 12 : 24,
                  vertical: 20,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                              padding:
                                  const EdgeInsets.all(40),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                      Icons.error_outline_rounded,
                                      color: Colors.red,
                                      size: 40),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Failed to load attendance logs.',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryTextOf(context),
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
                              padding: const EdgeInsets.symmetric(
                                  vertical: 48, horizontal: 16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary
                                          .withAlpha(25),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.hourglass_empty_rounded,
                                      size: 48,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'No attendance data for this session yet.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryTextOf(context),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Auto attendance will be recorded from your next live session onwards.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.secondaryTextOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (_attendanceData != null) ...[
                          // ── Summary metrics ────────────────────────
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final boxWidth =
                                  (constraints.maxWidth - 24) / 3;
                              return Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  _buildSummaryBox(
                                    title: 'Session Duration',
                                    value: _formatDuration(
                                        _attendanceData!.sessionDurationSec),
                                    icon: Icons.timer,
                                    width: isMobile
                                        ? double.infinity
                                        : boxWidth,
                                  ),
                                  _buildSummaryBox(
                                    title: 'Enrolled Present',
                                    value:
                                        '${_attendanceData!.presentCount} / ${_attendanceData!.enrolledCount}',
                                    icon: Icons.people_alt_rounded,
                                    width: isMobile
                                        ? double.infinity
                                        : boxWidth,
                                  ),
                                  _buildSummaryBox(
                                    title: 'Avg. Attendance',
                                    value:
                                        '${_attendanceData!.avgAttendanceRate}%',
                                    icon: Icons.analytics_rounded,
                                    width: isMobile
                                        ? double.infinity
                                        : boxWidth,
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 24),

                          // ── Header + export ────────────────────────
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Attendance Worksheet',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: AppColors.primaryTextOf(context),
                                ),
                              ),
                              AppButton(
                                icon: _exporting ? null : Icons.download_rounded,
                                size: ButtonSize.sm,
                                loading: _exporting,
                                onPressed: _exporting ? null : _exportCSV,
                                child: Text(_exporting ? 'Exporting…' : 'Export CSV'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // ── Roster list ────────────────────────────
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _attendanceData!.roster.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (ctx, index) {
                              final r = _attendanceData!.roster[index];
                              final isExpanded =
                                  _expandedRecords[r.student.id] == true;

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
                                  color: AppColors.surfaceOf(context),
                                  borderRadius: BorderRadius.circular(
                                      AppRadius.lg),
                                  border: Border.all(
                                      color: AppColors.borderOf(context)),
                                  boxShadow: AppShadows.card,
                                ),
                                child: Theme(
                                  data: Theme.of(context).copyWith(
                                      dividerColor: Colors.transparent),
                                  child: ExpansionTile(
                                    initiallyExpanded: isExpanded,
                                    onExpansionChanged: (val) {
                                      setState(() {
                                        _expandedRecords[r.student.id] =
                                            val;
                                      });
                                    },
                                    leading: CircleAvatar(
                                      backgroundColor: AppColors.primary
                                          .withAlpha(25),
                                      radius: 18,
                                      child: Text(
                                        r.student.name.isNotEmpty
                                            ? r.student.name[0]
                                            : 'S',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      r.student.name,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        color: isDark
                                            ? Colors.white
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Wrap(
                                        spacing: 12,
                                        runSpacing: 4,
                                        children: [
                                          Text('IN: ${r.firstIn}',
                                              style: const TextStyle(
                                                  fontSize: 10.5)),
                                          Text('OUT: ${r.lastOut}',
                                              style: const TextStyle(
                                                  fontSize: 10.5)),
                                          Text('Out count: ${r.timesLeft}',
                                              style: const TextStyle(
                                                  fontSize: 10.5)),
                                        ],
                                      ),
                                    ),
                                    trailing: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '${r.totalTimeMins} mins (${r.attendancePct}%)',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12,
                                            color: AppColors.primaryTextOf(
                                                context),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Container(
                                          padding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 2),
                                          decoration: BoxDecoration(
                                            color:
                                                statusColor.withAlpha(30),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            r.status,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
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
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'ATTENDANCE CYCLES',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.primary,
                                                letterSpacing: 1.2,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            if (r.cycles.isEmpty)
                                              Text(
                                                'No active joins detected.',
                                                style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: AppColors
                                                        .secondaryTextOf(
                                                            context)),
                                              )
                                            else
                                              ...r.cycles.map((c) =>
                                                  Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        vertical: 4),
                                                    child: Row(
                                                      children: [
                                                        const Icon(
                                                          Icons.circle_notifications_rounded,
                                                          size: 14,
                                                          color: AppColors.primary,
                                                        ),
                                                        const SizedBox(
                                                            width: 8),
                                                        Expanded(
                                                          child: Text(
                                                            c.label,
                                                            style: TextStyle(
                                                              fontSize: 11.5,
                                                              color: AppColors
                                                                  .primaryTextOf(
                                                                      context),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  )),
                                          ],
                                        ),
                                      ),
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
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryBox({
    required String title,
    required String value,
    required IconData icon,
    required double width,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderOf(context)),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondaryTextOf(context),
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryTextOf(context),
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
