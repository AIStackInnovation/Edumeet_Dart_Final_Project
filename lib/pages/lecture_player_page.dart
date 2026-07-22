import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'file_viewer_page.dart';

import '../config.dart';
import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/recordings_api.dart';
import '../theme/app_theme.dart';
import '../theme/responsive.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/pdf_viewer.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';

/// Lecture player - ported from pages/LecturePlayerPage.tsx.
/// Handles RECORDED/STREAM video, DOCUMENT (PDF / office), and LIVE redirect.
class LecturePlayerPage extends StatefulWidget {
  final String lectureId;
  const LecturePlayerPage({super.key, required this.lectureId});

  @override
  State<LecturePlayerPage> createState() => _LecturePlayerPageState();
}

class _LecturePlayerPageState extends State<LecturePlayerPage> {
  bool _loading = true;
  bool _allowed = false;
  Lecture? _lecture;
  Course? _course;
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  List<Map<String, dynamic>> _recordings = [];
  bool _recordingsLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LecturePlayerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lectureId != widget.lectureId) {
      _disposePlayers();
      _load();
    }
  }

  Future<void> _loadRecordings() async {
    if (mounted) setState(() => _recordingsLoading = true);
    try {
      final list = await RecordingsApi.listLectureRecordings(widget.lectureId);
      if (mounted) {
        setState(() {
          _recordings = list;
          _recordingsLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[Player] Error loading recordings: $e');
      if (mounted) {
        setState(() => _recordingsLoading = false);
      }
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final access = await LecturesApi.access(widget.lectureId);
      if (!mounted) return;
      _allowed = access.allowed;
      _lecture = access.lecture;

      // LIVE lectures hand off to the live classroom.
      if (_allowed && _lecture!.type == LectureType.live) {
        context.pushReplacement('/live/${widget.lectureId}');
        return;
      }

      if (_allowed) {
        _loadRecordings();
        await _setupMedia(_lecture!, access.watchedSeconds);
        if (_lecture!.courseId.isNotEmpty) {
          try {
            final detail = await CoursesApi.get(_lecture!.courseId);
            _course = detail.course;
          } catch (_) {}
        }
      }
    } catch (_) {
      toast.error('Unable to open this lecture.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setupMedia(Lecture lecture, int seekSeconds) async {
    if ((lecture.type == LectureType.recorded ||
            lecture.type == LectureType.stream) &&
        lecture.videoUrl != null &&
        lecture.videoUrl!.isNotEmpty) {
      final controller =
          VideoPlayerController.networkUrl(Uri.parse(lecture.videoUrl!));
      await controller.initialize();
      if (!mounted) return;
      _videoController = controller;
      _videoController!.addListener(_videoListener);
      if (seekSeconds > 0) {
        await _videoController!.seekTo(Duration(seconds: seekSeconds));
      }
      final ratio = controller.value.aspectRatio;
      // Use native video aspect ratio (portrait for mobile recordings, landscape for desktop)
      final effectiveRatio = (ratio.isNaN || ratio.isInfinite || ratio <= 0) ? 9 / 16 : ratio;
      _chewieController = ChewieController(
        videoPlayerController: controller,
        autoPlay: false,
        looping: false,
        aspectRatio: effectiveRatio,
        allowFullScreen: true,
        allowPlaybackSpeedChanging: true,
        materialProgressColors: ChewieProgressColors(
          playedColor: AppColors.brand500,
          handleColor: AppColors.brand600,
          bufferedColor: AppColors.ink200,
          backgroundColor: AppColors.ink100,
        ),
      );
    }
  }

  int _lastReportedSecond = -1;
  DateTime? _lastReportTime;

  void _videoListener() {
    if (_videoController == null || !_videoController!.value.isInitialized) return;
    final pos = _videoController!.value.position;
    final dur = _videoController!.value.duration;
    final currentSec = pos.inSeconds;

    if (currentSec == _lastReportedSecond) return;

    final now = DateTime.now();
    if (_lastReportTime == null || now.difference(_lastReportTime!).inSeconds >= 15) {
      _lastReportedSecond = currentSec;
      _lastReportTime = now;
      _reportProgress(currentSec, dur.inSeconds);
    }
  }

  Future<void> _reportProgress(int watchedSec, int durationSec) async {
    if (_lecture == null) return;
    try {
      await LecturesApi.reportProgress(_lecture!.id, watchedSec, durationSec);
    } catch (e) {
      debugPrint('Failed to report progress: $e');
    }
  }

  String _pdfProxyUrl(String docUrl) {
    final enc = Uri.encodeComponent(docUrl);
    return '${AppConfig.apiBase}/lectures/proxy-pdf/document.pdf?url=$enc';
  }

  void _disposePlayers() {
    if (_videoController != null && _videoController!.value.isInitialized) {
      final pos = _videoController!.value.position;
      final dur = _videoController!.value.duration;
      _reportProgress(pos.inSeconds, dur.inSeconds);
    }
    _videoController?.removeListener(_videoListener);
    _chewieController?.dispose();
    _videoController?.dispose();
    _chewieController = null;
    _videoController = null;
  }

  @override
  void dispose() {
    _disposePlayers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        foregroundColor: isDark ? Colors.white : AppColors.textPrimary,
        elevation: 0.5,
        leading: const BackButton(),
        title: Text(
          _lecture?.title ?? 'Lecture Player',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: AuroraBackground(
        child: _loading
            ? const Center(child: Spinner(size: 32))
            : !_allowed
                ? _LockedView(
                    onBrowse: () {
                      if (Navigator.canPop(context)) {
                        context.pop();
                      } else if (_lecture?.courseId.isNotEmpty == true) {
                        context.push('/courses/${_lecture!.courseId}');
                      } else {
                        context.go('/catalog');
                      }
                    },
                  )
                : _buildPlayer(),
      ),
    );
  }

  Widget _buildPlayer() {
    final lecture = _lecture!;
    final isDoc = lecture.type == LectureType.document;

    return ResponsiveBuilder(builder: (context, size, constraints) {
      // Determine whether to show side-by-side layout
      final showSide = size == ScreenSize.desktop ||
          size == ScreenSize.ultrawide;
      final sidebarW = size == ScreenSize.ultrawide ? 360.0 : 300.0;

      final player = _PlayerArea(
        lecture: lecture,
        chewie: _chewieController,
        pdfUrlBuilder: _pdfProxyUrl,
        recordings: _recordings,
      );

      // Document: no sidebar needed
      if (isDoc) {
        return SingleChildScrollView(child: player);
      }

      final playlist = _course == null
          ? const SizedBox.shrink()
          : _Playlist(
              course: _course!,
              currentId: lecture.id,
              onSelect: (id) => context.pushReplacement('/lectures/$id'),
            );

      if (showSide) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: SingleChildScrollView(child: player)),
            SizedBox(
              width: sidebarW,
              child: SingleChildScrollView(child: playlist),
            ),
          ],
        );
      }
      return SingleChildScrollView(
        child: Column(children: [player, playlist]),
      );
    });
  }
}

