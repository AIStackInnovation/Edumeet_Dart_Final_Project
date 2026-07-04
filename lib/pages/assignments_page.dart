import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart' as core;
import '../models/models.dart';
import '../models/assignment_models.dart';
import '../services/auth_provider.dart';
import '../services/courses_api.dart';
import '../services/assignments_api.dart';
import '../services/cloudinary_upload.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/particle_background.dart';
import '../widgets/toast.dart';

/// Next-gen Google Classroom style assignments dashboard for EduMeet.
class AssignmentsPage extends StatefulWidget {
  final String? initialCourseId;
  const AssignmentsPage({super.key, this.initialCourseId});

  @override
  State<AssignmentsPage> createState() => _AssignmentsPageState();
}

class _AssignmentsPageState extends State<AssignmentsPage> {
  bool _loadingCourses = true;
  bool _loadingAssignments = false;
  bool _uploading = false;
  double _uploadProgress = 0.0;

  List<Course> _courses = [];
  Course? _selectedCourse;
  List<Assignment> _assignments = [];

  // Expanded assignment IDs to show submission review rosters for teachers
  final Map<String, bool> _expandedAssignments = {};
  final Map<String, List<Map<String, dynamic>>> _assignmentRosters = {};
  final Map<String, bool> _loadingRosters = {};

