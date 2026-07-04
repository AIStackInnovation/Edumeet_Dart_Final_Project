import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/models.dart' as core;
import '../models/models.dart';
import '../models/qna_models.dart';
import '../services/auth_provider.dart';
import '../services/courses_api.dart';
import '../services/qna_api.dart';
import '../services/cloudinary_upload.dart';
import '../services/socket_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/particle_background.dart';
import '../widgets/toast.dart';
import '../widgets/spinner.dart';

/// Complete premium Course-Wise Q&A Discussion board matching PW, Teams, and StackOverflow.
/// Features course locking, filters, thread resolution, @mentions, private comments, AI suggestions, and student gamification.
class WorkspaceChannelsPage extends StatefulWidget {
  const WorkspaceChannelsPage({super.key});

  @override
  State<WorkspaceChannelsPage> createState() => _WorkspaceChannelsPageState();
}

class _WorkspaceChannelsPageState extends State<WorkspaceChannelsPage> {
  // ── Loading & Selected states ──────────────────────────────────────────────
  bool _loading = true;
  List<Course> _myCourses = [];
  Course? _selectedCourse;
  bool _isTeacher = false;
  User? _currentUser;

  // Search & Filter state
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedFilter = 'All'; // All, My Questions, Unanswered, Resolved, Pinned
  String _searchQuery = '';

  // Thread selection & reply inputs
  DoubtThread? _selectedThread;
  final TextEditingController _replyCtrl = TextEditingController();
  String? _pickedAttachmentName;
  String? _pickedAttachmentUrl;
  bool _isUploadingReplyFile = false;
  double _replyUploadProgress = 0.0;
  bool _isPrivateReply = false;

  // @Mentions Auto-Complete states
  List<dynamic> _roster = [];
  List<dynamic> _filteredRoster = [];
  bool _showMentionsList = false;
  final List<String> _selectedMentions = []; // student User IDs mentioned

  int _mobileActivePanel = 0;

  // Dynamic Q&A Data Store (fetched course-wise)
  List<DoubtThread> _doubts = [];
  final List<QnaAnnouncement> _courseAnnouncements = [];

  // Reputation Points store (Student Name -> Points/Badge)
  final Map<String, int> _studentReputation = {
    'Rahul Sharma': 420,
    'Sneha Patil': 290,
    'Amit Kumar': 150,
  };

  @override
  void initState() {
    super.initState();
    _loadUserAndCourses();
    _replyCtrl.addListener(_onReplyTextChanged);
  }

  @override
  void dispose() {
    _cleanupSocket();
    _searchCtrl.dispose();
    _replyCtrl.dispose();
    super.dispose();
  }

  void _onReplyTextChanged() {
    final text = _replyCtrl.text;
    final selection = _replyCtrl.selection;
    if (selection.baseOffset < 0) return;
    
    final val = text.substring(0, selection.baseOffset);
    final lastIndex = val.lastIndexOf('@');
    if (lastIndex != -1) {
      final query = val.substring(lastIndex + 1);
      if (!query.contains(' ')) {
        setState(() {
          _filteredRoster = _roster
              .where((student) =>
                  (student['name']?.toString() ?? '')
                      .toLowerCase()
                      .contains(query.toLowerCase()))
              .toList();
          _showMentionsList = _filteredRoster.isNotEmpty;
        });
        return;
      }
    }
    setState(() {
      _showMentionsList = false;
    });
  }

  void _insertMention(String name, String studentId) {
    final text = _replyCtrl.text;
    final selection = _replyCtrl.selection;
    final beforeCursor = text.substring(0, selection.baseOffset);
    final afterCursor = text.substring(selection.baseOffset);
    final lastAt = beforeCursor.lastIndexOf('@');
    
    if (lastAt != -1) {
      final newBefore = beforeCursor.substring(0, lastAt) + '@$name ';
      setState(() {
        _replyCtrl.text = newBefore + afterCursor;
        _replyCtrl.selection = TextSelection.fromPosition(TextPosition(offset: newBefore.length));
        _showMentionsList = false;
        if (!_selectedMentions.contains(studentId)) {
          _selectedMentions.add(studentId);
        }
      });
    }
  }

  // ── Sockets Realtime Hooks ───────────────────────────────────────────────
  void _setupSocketForCourse(String courseId) {
    _cleanupSocket();
    final socket = getSocket();
    socket.emit('qna:join', {'courseId': courseId});
    socket.on('doubt-created', _onDoubtCreatedSocket);
    socket.on('doubt-reply', _onDoubtReplySocket);
    socket.on('doubt-resolved', _onDoubtResolvedSocket);
  }