class _PlayerArea extends StatelessWidget {
  final Lecture lecture;
  final ChewieController? chewie;
  final String Function(String) pdfUrlBuilder;
  final List<Map<String, dynamic>> recordings;

  const _PlayerArea({
    required this.lecture,
    required this.chewie,
    required this.pdfUrlBuilder,
    required this.recordings,
  });

  @override
  Widget build(BuildContext context) {
    Widget media;
    if (lecture.type == LectureType.document &&
        lecture.documentUrl != null &&
        lecture.documentUrl!.isNotEmpty) {
      final url = lecture.documentUrl!;
      final lower = url.toLowerCase();
      if (lower.endsWith('.pdf')) {
        final pdfUrl = pdfUrlBuilder(url);
        media = SizedBox(
          height: 520,
          child: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.line),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: PdfViewer(url: pdfUrl),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Material(
                  elevation: 4,
                  shadowColor: Colors.black38,
                  borderRadius: BorderRadius.circular(30),
                  color: AppColors.brand600,
                  child: IconButton(
                    icon: const Icon(Icons.fullscreen_rounded, color: Colors.white, size: 24),
                    tooltip: 'Open Fullscreen',
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FileViewerPage(
                            url: url,
                            fileName: lecture.title.endsWith('.pdf') ? lecture.title : '${lecture.title}.pdf',
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      } else if (lower.endsWith('.doc') ||
          lower.endsWith('.docx') ||
          lower.endsWith('.ppt') ||
          lower.endsWith('.pptx') ||
          lower.endsWith('.xls') ||
          lower.endsWith('.xlsx')) {
        final ext = url.split('?').first.split('.').last.toLowerCase();
        media = _DocFallback(
          label: 'Open document',
          onOpen: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => FileViewerPage(
                  url: url,
                  fileName: '${lecture.title}.$ext',
                ),
              ),
            );
          },
        );
      } else {
        final ext = url.split('?').first.split('.').last.toLowerCase();
        media = _DocFallback(
          label: 'Open file',
          onOpen: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => FileViewerPage(
                  url: url,
                  fileName: '${lecture.title}.$ext',
                ),
              ),
            );
          },
        );
      }
    } else if (chewie != null) {
      // Let the video fill its natural aspect ratio; works for portrait (9:16) and landscape (16:9)
      final ratio = chewie!.aspectRatio ?? 9 / 16;
      media = ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: AspectRatio(
          aspectRatio: ratio,
          child: Chewie(controller: chewie!),
        ),
      );
    } else {
      media = Container(
        height: 220,
        color: AppColors.ink900,
        alignment: Alignment.center,
        child: const Text('No media available',
            style: TextStyle(color: Colors.white70)),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          media,
          const SizedBox(height: 16),
          Row(
            children: [
              AppBadge(lectureTypeToUiString(lecture.type),
                  tone: BadgeTone.brand),
            ],
          ),
          const SizedBox(height: 8),
          Text(lecture.title,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800)),
          if (lecture.description != null &&
              lecture.description!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(lecture.description!,
                style: const TextStyle(
                    color: AppColors.ink600, height: 1.5)),
          ],
          if (lecture.type == LectureType.document) ...[
            const SizedBox(height: 16),
            _MarkCompleteButton(lecture: lecture),
          ],
          if (recordings.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'Session Recordings',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 12),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recordings.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final rec = recordings[index];
                final url = (rec['cloudinaryUrl'] ?? '').toString();
                final durationSec = rec['durationSec'] as int? ?? 0;
                final fileSizeMb = rec['fileSizeMb'] as num? ?? 0.0;
                final sessionType = (rec['sessionType'] ?? 'interactive').toString();
                final dateStr = (rec['createdAt'] ?? '').toString();

                String title = 'Recorded Interactive Session';
                if (sessionType == 'livestream') {
                  title = 'Recorded Live Stream';
                }

                String dateLabel = dateStr;
                try {
                  final dt = DateTime.parse(dateStr).toLocal();
                  final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
                  final hr = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
                  final min = dt.minute.toString().padLeft(2, '0');
                  final period = dt.hour >= 12 ? 'PM' : 'AM';
                  dateLabel = '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hr:$min $period';
                } catch (_) {}

                final displayTitle = '$title — $dateLabel';

                final durationMin = durationSec ~/ 60;
                final durationSecs = durationSec % 60;
                final durationLabel = durationMin > 0 
                    ? '$durationMin m $durationSecs s'
                    : '$durationSecs s';

                final sizeLabel = '${fileSizeMb.toStringAsFixed(1)} MB';

                String thumbnailUrl = '';
                if (url.isNotEmpty) {
                  final urlParts = url.split('/video/upload/');
                  if (urlParts.length > 1) {
                    final pathParts = urlParts[1].split('.');
                    if (pathParts.isNotEmpty) {
                      pathParts.removeLast(); // remove .mp4
                      thumbnailUrl = '${urlParts[0]}/video/upload/so_2/${pathParts.join('.')}.jpg';
                    }
                  }
                }

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 80,
                          height: 50,
                          color: Colors.black38,
                          child: thumbnailUrl.isNotEmpty
                              ? Image.network(
                                  thumbnailUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Center(
                                    child: Icon(Icons.video_library, color: Colors.white24, size: 24),
                                  ),
                                )
                              : const Center(
                                  child: Icon(Icons.video_library, color: Colors.white24, size: 24),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayTitle,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$durationLabel  •  $sizeLabel',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.play_circle_fill, color: Colors.red, size: 30),
                        onPressed: () {
                          context.push('/recordings/play?videoUrl=${Uri.encodeComponent(url)}&title=${Uri.encodeComponent(displayTitle)}');
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _MarkCompleteButton extends StatefulWidget {
  final Lecture lecture;
  const _MarkCompleteButton({required this.lecture});

  @override
  State<_MarkCompleteButton> createState() => _MarkCompleteButtonState();
}

class _MarkCompleteButtonState extends State<_MarkCompleteButton> {
  bool _completed = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _completed = widget.lecture.completed;
  }

  @override
  void didUpdateWidget(covariant _MarkCompleteButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lecture.id != widget.lecture.id) {
      setState(() {
        _completed = widget.lecture.completed;
      });
    }
  }

  Future<void> _markComplete() async {
    setState(() => _loading = true);
    try {
      await LecturesApi.reportProgress(widget.lecture.id, 1, 1);
      setState(() => _completed = true);
      toast.success('Lecture marked as completed!');
    } catch (e) {
      toast.error('Failed to update progress: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_completed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.green.withAlpha(20),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.green.withAlpha(55)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.check_circle_rounded, color: Colors.green, size: 16),
            SizedBox(width: 8),
            Text(
              'Completed',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    return AppButton(
      loading: _loading,
      onPressed: _markComplete,
      child: const Text('Mark as Complete'),
    );
  }
}

class _FullscreenPdfPage extends StatelessWidget {
  final String title;
  final String pdfUrl;
  const _FullscreenPdfPage({required this.title, required this.pdfUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.grey[900],
        foregroundColor: Colors.white,
        title: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      body: SafeArea(
        child: PdfViewer(url: pdfUrl),
      ),
    );
  }
}

class _DocFallback extends StatelessWidget {
  final String label;
  final VoidCallback onOpen;
  const _DocFallback({required this.label, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 240,
      color: AppColors.ink100,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.description_rounded,
              size: 48, color: AppColors.ink400),
          const SizedBox(height: 12),
          AppButton(
              icon: Icons.open_in_new, onPressed: onOpen, child: Text(label)),
        ],
      ),
    );
  }
}

class _Playlist extends StatelessWidget {
  final Course course;
  final String currentId;
  final ValueChanged<String> onSelect;
  const _Playlist({
    required this.course,
    required this.currentId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final lectures = [...course.lectures]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(course.title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15)),
            ),
            const Divider(height: 1, color: AppColors.line),
            for (final l in lectures)
              InkWell(
                onTap: () => onSelect(l.id),
                child: Container(
                  color: l.id == currentId
                      ? AppColors.brand50
                      : Colors.transparent,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Icon(
                        l.type == LectureType.document
                            ? Icons.description_outlined
                            : l.type == LectureType.live
                                ? Icons.sensors_rounded
                                : Icons.play_circle_outline,
                        size: 18,
                        color: l.id == currentId
                            ? AppColors.brand600
                            : AppColors.ink400,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(l.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: l.id == currentId
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: l.id == currentId
                                    ? AppColors.brand700
                                    : AppColors.ink700)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LockedView extends StatelessWidget {
  final VoidCallback onBrowse;
  const _LockedView({required this.onBrowse});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_rounded, size: 48, color: AppColors.ink300),
          const SizedBox(height: 12),
          const Text('This lecture is locked',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('Enroll in the course to access this lecture.',
              style: TextStyle(color: AppColors.ink500)),
          const SizedBox(height: 16),
          AppButton(onPressed: onBrowse, child: const Text('View course')),
        ],
      ),
    );
  }
}