  @override
  void initState() {
    super.initState();
    _fetchCourses();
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

  Future<void> _submitAnswer(Assignment asm) async {
    if (DateTime.now().isAfter(asm.deadline)) {
      toast.error('Submission deadline has passed. Upload locked.');
      return;
    }

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png'],
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) return;

      setState(() {
        _uploading = true;
        _uploadProgress = 0.0;
      });

      final file = result.files.first;
      final bytes = file.bytes;
      if (bytes == null) throw Exception('Could not read file.');

      final url = await uploadToCloudinary(
        bytes: bytes,
        filename: file.name,
        onProgress: (p) => setState(() => _uploadProgress = p),
      );

      await AssignmentsApi.submit(asm.id, url, file.name);
      toast.success('Assignment solution submitted successfully!');
      
      // Refresh assignments
      if (_selectedCourse != null) {
        _onCourseSelected(_selectedCourse!);
      }
    } catch (e) {
      toast.error('Upload failed: ${e.toString()}');
    } finally {
      setState(() => _uploading = false);
    }
  }

  Future<void> _openFileUrl(String? url) async {
    if (url == null || url.isEmpty) {
      toast.error('No attached file url.');
      return;
    }
    final uri = Uri.parse(url);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        toast.error('Could not open file download link.');
      }
    } catch (e) {
      toast.error('Error: $e');
    }
  }

  void _showAddAssignmentDialog() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final marksCtrl = TextEditingController(text: '100');
    DateTime selectedDeadline = DateTime.now().add(const Duration(days: 2));
    String? uploadedFileName;
    String? uploadedFileUrl;
    bool allowLate = true;
    bool dlgUploading = false;
    double dlgProgress = 0.0;

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (context, setDlgState) {
            return AlertDialog(
              backgroundColor: isDark ? const Color(0xFF161B2E) : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text('Create New Assignment', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(labelText: 'Assignment Title'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descCtrl,
                      decoration: const InputDecoration(labelText: 'Instructions / Description'),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: marksCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Max Marks'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Allow Late Submissions'),
                        Switch(
                          value: allowLate,
                          onChanged: (val) {
                            setDlgState(() => allowLate = val);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Deadline:', style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600)),
                        TextButton(
                          onPressed: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: selectedDeadline,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 90)),
                            );
                            if (date != null) {
                              final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.fromDateTime(selectedDeadline),
                              );
                              setDlgState(() {
                                selectedDeadline = DateTime(
                                  date.year,
                                  date.month,
                                  date.day,
                                  time != null ? time.hour : selectedDeadline.hour,
                                  time != null ? time.minute : selectedDeadline.minute,
                                );
                              });
                            }
                          },
                          child: Text(
                            '${selectedDeadline.day}/${selectedDeadline.month}/${selectedDeadline.year} ${selectedDeadline.hour.toString().padLeft(2, '0')}:${selectedDeadline.minute.toString().padLeft(2, '0')}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (dlgUploading) ...[
                      LinearProgressIndicator(value: dlgProgress),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Question File:', style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600)),
                        TextButton.icon(
                          onPressed: dlgUploading
                              ? null
                              : () async {
                                  final result = await FilePicker.platform.pickFiles(
                                    type: FileType.custom,
                                    allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'png'],
                                    allowMultiple: false,
                                  );
                                  if (result != null && result.files.isNotEmpty) {
                                    setDlgState(() {
                                      dlgUploading = true;
                                      dlgProgress = 0.0;
                                    });
                                    try {
                                      final file = result.files.first;
                                      final bytes = file.bytes;
                                      if (bytes == null) throw Exception('No file bytes');
                                      final url = await uploadToCloudinary(
                                        bytes: bytes,
                                        filename: file.name,
                                        onProgress: (p) => setDlgState(() => dlgProgress = p),
                                      );
                                      setDlgState(() {
                                        uploadedFileName = file.name;
                                        uploadedFileUrl = url;
                                      });
                                    } catch (e) {
                                      toast.error('Upload failed: $e');
                                    } finally {
                                      setDlgState(() => dlgUploading = false);
                                    }
                                  }
                                },
                          icon: const Icon(Icons.upload_file_rounded, size: 16),
                          label: Text(
                            uploadedFileName ?? 'Upload File',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: dlgUploading
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().isEmpty) {
                            toast.error('Title is required');
                            return;
                          }
                          try {
                            await AssignmentsApi.create(_selectedCourse!.id, {
                              'title': titleCtrl.text.trim(),
                              'instructions': descCtrl.text.trim(),
                              'attachmentUrl': uploadedFileUrl,
                              'deadline': selectedDeadline.toIso8601String(),
                              'maxMarks': int.tryParse(marksCtrl.text) ?? 100,
                              'allowLate': allowLate,
                            });
                            Navigator.pop(ctx);
                            toast.success('Assignment published to students!');
                            _onCourseSelected(_selectedCourse!);
                          } catch (e) {
                            toast.error('Failed to publish: $e');
                          }
                        },
                  child: const Text('Publish'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showGradeDialog(String assignmentId, String submissionId, String studentName, int maxMarks) {
    final gradeCtrl = TextEditingController();
    final feedbackCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF161B2E) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Grade $studentName', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: gradeCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'Score (Max $maxMarks)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: feedbackCtrl,
                decoration: const InputDecoration(labelText: 'Comments / Feedback'),
                maxLines: 3,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final gradeVal = int.tryParse(gradeCtrl.text);
                if (gradeVal == null || gradeVal < 0 || gradeVal > maxMarks) {
                  toast.error('Enter a valid grade between 0 and $maxMarks');
                  return;
                }
                try {
                  await AssignmentsApi.grade(submissionId, gradeVal, feedbackCtrl.text.trim());
                  Navigator.pop(ctx);
                  toast.success('Submission graded successfully!');
                  _loadRosterForAssignment(assignmentId);
                } catch (e) {
                  toast.error('Grading failed: $e');
                }
              },
              child: const Text('Submit Grade'),
            ),
          ],
        );
      },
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
    final isMobile = MediaQuery.sizeOf(context).width < 900;

    return AppScaffold(
      body: AuroraBackground(
        child: ParticleBackground(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 24, vertical: isMobile ? 20 : 60),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: GlassCard(
                  padding: EdgeInsets.all(isMobile ? 16 : 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_rounded),
                            onPressed: () => context.go(isTeacher ? '/teach' : '/home'),
                            tooltip: 'Back to Dashboard',
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF6366F1).withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.assignment_turned_in_rounded, color: Color(0xFF6366F1)),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Assignments Board',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                          color: isDark ? Colors.white : AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        isTeacher ? 'Manage questions and review answers.' : 'Submit solutions and check teacher grading reviews.',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(fontSize: 11, color: isDark ? Colors.white.withOpacity(0.5) : AppColors.ink500),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isTeacher && _selectedCourse != null) ...[
                            const SizedBox(width: 8),
                            AppButton(
                              size: ButtonSize.sm,
                              onPressed: _showAddAssignmentDialog,
                              child: const Text('Add'),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Dropdown Selector: Course Workspace
                      Text(
                        'COURSE WORKSPACE',
                        style: GoogleFonts.poppins(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF6366F1),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_loadingCourses)
                        const LinearProgressIndicator()
                      else if (_courses.isEmpty)
                        Text(
                          'No courses found in workspace.',
                          style: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.white60 : AppColors.ink500),
                        )
                      else
                        DropdownButtonHideUnderline(
                          child: DropdownButton<Course>(
                            value: _selectedCourse,
                            isExpanded: true,
                            icon: const Icon(Icons.keyboard_arrow_down_rounded),
                            dropdownColor: isDark ? const Color(0xFF161B2E) : Colors.white,
                            items: _courses.map((Course c) {
                              return DropdownMenuItem<Course>(
                                value: c,
                                child: Text(
                                  c.title,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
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
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 18),

                      if (_uploading) ...[
                        Text(
                          'Uploading file...',
                          style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF6366F1)),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _uploadProgress,
                            minHeight: 6,
                            backgroundColor: isDark ? const Color(0xFF1E243A) : const Color(0xFFE2E8F0),
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF6366F1)),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],

                      // List assignments
                      if (_loadingAssignments)
                        const Center(child: CircularProgressIndicator())
                      else if (_assignments.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'No assignments found in this course workspace.',
                              style: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.white60 : AppColors.ink500),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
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

                            return Container(
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E243A) : const Color(0xFFF8FAFF),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0),
                                  width: 1.5,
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
                                        Row(
                                          children: [
                                            Icon(Icons.timer_outlined, size: 14, color: isOverdue ? const Color(0xFFEF4444) : const Color(0xFF6366F1)),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Due: ${asm.deadline.day}/${asm.deadline.month}/${asm.deadline.year} at ${asm.deadline.hour.toString().padLeft(2, '0')}:${asm.deadline.minute.toString().padLeft(2, '0')}',
                                              style: GoogleFonts.poppins(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: isOverdue ? const Color(0xFFEF4444) : const Color(0xFF6366F1),
                                              ),
                                            ),
                                            const SizedBox(width: 14),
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
                                                    child: const Text(
                                                      'Download Questions Template',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(fontSize: 12.5, decoration: TextDecoration.underline),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            )
                                          else
                                            const Text('No attachment template uploaded.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                          const SizedBox(height: 16),

                                          // Student Section
                                          if (!isTeacher) ...[
                                            if (asm.submissions.isNotEmpty) ...[
                                              const Divider(),
                                              const SizedBox(height: 8),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                    'Your Submission:',
                                                    style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF6366F1)),
                                                  ),
                                                  TextButton.icon(
                                                    onPressed: () => _openFileUrl(asm.submissions.first.fileUrl),
                                                    icon: const Icon(Icons.download_rounded, size: 14),
                                                    label: Text(
                                                      asm.submissions.first.fileName,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(fontSize: 11, decoration: TextDecoration.underline),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                    asm.submissions.first.status == 'graded'
                                                        ? 'Score: ${asm.submissions.first.grade} / ${asm.maxMarks}'
                                                        : 'Status: Pending Grading',
                                                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, color: const Color(0xFF10B981)),
                                                  ),
                                                  if (!isOverdue)
                                                    AppButton(
                                                      size: ButtonSize.sm,
                                                      onPressed: () => _submitAnswer(asm),
                                                      child: const Text('Resubmit'),
                                                    ),
                                                ],
                                              ),
                                              if (asm.submissions.first.feedback != null && asm.submissions.first.feedback!.isNotEmpty) ...[
                                                const SizedBox(height: 10),
                                                Container(
                                                  padding: const EdgeInsets.all(10),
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
                                              const Divider(),
                                              const SizedBox(height: 12),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                    isOverdue ? 'Overdue - submissions locked' : 'Not submitted yet.',
                                                    style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Colors.grey),
                                                  ),
                                                  AppButton(
                                                    size: ButtonSize.sm,
                                                    onPressed: isOverdue ? null : () => _submitAnswer(asm),
                                                    child: const Text('Submit Work'),
                                                  ),
                                                ],
                                              ),
                                            ]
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

                                                  return Container(
                                                    padding: const EdgeInsets.all(10),
                                                    decoration: BoxDecoration(
                                                      color: isDark ? const Color(0xFF161B2E) : Colors.white,
                                                      borderRadius: BorderRadius.circular(10),
                                                      border: Border.all(color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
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
                                                              Text(
                                                                subStatus,
                                                                style: TextStyle(fontSize: 11, color: statusColor, fontWeight: FontWeight.bold),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        if (sub != null) ...[
                                                          IconButton(
                                                            icon: const Icon(Icons.download_rounded, size: 18),
                                                            tooltip: 'Download Solution',
                                                            onPressed: () => _openFileUrl(sub.fileUrl),
                                                          ),
                                                          IconButton(
                                                            icon: const Icon(Icons.rate_review_rounded, size: 18),
                                                            color: const Color(0xFF6366F1),
                                                            tooltip: 'Grade & Feedback',
                                                            onPressed: () => _showGradeDialog(asm.id, sub.id, studentMap['name']?.toString() ?? 'Student', asm.maxMarks),
                                                          ),
                                                        ],
                                                      ],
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
}
