import 'dart:typed_data';
import 'dart:ui';
import 'package:dio/dio.dart' as dio;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart' as core;
import '../models/models.dart';
import '../models/assignment_models.dart';
import '../services/auth_provider.dart';
import '../services/courses_api.dart';
import '../services/assignments_api.dart';
import '../services/cloudinary_upload.dart';
import '../services/upload_limits.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/attach_bottom_sheet.dart';
import '../widgets/aurora_background.dart';
import 'file_viewer_page.dart';
import 'submission_review_page.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/toast.dart';
import '../widgets/upload_progress_card.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../services/socket_service.dart';
import '../services/api.dart';

/// Next-gen Google Classroom style assignments dashboard for EduMeet.
class AssignmentsPage extends StatefulWidget {
  final String? initialCourseId;
  const AssignmentsPage({super.key, this.initialCourseId});

  @override
  State<AssignmentsPage> createState() => _AssignmentsPageState();
}

class _AssignmentsPageState extends State<AssignmentsPage> {
  // Student upload states per assignment ID
  final Map<String, UploadState> _uploadStates = {};
  final Map<String, dio.CancelToken> _cancelTokens = {};
  final Map<String, String> _uploadedFileUrls = {};
  final Map<String, String> _uploadedFileNames = {};
  final Map<String, int> _uploadedFileSizes = {};
  final Map<String, bool> _submitSaving = {};
  final Map<String, String?> _selectedFilePaths = {};
  final Map<String, Uint8List?> _selectedFileBytes = {};

  bool _loadingCourses = true;
  bool _loadingAssignments = false;
  bool _uploading = false;
  double _uploadProgress = 0.0;
  int _uploadTotalBytes = 0;
  int _uploadedBytes = 0;

  List<Course> _courses = [];
  Course? _selectedCourse;
  List<Assignment> _assignments = [];

  // Expanded assignment IDs to show submission review rosters for teachers
  final Map<String, bool> _expandedAssignments = {};
  final Map<String, List<Map<String, dynamic>>> _assignmentRosters = {};
  final Map<String, bool> _loadingRosters = {};

  io.Socket? _socket;
  String? _highlightedAssignmentId;
  String? _highlightedStudentId;

  @override
  void initState() {
    super.initState();
    _fetchCourses();
    _setupSocketListeners();
  }

  Future<void> _fetchCourses() async {
    try {
      setState(() {
        _loadingCourses = true;
      });
      final user = Provider.of<AuthProvider>(context, listen: false).user;
      List<Course> list = [];
      if (user?.role == core.Role.teacher) {
        list = await CoursesApi.mineTeaching();
      } else {
        final enrolls = await EnrollmentsApi.library();
        list = enrolls.map((e) => e.course).toList();
      }

      setState(() {
        _courses = list;
        _loadingCourses = false;

        // Auto select initial course if passed via deep link, otherwise select first course
        if (_courses.isNotEmpty) {
          final matched = widget.initialCourseId != null
              ? _courses.firstWhere((c) => c.id == widget.initialCourseId, orElse: () => _courses.first)
              : _courses.first;
          _onCourseSelected(matched);
        }
      });
      _socket?.emit('course:refresh-rooms');
    } catch (e) {
      setState(() => _loadingCourses = false);
      toast.error('Failed to load course workspace: $e');
    }
  }

  Future<void> _onCourseSelected(Course course) async {
    setState(() {
      _selectedCourse = course;
      _assignments = [];
      _expandedAssignments.clear();
      _assignmentRosters.clear();
      _loadingAssignments = true;
    });

    try {
      final list = await AssignmentsApi.list(course.id);
      setState(() {
        _assignments = list;
        _loadingAssignments = false;
      });
    } catch (e) {
      setState(() => _loadingAssignments = false);
      toast.error('Failed to load assignments: $e');
    }
  }