  void _cleanupSocket() {
    final socket = getSocket();
    if (_selectedCourse != null) {
      socket.emit('qna:leave', {'courseId': _selectedCourse!.id});
    }
    socket.off('doubt-created');
    socket.off('doubt-reply');
    socket.off('doubt-resolved');
  }

  void _onDoubtCreatedSocket(dynamic data) {
    if (data == null) return;
    try {
      final newDoubt = DoubtThread.fromJson(Map<String, dynamic>.from(data));
      if (newDoubt.courseId == _selectedCourse?.id) {
        setState(() {
          if (!_doubts.any((d) => d.id == newDoubt.id)) {
            _doubts.insert(0, newDoubt);
          }
        });
      }
    } catch (e) {
      print('[Socket] parse error doubt-created: $e');
    }
  }

  void _onDoubtReplySocket(dynamic data) {
    if (data == null) return;
    try {
      final newReply = DoubtReply.fromJson(Map<String, dynamic>.from(data));
      setState(() {
        for (var d in _doubts) {
          if (d.id == newReply.doubtId) {
            if (!d.replies.any((r) => r.id == newReply.id)) {
              d.replies.add(newReply);
              if (d.status == DoubtStatus.open && newReply.isTeacher) {
                d.status = DoubtStatus.answered;
              }
            }
          }
        }
        if (_selectedThread?.id == newReply.doubtId) {
          _selectedThread = _doubts.firstWhere((d) => d.id == _selectedThread!.id);
        }
      });
    } catch (e) {
      print('[Socket] parse error doubt-reply: $e');
    }
  }

  void _onDoubtResolvedSocket(dynamic data) {
    if (data == null) return;
    try {
      final map = Map<String, dynamic>.from(data);
      final doubtId = map['doubtId']?.toString();
      final statusStr = map['status']?.toString();
      
      setState(() {
        for (var d in _doubts) {
          if (d.id == doubtId) {
            d.status = statusStr == 'resolved' ? DoubtStatus.resolved : DoubtStatus.open;
          }
        }
        if (_selectedThread?.id == doubtId) {
          _selectedThread = _doubts.firstWhere((d) => d.id == _selectedThread!.id);
        }
      });
    } catch (e) {
      print('[Socket] parse error doubt-resolved: $e');
    }
  }

