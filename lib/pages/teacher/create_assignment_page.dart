import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart' as dio;

import '../../models/models.dart' as core;
import '../../services/courses_api.dart';
import '../../services/assignments_api.dart';
import '../../services/cloudinary_upload.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/upload_progress_card.dart';
import '../../widgets/toast.dart';

class CreateAssignmentPage extends StatefulWidget {
  final String courseId;
  const CreateAssignmentPage({super.key, required this.courseId});

  @override
  State<CreateAssignmentPage> createState() => _CreateAssignmentPageState();
}

class _CreateAssignmentPageState extends State<CreateAssignmentPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();
  
  int _maxMarks = 100;
  DateTime _deadline = DateTime.now().add(const Duration(days: 2));
  bool _allowLate = true;
  
  String _courseTitle = 'Loading...';
  bool _isPublishing = false;
  bool _publishedSuccess = false;
  bool _hasChanges = false;

  // File Upload states
  UploadState? _uploadState;
  dio.CancelToken? _cancelToken;
  String? _uploadedUrl;
  String? _uploadedName;
  int? _uploadedSize;
  String? _pickedPath;
  Uint8List? _pickedBytes;

  @override
  void initState() {
    super.initState();
    _titleCtrl.addListener(_onFieldChanged);
    _instructionsCtrl.addListener(_onFieldChanged);
    _fetchCourse();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _instructionsCtrl.dispose();
    _cancelToken?.cancel('Page closed');
    super.dispose();
  }

  void _onFieldChanged() {
    if (!_hasChanges) {
      setState(() => _hasChanges = true);
    }
  }

  Future<void> _fetchCourse() async {
    try {
      final list = await CoursesApi.mineTeaching();
      final matched = list.firstWhere((c) => c.id == widget.courseId);
      setState(() {
        _courseTitle = matched.title;
      });
    } catch (e) {
      setState(() => _courseTitle = 'Unknown Course');
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _pickAndUploadFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'png'],
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;

    // 10MB limit
    const limit = 10 * 1024 * 1024;
    if (file.size > limit) {
      toast.error('File size exceeds the 10MB limit.');
      return;
    }

    setState(() {
      _pickedPath = file.path;
      _pickedBytes = file.bytes;
      _hasChanges = true;
    });

    await _startUpload(file.name, file.size);
  }

  Future<void> _startUpload(String name, int size) async {
    final token = dio.CancelToken();
    setState(() {
      _cancelToken = token;
      _uploadState = UploadState(
        fileName: name,
        fileSize: size,
        bytesSent: 0,
        percent: 0.0,
        status: UploadStatus.preparing,
      );
    });

    try {
      final url = await uploadToCloudinaryUniversal(
        filePath: _pickedPath,
        bytes: _pickedBytes,
        filename: name,
        onStateChange: (state) {
          setState(() {
            _uploadState = state;
          });
        },
        cancelToken: token,
      );

      setState(() {
        _uploadedUrl = url;
        _uploadedName = name;
        _uploadedSize = size;
      });
    } catch (e) {
      if (e is dio.DioException && dio.CancelToken.isCancel(e)) {
        // Ignored
      } else {
        toast.error('Upload failed: $e');
        setState(() {
          _uploadState = UploadState(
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

  Future<void> _submit() async {
    if (_titleCtrl.text.trim().isEmpty) {
      toast.error('Title is required');
      return;
    }

    final isPast = DateTime.now().isAfter(_deadline);
    if (isPast) {
      toast.error('Deadline cannot be in the past');
      return;
    }

    setState(() => _isPublishing = true);

    try {
      await AssignmentsApi.create(widget.courseId, {
        'title': _titleCtrl.text.trim(),
        'instructions': _instructionsCtrl.text.trim(),
        'attachmentUrl': _uploadedUrl,
        'attachmentName': _uploadedName,
        'deadline': _deadline.toIso8601String(),
        'maxMarks': _maxMarks,
        'allowLate': _allowLate,
      });

      setState(() {
        _publishedSuccess = true;
        _hasChanges = false;
      });

      toast.success('Assignment published!');
      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) context.pop(true);
    } catch (e) {
      toast.error('Failed to publish: $e');
    } finally {
      if (mounted) setState(() => _isPublishing = false);
    }
  }

  String get _summaryText {
    final diff = _deadline.difference(DateTime.now());
    String dueLabel = 'due in ';
    if (diff.isNegative) {
      dueLabel = 'overdue';
    } else {
      final days = diff.inDays;
      final hours = diff.inHours % 24;
      if (days > 0) {
        dueLabel += '$days days';
      } else {
        dueLabel += '$hours hours';
      }
    }
    final lateLabel = _allowLate ? 'late allowed' : 'no late submissions';
    return '$_maxMarks marks · $dueLabel · $lateLabel';
  }

  Future<bool> _onWillPop() async {
    if (_uploadState != null && 
        (_uploadState!.status == UploadStatus.uploading || 
         _uploadState!.status == UploadStatus.preparing)) {
      final cancel = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cancel upload?'),
          content: const Text('An upload is currently in progress. Leaving will cancel the upload.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () {
                _cancelToken?.cancel('User navigated back');
                Navigator.pop(ctx, true);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Cancel & Leave'),
            ),
          ],
        ),
      );
      return cancel == true;
    }

    if (_hasChanges) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('You have unsaved changes. Are you sure you want to discard them?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep Editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      return discard == true;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isPast = DateTime.now().isAfter(_deadline);
    final isValid = _titleCtrl.text.trim().isNotEmpty && !isPast && 
        (_uploadState == null || 
         _uploadState!.status == UploadStatus.done || 
         _uploadState!.status == UploadStatus.error || 
         _uploadedUrl != null);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop(result);
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        appBar: AppBar(
          title: const Text('New Assignment'),
          centerTitle: false,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Chip(
                label: Text(
                  _courseTitle,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                backgroundColor: const Color(0xFF6366F1),
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            )
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Hero Strip
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            gradient: kBrandGradient,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.assignment_rounded, color: Colors.white, size: 24),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Create New Assignment',
                                      style: GoogleFonts.poppins(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Define criteria and attach worksheet materials.',
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            ],
                          ),
                        ).animate().fade(duration: 250.ms).slideY(begin: 0.1, curve: Curves.easeOut),
                        const SizedBox(height: 12),

                        // Live summary pill
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: isPast ? const Color(0xFFEF4444).withOpacity(0.15) : const Color(0xFF6366F1).withOpacity(0.15),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Text(
                              isPast ? '⚠️ Deadline is in the past!' : _summaryText,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isPast ? const Color(0xFFEF4444) : const Color(0xFF6366F1),
                              ),
                            ),
                          ),
                        ).animate().fade(delay: 80.ms, duration: 250.ms).slideY(begin: 0.1, curve: Curves.easeOut),
                        const SizedBox(height: 16),

                        // 1. Basics Card
                        _SectionCard(
                          title: 'Basics',
                          icon: Icons.notes_rounded,
                          accentColor: const Color(0xFF6366F1),
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _titleCtrl,
                                maxLength: 80,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                decoration: InputDecoration(
                                  labelText: 'Assignment Title',
                                  floatingLabelStyle: const TextStyle(color: Color(0xFF6366F1)),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
                                  ),
                                  filled: true,
                                  fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _instructionsCtrl,
                                maxLines: 5,
                                style: const TextStyle(fontSize: 13.5),
                                decoration: InputDecoration(
                                  labelText: 'Instructions / Description',
                                  floatingLabelStyle: const TextStyle(color: Color(0xFF6366F1)),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2),
                                  ),
                                  filled: true,
                                  fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                                ),
                              ),
                            ],
                          ),
                        ).animate().fade(delay: 160.ms, duration: 250.ms).slideY(begin: 0.1, curve: Curves.easeOut),
                        const SizedBox(height: 16),

                        // 2. Grading & Deadline Card
                        _SectionCard(
                          title: 'Grading & Deadline',
                          icon: Icons.date_range_rounded,
                          accentColor: const Color(0xFFF59E0B),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Max Marks:',
                                    style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline),
                                    onPressed: _maxMarks > 5 ? () => setState(() { _maxMarks -= 5; _hasChanges = true; }) : null,
                                  ),
                                  Text(
                                    '$_maxMarks',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline),
                                    onPressed: _maxMarks < 1000 ? () => setState(() { _maxMarks += 5; _hasChanges = true; }) : null,
                                  ),
                                ],
                              ),
                              const Divider(height: 24),
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today_rounded, size: 18, color: Color(0xFFF59E0B)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Deadline', style: TextStyle(fontSize: 11, color: Colors.grey)),
                                        const SizedBox(height: 2),
                                        Text(
                                          DateFormat('dd MMM yyyy, hh:mm a').format(_deadline),
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      final date = await showDatePicker(
                                        context: context,
                                        initialDate: _deadline.isBefore(DateTime.now()) ? DateTime.now() : _deadline,
                                        firstDate: DateTime.now(),
                                        lastDate: DateTime.now().add(const Duration(days: 365)),
                                      );
                                      if (date != null) {
                                        final time = await showTimePicker(
                                          context: context,
                                          initialTime: TimeOfDay.fromDateTime(_deadline),
                                        );
                                        if (time != null) {
                                          setState(() {
                                            _deadline = DateTime(
                                              date.year,
                                              date.month,
                                              date.day,
                                              time.hour,
                                              time.minute,
                                            );
                                            _hasChanges = true;
                                          });
                                        }
                                      }
                                    },
                                    child: const Text('Change'),
                                  ),
                                ],
                              ),
                              if (isPast) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEF4444).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 16),
                                      const SizedBox(width: 8),
                                      const Expanded(
                                        child: Text(
                                          'Deadline cannot be in the past!',
                                          style: TextStyle(color: Color(0xFFEF4444), fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const Divider(height: 24),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                activeColor: const Color(0xFFF59E0B),
                                title: const Text('Allow Late Submissions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                                subtitle: const Text('Students can submit work after the deadline has passed', style: TextStyle(fontSize: 11)),
                                value: _allowLate,
                                onChanged: (val) {
                                  setState(() {
                                    _allowLate = val;
                                    _hasChanges = true;
                                  });
                                },
                              ),
                            ],
                          ),
                        ).animate().fade(delay: 240.ms, duration: 250.ms).slideY(begin: 0.1, curve: Curves.easeOut),
                        const SizedBox(height: 16),

                        // 3. Question File Card
                        _SectionCard(
                          title: 'Question File',
                          icon: Icons.upload_file_rounded,
                          accentColor: const Color(0xFF16A34A),
                          child: Builder(
                            builder: (context) {
                              if (_uploadState == null && _uploadedUrl == null) {
                                // Upload zone
                                return GestureDetector(
                                  onTap: _pickAndUploadFile,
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
                                          const Icon(Icons.cloud_upload_outlined, size: 28, color: Color(0xFF16A34A)),
                                          const SizedBox(height: 6),
                                          Text(
                                            'PDF, DOC, images · max 10MB',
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

                              if (_uploadState != null && 
                                  (_uploadState!.status == UploadStatus.preparing ||
                                   _uploadState!.status == UploadStatus.uploading ||
                                   _uploadState!.status == UploadStatus.processing ||
                                   _uploadState!.status == UploadStatus.error)) {
                                return UploadProgressCard(
                                  state: _uploadState!,
                                  onCancel: () {
                                    _cancelToken?.cancel('Cancelled by user');
                                    setState(() {
                                      _uploadState = null;
                                      _uploadedUrl = null;
                                      _uploadedName = null;
                                      _uploadedSize = null;
                                    });
                                  },
                                  onRetry: () => _startUpload(_uploadState!.fileName, _uploadState!.fileSize),
                                );
                              }

                              if (_uploadedUrl != null) {
                                // Uploaded File Chip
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
                                      const Icon(Icons.insert_drive_file_rounded, color: Color(0xFF16A34A), size: 20),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _uploadedName ?? 'question.pdf',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _formatSize(_uploadedSize ?? 0),
                                              style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : AppColors.ink500),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.close_rounded, size: 18),
                                        onPressed: () {
                                          setState(() {
                                            _uploadState = null;
                                            _uploadedUrl = null;
                                            _uploadedName = null;
                                            _uploadedSize = null;
                                            _hasChanges = true;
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
                        ).animate().fade(delay: 320.ms, duration: 250.ms).slideY(begin: 0.1, curve: Curves.easeOut),
                      ],
                    ),
                  ),
                ),
              ),

              // Pinned Bottom Actions Bar
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF161B2E) : Colors.white,
                  border: Border(
                    top: BorderSide(color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: OutlinedButton(
                        onPressed: _isPublishing ? null : () async {
                          final confirm = await _onWillPop();
                          if (confirm && mounted) context.pop();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(color: Color(0xFFDC2626)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: isValid && !_isPublishing ? _submit : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          disabledBackgroundColor: isDark ? Colors.white10 : Colors.grey.shade300,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: _isPublishing
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (_publishedSuccess)
                                    const Icon(Icons.check_circle_rounded, color: Colors.white)
                                  else
                                    const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    _publishedSuccess ? 'Published ✓' : 'Publish',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E243A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE9EDF5),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accentColor, size: 16),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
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
