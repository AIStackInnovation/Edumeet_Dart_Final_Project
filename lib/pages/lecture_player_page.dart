import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../config.dart';
import '../models/models.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/badge.dart';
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
        await _setupMedia(_lecture!);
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

  Future<void> _setupMedia(Lecture lecture) async {
    if ((lecture.type == LectureType.recorded ||
            lecture.type == LectureType.stream) &&
        lecture.videoUrl != null &&
        lecture.videoUrl!.isNotEmpty) {
      final controller =
          VideoPlayerController.networkUrl(Uri.parse(lecture.videoUrl!));
      await controller.initialize();
      if (!mounted) return;
      _videoController = controller;
      _chewieController = ChewieController(
        videoPlayerController: controller,
        autoPlay: false,
        looping: false,
        aspectRatio: controller.value.aspectRatio == 0
            ? 16 / 9
            : controller.value.aspectRatio,
        materialProgressColors: ChewieProgressColors(
          playedColor: AppColors.brand500,
          handleColor: AppColors.brand600,
          bufferedColor: AppColors.ink200,
          backgroundColor: AppColors.ink100,
        ),
      );
    }
  }

  String _pdfProxyUrl(String docUrl) {
    final enc = Uri.encodeComponent(docUrl);
    return '${AppConfig.apiBase}/lectures/proxy-pdf/document.pdf?url=$enc';
  }

  void _disposePlayers() {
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
    return AppScaffold(
      body: _loading
          ? const Center(child: Spinner(size: 32))
          : !_allowed
              ? _LockedView(
                  onBrowse: () {
                    if (Navigator.canPop(context)) {
                      context.pop();
                    } else if (_lecture?.courseId.isNotEmpty == true) {
                      context.go('/courses/${_lecture!.courseId}');
                    } else {
                      context.go('/catalog');
                    }
                  },
                )
              : _buildPlayer(),
    );
  }

  Widget _buildPlayer() {
    final lecture = _lecture!;
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth > 900;
      final player = _PlayerArea(
        lecture: lecture,
        chewie: _chewieController,
        pdfUrlBuilder: _pdfProxyUrl,
      );
      final playlist = _course == null
          ? const SizedBox.shrink()
          : _Playlist(
              course: _course!,
              currentId: lecture.id,
              onSelect: (id) => context.pushReplacement('/lectures/$id'),
            );
      if (wide) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: SingleChildScrollView(child: player)),
            SizedBox(
              width: 320,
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
  const _PlayerArea({
    required this.lecture,
    required this.chewie,
    required this.pdfUrlBuilder,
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
        media = AspectRatio(
          aspectRatio: 3 / 4,
          child: PdfViewer(url: pdfUrlBuilder(url)),
        );
      } else if (lower.endsWith('.doc') ||
          lower.endsWith('.docx') ||
          lower.endsWith('.ppt') ||
          lower.endsWith('.pptx') ||
          lower.endsWith('.xls') ||
          lower.endsWith('.xlsx')) {
        media = _DocFallback(
          label: 'Open document',
          onOpen: () {
            final src = Uri.encodeComponent(url);
            final office =
                'https://view.officeapps.live.com/op/embed.aspx?src=' + src;
            launchUrl(Uri.parse(office),
                mode: LaunchMode.externalApplication);
          },
        );
      } else {
        media = _DocFallback(
          label: 'Download file',
          onOpen: () => launchUrl(Uri.parse(url),
              mode: LaunchMode.externalApplication),
        );
      }
    } else if (chewie != null) {
      media = AspectRatio(
        aspectRatio: chewie!.aspectRatio ?? 16 / 9,
        child: Chewie(controller: chewie!),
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
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: media,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              AppBadge(lectureTypeToString(lecture.type),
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
        ],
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