  Future<void> _loadRosterForAssignment(String id) async {
    setState(() => _loadingRosters[id] = true);
    try {
      final details = await AssignmentsApi.getDetail(id);
      setState(() {
        _assignmentRosters[id] = List<Map<String, dynamic>>.from(details['roster'] ?? []);
        _loadingRosters[id] = false;
      });
    } catch (e) {
      setState(() => _loadingRosters[id] = false);
      toast.error('Failed to load student roster: $e');
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _pickAndUploadStudentWork(Assignment asm) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'png'],
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;

    // Validate size (10MB limit)
    const limit = 10 * 1024 * 1024; // 10MB
    if (file.size > limit) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('File is too large. Maximum allowed size is 10MB.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _selectedFilePaths[asm.id] = file.path;
      _selectedFileBytes[asm.id] = file.bytes;
    });

    await _startUploadForAssignment(asm, file.name, file.size);
  }

  Future<void> _startUploadForAssignment(Assignment asm, String name, int size) async {
    final cancelToken = dio.CancelToken();
    setState(() {
      _cancelTokens[asm.id] = cancelToken;
      _uploadStates[asm.id] = UploadState(
        fileName: name,
        fileSize: size,
        bytesSent: 0,
        percent: 0.0,
        status: UploadStatus.preparing,
      );
    });

    try {
      final url = await uploadToCloudinaryUniversal(
        filePath: _selectedFilePaths[asm.id],
        bytes: _selectedFileBytes[asm.id],
        filename: name,
        onStateChange: (state) {
          setState(() {
            _uploadStates[asm.id] = state;
          });
        },
        cancelToken: cancelToken,
      );

      setState(() {
        _uploadedFileUrls[asm.id] = url;
        _uploadedFileNames[asm.id] = name;
        _uploadedFileSizes[asm.id] = size;
      });
    } catch (e) {
      if (e is dio.DioException && dio.CancelToken.isCancel(e)) {
        // Ignored
      } else {
        toast.error('Upload failed: $e');
        setState(() {
          _uploadStates[asm.id] = UploadState(
            fileName: name,
            fileSize: size,
            bytesSent: 0,
            percent: 0.0,
            status: UploadStatus.error,
            error: e.toString(),
          );
        });
      }
    }
  }

  Future<void> _submitStudentWork(Assignment asm) async {
    final url = _uploadedFileUrls[asm.id];
    final name = _uploadedFileNames[asm.id];
    if (url == null || url.isEmpty) return;

    setState(() => _submitSaving[asm.id] = true);
    try {
      await AssignmentsApi.submit(asm.id, url, name ?? 'solution.pdf');
      toast.success('Assignment submitted successfully!');
      _onCourseSelected(_selectedCourse!);
    } catch (e) {
      toast.error('Submission failed: $e');
    } finally {
      setState(() => _submitSaving[asm.id] = false);
    }
  }
  @override
  void dispose() {
    _socket?.off('connect');
    _socket?.off('reconnect');
    _socket?.off('assignment:created');
    _socket?.off('assignment:updated');
    _socket?.off('assignment:deleted');
    _socket?.off('submission:created');
    _socket?.off('submission:replaced');
    _socket?.off('submission:graded');
    super.dispose();
  }

  void _setupSocketListeners() {
    _socket = getSocket();
    
    _socket?.on('connect', (_) {
      _socket?.emit('course:refresh-rooms');
      _silentRefetch();
    });
    _socket?.on('reconnect', (_) {
      _socket?.emit('course:refresh-rooms');
      _silentRefetch();
    });

    _socket?.on('assignment:created', (data) {
      final asm = Assignment.fromJson(asMap(data['assignment']));
      if (_selectedCourse != null && asm.courseId == _selectedCourse!.id && mounted) {
        setState(() {
          if (!_assignments.any((a) => a.id == asm.id)) {
            _assignments.insert(0, asm);
            _highlightedAssignmentId = asm.id;
          }
        });
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && _highlightedAssignmentId == asm.id) {
            setState(() => _highlightedAssignmentId = null);
          }
        });
      }
    });

    _socket?.on('assignment:updated', (data) {
      final asm = Assignment.fromJson(asMap(data['assignment']));
      if (_selectedCourse != null && asm.courseId == _selectedCourse!.id && mounted) {
        setState(() {
          _assignments = _assignments.map((a) => a.id == asm.id ? asm : a).toList();
          _highlightedAssignmentId = asm.id;
        });
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && _highlightedAssignmentId == asm.id) {
            setState(() => _highlightedAssignmentId = null);
          }
        });
      }
    });

    _socket?.on('assignment:deleted', (data) {
      final id = data['assignmentId']?.toString();
      if (id != null && mounted) {
        setState(() {
          _assignments.removeWhere((a) => a.id == id);
        });
      }
    });

    _socket?.on('submission:created', (data) => _handleSubmissionEvent(data));
    _socket?.on('submission:replaced', (data) => _handleSubmissionEvent(data));

    _socket?.on('submission:graded', (data) {
      final assignmentId = data['assignmentId']?.toString();
      final studentId = data['studentId']?.toString();
      if (assignmentId != null && mounted) {
        if (studentId != null) {
          setState(() {
            _highlightedStudentId = studentId;
          });
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted && _highlightedStudentId == studentId) {
              setState(() => _highlightedStudentId = null);
            }
          });
        }
        _refetchSingleAssignment(assignmentId);
      }
    });
  }

  void _handleSubmissionEvent(dynamic data) {
    final assignmentId = data['assignmentId']?.toString();
    final studentId = data['studentId']?.toString();
    if (assignmentId != null && mounted) {
      if (studentId != null) {
        setState(() {
          _highlightedStudentId = studentId;
        });
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && _highlightedStudentId == studentId) {
            setState(() => _highlightedStudentId = null);
          }
        });
      }
      _refetchSingleAssignment(assignmentId);
    }
  }

  Future<void> _refetchSingleAssignment(String assignmentId) async {
    try {
      final details = await AssignmentsApi.getDetail(assignmentId);
      final updatedAsm = Assignment.fromJson(asMap(details['assignment']));
      if (mounted) {
        setState(() {
          _assignments = _assignments.map((a) => a.id == assignmentId ? updatedAsm : a).toList();
          if (_expandedAssignments[assignmentId] == true) {
            _assignmentRosters[assignmentId] = List<Map<String, dynamic>>.from(details['roster'] ?? []);
          }
          _highlightedAssignmentId = assignmentId;
        });
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && _highlightedAssignmentId == assignmentId) {
            setState(() => _highlightedAssignmentId = null);
          }
        });
      }
    } catch (e) {
      print('Failed to refetch single assignment: $e');
    }
  }

  void _silentRefetch() {
    if (_selectedCourse != null && mounted) {
      _onCourseSelected(_selectedCourse!);
    }
  }
  void _showFileTooLargeDialog(int fileBytes) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B)),
          const SizedBox(width: 8),
          Text('File Too Large', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        ]),
        content: Text(
          fileTooLargeMessage(fileBytes),
          style: GoogleFonts.inter(fontSize: 14),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _openFileUrl(String? url, [String? filename]) async {
    if (url == null || url.isEmpty) {
      toast.error('No attached file url.');
      return;
    }
    final name = filename ?? url.split('/').last.split('?').first;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FileViewerPage(url: url, fileName: name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isTeacher = user.role == core.Role.teacher;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        title: const Text('Assignments Board'),
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
          tooltip: 'Back',
        ),
        actions: [
          if (_selectedCourse != null)
            Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _selectedCourse!.title,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF6366F1),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: isTeacher && _selectedCourse != null
          ? Container(
              decoration: BoxDecoration(
                gradient: kBrandGradient,
                shape: BoxShape.circle,
              ),
              child: FloatingActionButton(
                onPressed: () async {
                  final result = await context.push<bool>(
                    '/teacher/assignments/create?courseId=${_selectedCourse!.id}',
                  );
                  if (result == true) {
                    _onCourseSelected(_selectedCourse!);
                  }
                },
                backgroundColor: Colors.transparent,
                elevation: 0,
                child: const Icon(Icons.add, color: Colors.white),
              ),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            // Dropdown Selector workspace row with bottom hairline
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF161B2E) : Colors.white,
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    'Workspace:',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF6366F1),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _loadingCourses
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : _courses.isEmpty
                            ? Text(
                                'No courses found.',
                                style: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.white60 : AppColors.ink500),
                              )
                            : DropdownButtonHideUnderline(
                                child: DropdownButton<Course>(
                                  value: _selectedCourse,
                                  isExpanded: true,
                                  icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                                  dropdownColor: isDark ? const Color(0xFF161B2E) : Colors.white,
                                  items: _courses.map((Course c) {
                                    return DropdownMenuItem<Course>(
                                      value: c,
                                      child: Text(
                                        c.title,
                                        style: GoogleFonts.poppins(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (newValue) {
                                    if (newValue != null) {
                                      _onCourseSelected(newValue);
                                    }
                                  },
                                ),
                              ),
                  ),
                ],
              ),
            ),
            
            // Content
            Expanded(
              child: _loadingAssignments
                  ? const Center(child: CircularProgressIndicator())
                  : _assignments.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'No assignments found in this workspace.',
                              style: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.white60 : AppColors.ink500),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _assignments.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 16),
                          itemBuilder: (ctx, index) {
                            final asm = _assignments[index];
                            final now = DateTime.now();
                            final isOverdue = now.isAfter(asm.deadline);

                            // Determine status badge info
                            String badgeLabel = 'Not submitted';
                            BadgeTone badgeTone = BadgeTone.brand;

                            if (isTeacher) {
                              badgeLabel = '${asm.submittedCount}/${asm.enrolledCount} Sub';
                              badgeTone = BadgeTone.info;
                            } else {
                              if (asm.submissions.isNotEmpty) {
                                final sub = asm.submissions.first;
                                badgeLabel = sub.status == 'graded' ? 'Graded' : 'Submitted';
                                badgeTone = sub.status == 'graded' ? BadgeTone.success : BadgeTone.info;
                              } else {
                                if (isOverdue) {
                                  badgeLabel = 'Missing';
                                  badgeTone = BadgeTone.danger;
                                }
                              }
                            }

                            final isExpanded = _expandedAssignments[asm.id] == true;

                            final isHighlighted = _highlightedAssignmentId == asm.id;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              decoration: BoxDecoration(
                                color: isHighlighted
                                    ? const Color(0xFF6366F1).withAlpha(50)
                                    : (isDark ? const Color(0xFF1E243A) : const Color(0xFFF8FAFF)),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isHighlighted
                                      ? const Color(0xFF6366F1)
                                      : (isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
                                  width: isHighlighted ? 2.5 : 1.5,
                                ),
                              ),
                              child: Theme(
                                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                                child: ExpansionTile(
                                  initiallyExpanded: isExpanded,
                                  onExpansionChanged: (val) {
                                    setState(() {
                                      _expandedAssignments[asm.id] = val;
                                    });
                                    if (val && isTeacher) {
                                      _loadRosterForAssignment(asm.id);
                                    }
                                  },
                                  title: Padding(
                                    padding: const EdgeInsets.only(top: 8.0),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            asm.title,
                                            style: GoogleFonts.poppins(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                              color: isDark ? Colors.white : AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        AppBadge(
                                          badgeLabel,
                                          tone: badgeTone,
                                        ),
                                      ],
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          asm.instructions,
                                          style: GoogleFonts.poppins(fontSize: 12.5, color: isDark ? Colors.white70 : AppColors.ink600),
                                        ),
                                        const SizedBox(height: 8),
                                        Builder(
                                          builder: (context) {
                                            final difference = asm.deadline.difference(DateTime.now());
                                            String timeRemainingStr;
                                            if (difference.isNegative) {
                                              timeRemainingStr = 'Overdue';
                                            } else {
                                              final days = difference.inDays;
                                              final hours = difference.inHours % 24;
                                              final minutes = difference.inMinutes % 60;
                                              if (days > 0) {
                                                timeRemainingStr = '${days}d ${hours}h left';
                                              } else if (hours > 0) {
                                                timeRemainingStr = '${hours}h ${minutes}m left';
                                              } else {
                                                timeRemainingStr = '${minutes}m left';
                                              }
                                            }
                                            return Wrap(
                                              spacing: 14,
                                              runSpacing: 6,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              children: [
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(Icons.timer_outlined, size: 14, color: isOverdue ? const Color(0xFFEF4444) : const Color(0xFF6366F1)),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      'Due: ${asm.deadline.day}/${asm.deadline.month}/${asm.deadline.year} at ${asm.deadline.hour.toString().padLeft(2, '0')}:${asm.deadline.minute.toString().padLeft(2, '0')} ($timeRemainingStr)',
                                                      style: GoogleFonts.poppins(
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.bold,
                                                        color: isOverdue ? const Color(0xFFEF4444) : const Color(0xFF6366F1),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.star_outline_rounded, size: 14, color: Color(0xFF6366F1)),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      '${asm.maxMarks} Marks',
                                                      style: GoogleFonts.poppins(
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.bold,
                                                        color: const Color(0xFF6366F1),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            );
                                          }
                                        ),
                                      ],
                                    ),
                                  ),
                                  children: [
                                    const Divider(height: 1),
                                    Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          // Questions Download Link
                                          if (asm.attachmentUrl != null && asm.attachmentUrl!.isNotEmpty)
                                            Row(
                                              children: [
                                                const Icon(Icons.attachment_rounded, size: 16, color: Color(0xFF6366F1)),
                                                const SizedBox(width: 8),
                                                Flexible(
                                                  child: TextButton(
                                                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                                                    onPressed: () => _openFileUrl(asm.attachmentUrl),
                                                    child: Text(
                                                      asm.attachmentName ?? 'Download Questions Template',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(fontSize: 12.5, decoration: TextDecoration.underline),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            )
                                          else
                                            const Text('No attachment template uploaded.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                          const SizedBox(height: 16),                                          // Student Section
                                          if (!isTeacher) ...[
                                            const Divider(),
                                            const SizedBox(height: 12),
                                            if (asm.submissions.isNotEmpty) ...[
                                              // Read-only Submitted View
                                              Container(
                                                padding: const EdgeInsets.all(14),
                                                decoration: BoxDecoration(
                                                  color: isDark ? const Color(0xFF1E293B).withOpacity(0.4) : const Color(0xFFF8FAFC),
                                                  borderRadius: BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                                                  ),
                                                ),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 18),
                                                        const SizedBox(width: 8),
                                                        Text(
                                                          'Submitted ✓',
                                                          style: GoogleFonts.poppins(
                                                            fontSize: 13,
                                                            fontWeight: FontWeight.bold,
                                                            color: const Color(0xFF10B981),
                                                          ),
                                                        ),
                                                        if (asm.submissions.first.isLate) ...[
                                                          const SizedBox(width: 8),
                                                          const AppBadge('LATE', tone: BadgeTone.danger),
                                                        ],
                                                      ],
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      'Submitted on ${DateFormat('dd MMM yyyy, hh:mm a').format(asm.submissions.first.submittedAt.toLocal())}',
                                                      style: GoogleFonts.poppins(
                                                        fontSize: 11.5,
                                                        color: isDark ? Colors.white60 : AppColors.ink500,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 12),
                                                    InkWell(
                                                      onTap: () => _openFileUrl(asm.submissions.first.fileUrl, asm.submissions.first.fileName),
                                                      child: Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                        decoration: BoxDecoration(
                                                          color: isDark ? const Color(0xFF0F172A) : Colors.white,
                                                          borderRadius: BorderRadius.circular(8),
                                                          border: Border.all(
                                                            color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                                                          ),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            const Icon(Icons.insert_drive_file_rounded, size: 16, color: Color(0xFF6366F1)),
                                                            const SizedBox(width: 8),
                                                            Flexible(
                                                              child: Text(
                                                                asm.submissions.first.fileName,
                                                                maxLines: 1,
                                                                overflow: TextOverflow.ellipsis,
                                                                style: GoogleFonts.inter(
                                                                  fontSize: 12.5,
                                                                  fontWeight: FontWeight.w600,
                                                                  color: isDark ? Colors.white : AppColors.textPrimary,
                                                                  decoration: TextDecoration.underline,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 12),
                                              // Grade Info
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                    asm.submissions.first.status == 'graded'
                                                        ? 'Score: ${asm.submissions.first.grade} / ${asm.maxMarks}'
                                                        : 'Status: Pending Grading',
                                                    style: GoogleFonts.poppins(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 13.5,
                                                      color: const Color(0xFF10B981),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              if (asm.submissions.first.feedback != null && asm.submissions.first.feedback!.isNotEmpty) ...[
                                                const SizedBox(height: 10),
                                                Container(
                                                  padding: const EdgeInsets.all(12),
                                                  width: double.infinity,
                                                  decoration: BoxDecoration(
                                                    color: isDark ? const Color(0xFF1A1F30) : const Color(0xFFF1F5F9),
                                                    borderRadius: BorderRadius.circular(8),
                                                    border: Border.all(color: isDark ? const Color(0xFF2E334D) : const Color(0xFFE2E8F0)),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        'Teacher Feedback:',
                                                        style: GoogleFonts.poppins(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF6366F1)),
                                                      ),
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        asm.submissions.first.feedback!,
                                                        style: GoogleFonts.poppins(fontSize: 12, fontStyle: FontStyle.italic),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ] else ...[
                                              // Pending Upload and Submission View
                                              if (isOverdue) ...[
                                                Text(
                                                  'Overdue - submissions locked',
                                                  style: GoogleFonts.poppins(fontSize: 12, fontStyle: FontStyle.italic, color: const Color(0xFFEF4444)),
                                                ),
                                              ] else ...[
                                                // Upload Area or progress
                                                Builder(
                                                  builder: (context) {
                                                    final state = _uploadStates[asm.id];
                                                    final fileUrl = _uploadedFileUrls[asm.id];

                                                    if (state == null && fileUrl == null) {
                                                      // Dashed Upload Zone
                                                      return GestureDetector(
                                                        onTap: () => _pickAndUploadStudentWork(asm),
                                                        child: Container(
                                                          height: 100,
                                                          width: double.infinity,
                                                          child: CustomPaint(
                                                            painter: _DashedBorderPainter(
                                                              color: isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1),
                                                            ),
                                                            child: Column(
                                                              mainAxisAlignment: MainAxisAlignment.center,
                                                              children: [
                                                                const Icon(Icons.cloud_upload_outlined, size: 28, color: Color(0xFF6366F1)),
                                                                const SizedBox(height: 6),
                                                                Text(
                                                                  'Attach your work (PDF, DOC, images · max 10MB)',
                                                                  style: GoogleFonts.inter(
                                                                    fontSize: 12,
                                                                    fontWeight: FontWeight.w500,
                                                                    color: isDark ? Colors.white60 : AppColors.ink500,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      );
                                                    }

                                                    if (state != null &&
                                                        (state.status == UploadStatus.preparing ||
                                                         state.status == UploadStatus.uploading ||
                                                         state.status == UploadStatus.processing ||
                                                         state.status == UploadStatus.error)) {
                                                      return UploadProgressCard(
                                                        state: state,
                                                        onCancel: () {
                                                          _cancelTokens[asm.id]?.cancel();
                                                          setState(() {
                                                            _uploadStates.remove(asm.id);
                                                            _uploadedFileUrls.remove(asm.id);
                                                            _uploadedFileNames.remove(asm.id);
                                                            _uploadedFileSizes.remove(asm.id);
                                                          });
                                                        },
                                                        onRetry: () => _startUploadForAssignment(
                                                          asm,
                                                          state.fileName,
                                                          state.fileSize,
                                                        ),
                                                      );
                                                    }

                                                    if (fileUrl != null) {
                                                      // File Chip
                                                      return Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                                        decoration: BoxDecoration(
                                                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                                                          borderRadius: BorderRadius.circular(10),
                                                          border: Border.all(
                                                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                                                          ),
                                                        ),
                                                        child: Row(
                                                          children: [
                                                            const Icon(Icons.insert_drive_file_rounded, color: Color(0xFF6366F1), size: 20),
                                                            const SizedBox(width: 10),
                                                            Expanded(
                                                              child: Column(
                                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                                children: [
                                                                  Text(
                                                                    _uploadedFileNames[asm.id] ?? 'solution.pdf',
                                                                    maxLines: 1,
                                                                    overflow: TextOverflow.ellipsis,
                                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                                                  ),
                                                                  const SizedBox(height: 2),
                                                                  Text(
                                                                    _formatSize(_uploadedFileSizes[asm.id] ?? 0),
                                                                    style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : AppColors.ink500),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                            IconButton(
                                                              icon: const Icon(Icons.close_rounded, size: 18),
                                                              onPressed: () {
                                                                setState(() {
                                                                  _uploadStates.remove(asm.id);
                                                                  _uploadedFileUrls.remove(asm.id);
                                                                  _uploadedFileNames.remove(asm.id);
                                                                  _uploadedFileSizes.remove(asm.id);
                                                                });
                                                              },
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    }

                                                    return const SizedBox();
                                                  },
                                                ),
                                                const SizedBox(height: 16),
                                                // Submit Button Row
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.end,
                                                  children: [
                                                    _submitSaving[asm.id] == true
                                                        ? const CircularProgressIndicator()
                                                        : AppButton(
                                                            size: ButtonSize.sm,
                                                            variant: _uploadedFileUrls[asm.id] != null
                                                                ? ButtonVariant.confirm
                                                                : ButtonVariant.primary,
                                                            onPressed: _uploadedFileUrls[asm.id] != null
                                                                ? () => _submitStudentWork(asm)
                                                                : null,
                                                            child: const Text('Submit Work'),
                                                          ),
                                                  ],
                                                ),
                                              ],
                                            ],
                                          ]

                                          // Teacher Section: Student Submissions Roster list
                                          else ...[
                                            const Divider(),
                                            const SizedBox(height: 10),
                                            Text(
                                              'Enrolled Submissions List:',
                                              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF6366F1)),
                                            ),
                                            const SizedBox(height: 8),
                                            if (_loadingRosters[asm.id] == true)
                                              const Center(child: CircularProgressIndicator())
                                            else if (_assignmentRosters[asm.id] == null || _assignmentRosters[asm.id]!.isEmpty)
                                              const Text('No submissions roster available.', style: TextStyle(fontSize: 12, color: Colors.grey))
                                            else
                                              ListView.separated(
                                                shrinkWrap: true,
                                                physics: const NeverScrollableScrollPhysics(),
                                                itemCount: _assignmentRosters[asm.id]!.length,
                                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                                itemBuilder: (ctx, subIndex) {
                                                  final item = _assignmentRosters[asm.id]![subIndex];
                                                  final studentMap = item['student'] as Map;
                                                  final sub = item['submission'] as Submission?;

                                                  String subStatus = 'Missing';
                                                  Color statusColor = Colors.red;
                                                  if (sub != null) {
                                                    if (sub.status == 'graded') {
                                                      subStatus = 'Graded (${sub.grade}/${asm.maxMarks})';
                                                      statusColor = const Color(0xFF10B981);
                                                    } else {
                                                      subStatus = 'Submitted';
                                                      statusColor = const Color(0xFFF59E0B);
                                                    }
                                                  }
                                                  final isStudentHighlighted = _highlightedStudentId == studentMap['id']?.toString();
                                                  return InkWell(
                                                    onTap: sub == null ? null : () async {
                                                      final res = await Navigator.push(
                                                        context,
                                                        MaterialPageRoute(
                                                          builder: (_) => SubmissionReviewPage(
                                                            submission: sub,
                                                            maxMarks: asm.maxMarks,
                                                            studentName: studentMap['name']?.toString() ?? 'Student',
                                                          ),
                                                        ),
                                                      );
                                                      if (res == true) {
                                                        _loadRosterForAssignment(asm.id);
                                                      }
                                                    },
                                                    child: AnimatedContainer(
                                                      duration: const Duration(milliseconds: 300),
                                                      padding: const EdgeInsets.all(10),
                                                      decoration: BoxDecoration(
                                                        color: isStudentHighlighted
                                                            ? const Color(0xFF6366F1).withAlpha(50)
                                                            : (isDark ? const Color(0xFF161B2E) : Colors.white),
                                                        borderRadius: BorderRadius.circular(10),
                                                        border: Border.all(
                                                          color: isStudentHighlighted
                                                              ? const Color(0xFF6366F1)
                                                              : (isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
                                                          width: isStudentHighlighted ? 2.0 : 1.0,
                                                        ),
                                                      ),
                                                      child: Row(
                                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                        children: [
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment: CrossAxisAlignment.start,
                                                              children: [
                                                                Text(
                                                                  studentMap['name']?.toString() ?? 'Student',
                                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                                ),
                                                                Row(
                                                                  children: [
                                                                    Text(
                                                                      subStatus,
                                                                      style: TextStyle(fontSize: 11, color: statusColor, fontWeight: FontWeight.bold),
                                                                    ),
                                                                    if (sub != null && sub.isLate) ...[
                                                                      const SizedBox(width: 6),
                                                                      const AppBadge('LATE', tone: BadgeTone.danger),
                                                                    ],
                                                                  ],
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          if (sub != null) ...[
                                                            IconButton(
                                                              icon: const Icon(Icons.download_rounded, size: 18),
                                                              tooltip: 'Download Solution',
                                                              onPressed: () => _openFileUrl(sub.fileUrl, sub.fileName),
                                                            ),
                                                            IconButton(
                                                              icon: const Icon(Icons.rate_review_rounded, size: 18),
                                                              color: const Color(0xFF6366F1),
                                                              tooltip: 'Grade & Feedback',
                                                              onPressed: () async {
                                                                final res = await Navigator.push(
                                                                  context,
                                                                  MaterialPageRoute(
                                                                    builder: (_) => SubmissionReviewPage(
                                                                      submission: sub,
                                                                      maxMarks: asm.maxMarks,
                                                                      studentName: studentMap['name']?.toString() ?? 'Student',
                                                                    ),
                                                                  ),
                                                                );
                                                                if (res == true) {
                                                                  _loadRosterForAssignment(asm.id);
                                                                }
                                                              },
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                          ],
                                        ],
                                      ),
                                    )
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;

  _DashedBorderPainter({
    this.color = Colors.grey,
    this.strokeWidth = 1.5,
    this.gap = 5.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final RRect rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      const Radius.circular(12),
    );

    final Path path = Path()..addRRect(rrect);
    final Path dashPath = Path();

    double distance = 0.0;
    for (final PathMetric measurePath in path.computeMetrics()) {
      while (distance < measurePath.length) {
        dashPath.addPath(
          measurePath.extractPath(distance, distance + gap),
          Offset.zero,
        );
        distance += gap * 2;
      }
    }
    canvas.drawPath(dashPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