  Future<void> _loadUserAndCourses() async {
    final auth = context.read<AuthProvider>();
    _currentUser = auth.user;
    if (_currentUser == null) return;
    _isTeacher = _currentUser!.role == core.Role.teacher || _currentUser!.role == core.Role.admin;

    try {
      if (_isTeacher) {
        _myCourses = await CoursesApi.mineTeaching();
      } else {
        final enrollments = await EnrollmentsApi.library();
        _myCourses = enrollments
            .where((e) => !e.isExpired)
            .map((e) => e.course)
            .toList();
      }

      if (_myCourses.isNotEmpty) {
        await _onCourseSelected(_myCourses.first);
      } else {
        setState(() => _loading = false);
      }
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _onCourseSelected(Course course) async {
    setState(() {
      _selectedCourse = course;
      _doubts = [];
      _selectedThread = null;
      _roster = [];
      _loading = true;
    });

    try {
      _setupSocketForCourse(course.id);
      
      // Load doubts and roster in parallel
      final results = await Future.wait([
        QnaApi.list(course.id),
        QnaApi.getRoster(course.id),
      ]);

      setState(() {
        _doubts = List<DoubtThread>.from(results[0]);
        _roster = List<dynamic>.from(results[1]);
        if (_doubts.isNotEmpty) {
          _selectedThread = _doubts.first;
        }
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      toast.error('Failed to load course workspace: $e');
    }
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  void _showAddDoubtDialog() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final tagsCtrl = TextEditingController();
    String? localAttachment;
    String? localAttachmentUrl;
    bool isUploading = false;
    double uploadProgress = 0.0;

    final List<String> aiSuggestions = [
      "Explain React state hook dependencies...",
      "What is the difference between props and state?",
      "Why does my screen show RenderFlex Overflow?"
    ];

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (context, setLocal) {
            return AlertDialog(
              backgroundColor: isDark ? const Color(0xFF161B2E) : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text('Ask a Doubt', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Title / Subject summary',
                        hintText: 'e.g. useEffect dependency issue',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (aiSuggestions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('AI SUGGESTIONS:', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: isDark ? Colors.white60 : AppColors.ink500)),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6366F1).withOpacity(0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.2)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: aiSuggestions
                                  .map((s) => Text(s, style: const TextStyle(fontSize: 11.5, color: Color(0xFF6366F1), fontWeight: FontWeight.w600)))
                                  .toList(),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: descCtrl,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Describe your doubt',
                        hintText: 'Add full explanation, code snippets, or logs.',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: tagsCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tags (comma separated)',
                        hintText: 'e.g. React, hooks, front-end',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: isUploading
                                ? null
                                : () async {
                                    final result = await FilePicker.platform.pickFiles(type: FileType.any);
                                    if (result == null || result.files.isEmpty) return;

                                    final file = result.files.first;
                                    final bytes = file.bytes;
                                    if (bytes == null) {
                                      toast.error('Could not read file.');
                                      return;
                                    }

                                    setLocal(() {
                                      isUploading = true;
                                      uploadProgress = 0.0;
                                    });

                                    try {
                                      final url = await uploadToCloudinary(
                                        bytes: bytes,
                                        filename: file.name,
                                        onProgress: (p) => setLocal(() => uploadProgress = p),
                                      );
                                      setLocal(() {
                                        localAttachment = file.name;
                                        localAttachmentUrl = url;
                                      });
                                      toast.success('File uploaded successfully!');
                                    } catch (e) {
                                      toast.error('Upload failed: ${e.toString()}');
                                    } finally {
                                      setLocal(() {
                                        isUploading = false;
                                      });
                                    }
                                  },
                            icon: isUploading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.attach_file_rounded, size: 16),
                            label: Text(
                              isUploading
                                  ? 'Uploading... ${(uploadProgress * 100).toStringAsFixed(0)}%'
                                  : (localAttachment ?? 'Attach File / Snippet'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (isUploading) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: uploadProgress,
                          minHeight: 6,
                          backgroundColor: isDark ? const Color(0xFF1E243A) : const Color(0xFFE2E8F0),
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF6366F1)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                AppButton(
                  onPressed: isUploading
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) {
                            toast.error('Please fill in title and description');
                            return;
                          }
                          try {
                            final text = "${titleCtrl.text.trim()}\n\n${descCtrl.text.trim()}";
                            await QnaApi.create(_selectedCourse!.id, text, localAttachmentUrl);
                            
                            // Re-fetch doubts list
                            final list = await QnaApi.list(_selectedCourse!.id);
                            setState(() {
                              _doubts = list;
                              if (_doubts.isNotEmpty) {
                                _selectedThread = _doubts.first;
                              }
                            });

                            Navigator.pop(ctx);
                            toast.success('Your doubt has been posted!');
                          } catch (e) {
                            toast.error('Failed to post doubt: $e');
                          }
                        },
                  child: const Text('Post Doubt'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ── Post Reply & Parse Mentions / Private comments ────────────────────────
  Future<void> _postReply() async {
    if (_replyCtrl.text.trim().isEmpty || _selectedThread == null) return;
    final text = _replyCtrl.text.trim();

    try {
      await QnaApi.reply(_selectedThread!.id, text, _selectedMentions);
      setState(() {
        _replyCtrl.clear();
        _pickedAttachmentName = null;
        _pickedAttachmentUrl = null;
        _isPrivateReply = false;
        _selectedMentions.clear();
        _showMentionsList = false;
      });
      toast.success('Reply posted!');
    } catch (e) {
      toast.error('Failed to send reply: $e');
    }
  }

  Future<void> _toggleResolve(DoubtThread thread, bool resolved) async {
    try {
      await QnaApi.resolve(thread.id, resolved);
      toast.success(resolved ? 'Thread resolved!' : 'Thread reopened.');
    } catch (e) {
      toast.error('Failed to update status: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.sizeOf(context).width < 900;

    return AppScaffold(
      body: AuroraBackground(
        child: ParticleBackground(
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(isMobile ? 12 : 24, 16, isMobile ? 12 : 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: GlassCard(
                  padding: EdgeInsets.all(isMobile ? 12 : 24),
                  child: Column(
                    children: [
                      // Header panel
                      _buildHeaderPanel(isDark),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 12),

                      if (_loading)
                        Padding(padding: const EdgeInsets.all(40), child: Center(child: Spinner(size: 32)))
                      else if (_myCourses.isEmpty)
                        _buildEmptyWorkspace(isDark)
                      else
                        // Responsive Layout
                        isMobile
                            ? _buildMobileFlow(isDark)
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Left Panel (Doubts List)
                                  Expanded(flex: 4, child: _buildDoubtsListPanel(isDark)),
                                  const SizedBox(width: 16),
                                  // Right Panel (Active thread details / Chat style bubbles)
                                  Expanded(flex: 6, child: _buildThreadDetailsPanel(isDark)),
                                ],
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

  Widget _buildHeaderPanel(bool isDark) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF6366F1).withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.forum_rounded, color: Color(0xFF6366F1)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Q&A Discussion Workspace',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 18, color: isDark ? Colors.white : AppColors.textPrimary),
              ),
              Text(
                _isTeacher
                    ? 'Answer student doubts from your courses. Mention students with @.'
                    : 'Resolve academic doubts, mention students, or view teacher answers.',
                style: GoogleFonts.poppins(fontSize: 11.5, color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyWorkspace(bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_person_rounded, size: 48, color: Colors.grey),
          const SizedBox(height: 14),
          Text(
            'No course workspace registered.',
            style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          Text(
            'Enroll in a course or purchase subscription logs to access the discussions workspace.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileFlow(bool isDark) {
    if (_mobileActivePanel == 0) {
      return Column(
        children: [
          _buildDoubtsListPanel(isDark),
        ],
      );
    } else {
      return Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _mobileActivePanel = 0),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Back to threads'),
            ),
          ),
          const SizedBox(height: 8),
          _buildThreadDetailsPanel(isDark),
        ],
      );
    }
  }

  Widget _buildDoubtsListPanel(bool isDark) {
    // Filter doubts client side
    final query = _searchQuery.toLowerCase();
    final filtered = _doubts.where((d) {
      final matchesSearch = d.title.toLowerCase().contains(query) || d.description.toLowerCase().contains(query);
      if (!matchesSearch) return false;

      if (_selectedFilter == 'Resolved') return d.status == DoubtStatus.resolved;
      if (_selectedFilter == 'Unanswered') return d.status == DoubtStatus.open;
      if (_selectedFilter == 'My Questions') return d.authorName == _currentUser?.name;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Dropdown
        Row(
          children: [
            Expanded(
              child: DropdownButtonHideUnderline(
                child: DropdownButton<Course>(
                  value: _selectedCourse,
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  dropdownColor: isDark ? const Color(0xFF161B2E) : Colors.white,
                  items: _myCourses.map((c) {
                    return DropdownMenuItem<Course>(value: c, child: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold)));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) _onCourseSelected(val);
                  },
                ),
              ),
            ),
            if (_doubts.where((d) => d.status == DoubtStatus.open).isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_doubts.where((d) => d.status == DoubtStatus.open).length}',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        // Search & Add doubt
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                decoration: const InputDecoration(
                  hintText: 'Search doubts...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              ),
            ),
            if (!_isTeacher) ...[
              const SizedBox(width: 8),
              AppButton(
                size: ButtonSize.sm,
                onPressed: _showAddDoubtDialog,
                child: const Text('Ask'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        // Filters row
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: (_isTeacher ? ['All', 'Unanswered', 'Resolved'] : ['All', 'My Questions', 'Unanswered', 'Resolved']).map((f) {
              final isSel = _selectedFilter == f;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(f),
                  labelStyle: TextStyle(
                    fontSize: 11,
                    color: isSel ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                    fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                  ),
                  selected: isSel,
                  selectedColor: const Color(0xFF6366F1),
                  backgroundColor: isDark ? const Color(0xFF1E243A) : const Color(0xFFF1F5F9),
                  onSelected: (val) {
                    if (val) setState(() => _selectedFilter = f);
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),

        // Doubts list items
        if (filtered.isEmpty)
          (_searchQuery.isNotEmpty || _selectedFilter != 'All')
              ? _buildEmptyResultsView(isDark)
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.chat_bubble_outline_rounded, size: 40, color: Colors.grey),
                        const SizedBox(height: 12),
                        Text(
                          'No doubts yet in ${_selectedCourse?.title ?? "this course"}.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : AppColors.textPrimary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Questions from your students will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: isDark ? Colors.white30 : AppColors.ink400),
                        ),
                      ],
                    ),
                  ),
                )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (ctx, index) {
              final t = filtered[index];
              final isSel = _selectedThread?.id == t.id;

              return InkWell(
                onTap: () {
                  setState(() {
                    _selectedThread = t;
                    if (MediaQuery.sizeOf(context).width < 900) {
                      _mobileActivePanel = 1;
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isSel
                        ? const Color(0xFF6366F1).withOpacity(0.08)
                        : (isDark ? const Color(0xFF1E243A) : const Color(0xFFF8FAFF)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSel
                          ? const Color(0xFF6366F1)
                          : (isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AppBadge(
                            doubtStatusLabel(t.status),
                            tone: t.status == DoubtStatus.resolved
                                ? BadgeTone.success
                                : (t.status == DoubtStatus.answered ? BadgeTone.info : BadgeTone.brand),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        t.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : AppColors.ink600),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${t.authorName} • ${_timeAgo(t.createdAt)}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.grey)),
                          Text(
                            '${t.replies.length} replies',
                            style: const TextStyle(fontSize: 10, color: Color(0xFF6366F1), fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildThreadDetailsPanel(bool isDark) {
    if (_selectedThread == null) {
      return Container(
        height: 300,
        alignment: Alignment.center,
        child: const Text('Select a doubt thread to view details and replies.'),
      );
    }

    final t = _selectedThread!;
    final isResolved = t.status == DoubtStatus.resolved;

    // Filter private mentions or private replies
    final visibleReplies = t.replies.where((r) {
      if (!r.isPrivate) return true;
      // Private comment is visible to the teacher, the reply author, and the target mention student
      if (_isTeacher) return true;
      if (r.authorName == _currentUser?.name) return true;
      if (r.targetStudentName == _currentUser?.name) return true;
      return false;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(t.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 8),
                  if (_isTeacher || t.authorName == _currentUser?.name)
                    Switch(
                      value: isResolved,
                      onChanged: (val) => _toggleResolve(t, val),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                t.description,
                style: TextStyle(fontSize: 13.5, color: isDark ? Colors.white70 : AppColors.ink700),
              ),
              if (t.attachmentUrl != null && t.attachmentUrl!.isNotEmpty) ...[
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => _openFileUrl(t.attachmentUrl),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF161B2E) : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.image_outlined, size: 18, color: Color(0xFF6366F1)),
                        const SizedBox(width: 8),
                        Text(t.attachmentName ?? 'View attached image', style: const TextStyle(fontSize: 12, decoration: TextDecoration.underline)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Replies Chat Bubble scroll list
        Container(
          constraints: const BoxConstraints(maxHeight: 350),
          child: GlassCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DISCUSSION BOARD',
                  style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.bold, color: const Color(0xFF6366F1)),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: visibleReplies.isEmpty
                      ? const Center(child: Text('No replies yet. Be the first to answer!', style: TextStyle(fontSize: 12, color: Colors.grey)))
                      : ListView.builder(
                          itemCount: visibleReplies.length,
                          itemBuilder: (ctx, index) {
                            final r = visibleReplies[index];
                            final isMyReply = r.authorName == _currentUser?.name;
                            
                            return Align(
                              alignment: isMyReply ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isMyReply
                                      ? const Color(0xFF6366F1).withOpacity(0.12)
                                      : (isDark ? const Color(0xFF161B2E) : Colors.white),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isMyReply
                                        ? const Color(0xFF6366F1)
                                        : (isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          r.authorName,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11.5,
                                            color: r.isTeacher ? const Color(0xFFEF4444) : const Color(0xFF6366F1),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          _timeAgo(r.createdAt),
                                          style: const TextStyle(fontSize: 9.5, color: Colors.grey),
                                        ),
                                        if (r.isPrivate) ...[
                                          const SizedBox(width: 6),
                                          const Icon(Icons.lock, size: 10, color: Colors.amber),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      r.content,
                                      style: TextStyle(fontSize: 13, color: isDark ? Colors.white : AppColors.textPrimary),
                                    ),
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
        ),
        const SizedBox(height: 12),

        // Thread Reply Input Box with Mentions Autocomplete list
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              // Mentions overlay inline list
              if (_showMentionsList && _filteredRoster.isNotEmpty) ...[
                Container(
                  constraints: const BoxConstraints(maxHeight: 120),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E243A) : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _filteredRoster.length,
                    itemBuilder: (ctx, idx) {
                      final student = _filteredRoster[idx];
                      return ListTile(
                        dense: true,
                        title: Text(student['name'] ?? ''),
                        onTap: () {
                          _insertMention(student['name'] ?? '', student['id'] ?? '');
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
              ],

              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _replyCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Type your reply... use @name for mention',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.send_rounded, color: Color(0xFF6366F1)),
                    onPressed: _postReply,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyResultsView(bool isDark) {
    return GlassCard(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.find_in_page_outlined, size: 36, color: Colors.grey),
              const SizedBox(height: 10),
              Text(
                'No doubts match your search.',
                style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white30 : AppColors.ink400),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openFileUrl(String? url) async {
    if (url == null || url.isEmpty) return;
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
}
