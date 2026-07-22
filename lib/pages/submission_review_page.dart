import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:chewie/chewie.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/assignment_models.dart';
import '../services/assignments_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../services/socket_service.dart';
import 'file_viewer_page.dart';

class SubmissionReviewPage extends StatefulWidget {
  final Submission submission;
  final int maxMarks;
  final String studentName;

  const SubmissionReviewPage({
    super.key,
    required this.submission,
    required this.maxMarks,
    required this.studentName,
  });

  @override
  State<SubmissionReviewPage> createState() => _SubmissionReviewPageState();
}

class _SubmissionReviewPageState extends State<SubmissionReviewPage> {
  // Grading Controllers
  late final TextEditingController _gradeController;
  late final TextEditingController _feedbackController;
  bool _isSaving = false;

  // File Preview state
  late final String _ext;
  late final String _category;
  bool _isFileLoading = true;
  String? _fileError;
  double _downloadProgress = 0.0;
  File? _localFile;

  // PDF Viewer
  PdfController? _pdfController;
  int _pdfPageCount = 0;
  int _pdfCurrentPage = 1;

  // Video Player
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;

  // Webview for Docs
  WebViewController? _webViewController;
  bool _webViewFailed = false;

  late Submission _activeSubmission;
  io.Socket? _socket;
  bool _showReloadBanner = false;

  @override
  void initState() {
    super.initState();
    _activeSubmission = widget.submission;
    _gradeController = TextEditingController(
      text: _activeSubmission.grade != null ? _activeSubmission.grade.toString() : '',
    );
    _feedbackController = TextEditingController(
      text: _activeSubmission.feedback ?? '',
    );

    _ext = _activeSubmission.fileName.split('.').last.toLowerCase();
    _category = _determineCategory(_ext);
    _initializeFilePreview();
    _setupSocket();
  }

  String _determineCategory(String ext) {
    const imageExts = {'jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', 'heif', 'bmp'};
    const videoExts = {'mp4', 'mov', 'mkv', 'webm', 'avi', 'm4v'};
    const audioExts = {'mp3', 'm4a', 'aac', 'wav', 'ogg'};
    const docExts = {'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx'};

    if (imageExts.contains(ext)) return 'image';
    if (videoExts.contains(ext)) return 'video';
    if (ext == 'pdf') return 'pdf';
    if (audioExts.contains(ext)) return 'audio';
    if (docExts.contains(ext)) return 'doc';
    if (ext == 'txt') return 'txt';
    return 'unknown';
  }

  Future<void> _initializeFilePreview() async {
    try {
      setState(() {
        _isFileLoading = true;
        _fileError = null;
      });

      if (_category == 'image') {
        setState(() {
          _isFileLoading = false;
        });
      } else if (_category == 'pdf') {
        await _downloadFileWithProgress();
        if (_localFile != null) {
          _pdfController = PdfController(
            document: PdfDocument.openFile(_localFile!.path),
          );
          _pdfPageCount = _pdfController!.pagesCount ?? 0;
        }
        setState(() {
          _isFileLoading = false;
        });
      } else if (_category == 'video') {
        _videoPlayerController = VideoPlayerController.networkUrl(Uri.parse(_activeSubmission.fileUrl));
        await _videoPlayerController!.initialize();
        _chewieController = ChewieController(
          videoPlayerController: _videoPlayerController!,
          autoPlay: false,
          looping: false,
        );
        setState(() {
          _isFileLoading = false;
        });
      } else if (_category == 'doc') {
        final encodedUrl = Uri.encodeComponent(_activeSubmission.fileUrl);
        final viewerUrl = 'https://docs.google.com/viewer?embedded=true&url=$encodedUrl';
        _webViewController = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageFinished: (_) {
                if (mounted) {
                  setState(() {
                    _isFileLoading = false;
                  });
                }
              },
              onWebResourceError: (error) {
                if (mounted) {
                  setState(() {
                    _webViewFailed = true;
                    _isFileLoading = false;
                  });
                }
              },
            ),
          )
          ..loadRequest(Uri.parse(viewerUrl));
      } else {
        setState(() {
          _isFileLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _fileError = 'Unable to load preview: ${e.toString()}';
          _isFileLoading = false;
        });
      }
    }
  }

  Future<void> _downloadFileWithProgress() async {
    final cacheManager = DefaultCacheManager();
    final fileInfo = await cacheManager.getFileFromCache(_activeSubmission.fileUrl);

    if (fileInfo != null) {
      _localFile = fileInfo.file;
      _downloadProgress = 1.0;
      return;
    }

    final client = http.Client();
    final response = await client.send(http.Request('GET', Uri.parse(_activeSubmission.fileUrl)));
    final totalBytes = response.contentLength ?? 0;
    int receivedBytes = 0;

    final bytesList = <int>[];
    await response.stream.listen(
      (chunk) {
        bytesList.addAll(chunk);
        receivedBytes += chunk.length;
        if (mounted && totalBytes > 0) {
          setState(() {
            _downloadProgress = (receivedBytes / totalBytes).clamp(0.0, 1.0);
          });
        }
      },
      cancelOnError: true,
    ).asFuture();

    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/temp_sub_${_activeSubmission.id}_${_activeSubmission.fileName}');
    await tempFile.writeAsBytes(bytesList);
    
    await cacheManager.putFile(_activeSubmission.fileUrl, Uint8List.fromList(bytesList), fileExtension: _ext);
    
    _localFile = tempFile;
    client.close();
  }

  Future<void> _saveReview() async {
    final gradeVal = int.tryParse(_gradeController.text);
    if (gradeVal == null || gradeVal < 0 || gradeVal > widget.maxMarks) {
      toast.error('Grade must be between 0 and ${widget.maxMarks}');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await AssignmentsApi.grade(
        _activeSubmission.id,
        gradeVal,
        _feedbackController.text.trim(),
      );
      toast.success('Review saved successfully!');
      if (mounted) {
        Navigator.pop(context, true); // return true to trigger reload on parent
      }
    } catch (e) {
      toast.error('Failed to save review: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _setupSocket() {
    _socket = getSocket();
    
    _socket?.on('connect', (_) => _reloadSubmission());
    _socket?.on('reconnect', (_) => _reloadSubmission());

    _socket?.on('submission:replaced', (data) {
      final assignmentId = data['assignmentId']?.toString();
      final studentId = data['studentId']?.toString();
      
      if (assignmentId == _activeSubmission.assignmentId &&
          studentId == _activeSubmission.studentId &&
          mounted) {
        setState(() {
          _showReloadBanner = true;
        });
      }
    });
  }

  Future<void> _reloadSubmission() async {
    try {
      setState(() {
        _isFileLoading = true;
        _showReloadBanner = false;
        _fileError = null;
      });
      
      _pdfController?.dispose();
      _pdfController = null;
      _chewieController?.dispose();
      _chewieController = null;
      _videoPlayerController?.dispose();
      _videoPlayerController = null;

      final details = await AssignmentsApi.getDetail(_activeSubmission.assignmentId);
      final roster = List<Map<String, dynamic>>.from(details['roster'] ?? []);
      final item = roster.firstWhere(
        (e) => (e['student'] as Map)['id']?.toString() == _activeSubmission.studentId,
        orElse: () => throw Exception('Submission not found in roster'),
      );
      final newSub = item['submission'] as Submission;
      
      setState(() {
        _activeSubmission = newSub;
        _gradeController.text = newSub.grade != null ? newSub.grade.toString() : '';
        _feedbackController.text = newSub.feedback ?? '';
      });
      
      _initializeFilePreview();
      toast.info('Student solution updated.');
    } catch (e) {
      if (mounted) {
        setState(() {
          _fileError = 'Failed to reload: $e';
          _isFileLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _socket?.off('connect');
    _socket?.off('reconnect');
    _socket?.off('submission:replaced');
    _pdfController?.dispose();
    _chewieController?.dispose();
    _videoPlayerController?.dispose();
    _gradeController.dispose();
    _feedbackController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.sizeOf(context).width < 900;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Submission: ${widget.studentName}',
          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          if (_showReloadBanner)
            Container(
              color: const Color(0xFFF59E0B),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Student uploaded a new version — tap to reload',
                      style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                  TextButton(
                    onPressed: _reloadSubmission,
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFFF59E0B),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Reload'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: AuroraBackground(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: isMobile
                        ? Column(
                            children: [
                              _buildReviewPanel(isDark),
                              const SizedBox(height: 16),
                              _buildRemarkPanel(isDark),
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 3, child: _buildReviewPanel(isDark)),
                              const SizedBox(width: 16),
                              Expanded(flex: 2, child: _buildRemarkPanel(isDark)),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewPanel(bool isDark) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'STUDENT SUBMISSION',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF6366F1),
                ),
              ),
              if (_activeSubmission.isLate)
                const AppBadge('LATE', tone: BadgeTone.danger)
              else
                const AppBadge('ON TIME', tone: BadgeTone.success),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _activeSubmission.fileName,
            style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          Text(
            'Submitted: ${DateFormat('MMM d, yyyy - hh:mm a').format(_activeSubmission.submittedAt.toLocal())}',
            style: GoogleFonts.inter(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          // Inline preview window
          Container(
            height: 480,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F111E) : Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.withAlpha(40)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: _buildFilePreviewContent(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilePreviewContent() {
    if (_fileError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 40),
              const SizedBox(height: 8),
              Text(_fileError!, textAlign: TextAlign.center, style: GoogleFonts.inter(fontSize: 12)),
            ],
          ),
        ),
      );
    }

    if (_isFileLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            if (_downloadProgress > 0 && _downloadProgress < 1.0)
              Text('Downloading preview… ${(_downloadProgress * 100).toStringAsFixed(0)}%'),
          ],
        ),
      );
    }

    switch (_category) {
      case 'image':
        return InteractiveViewer(
          child: CachedNetworkImage(
            imageUrl: _activeSubmission.fileUrl,
            fit: BoxFit.contain,
            placeholder: (_, __) => const Center(child: Spinner()),
            errorWidget: (_, __, ___) => const Icon(Icons.broken_image),
          ),
        );
      case 'pdf':
        if (_pdfController == null) return const Center(child: Text('Error loading PDF'));
        return PdfView(
          controller: _pdfController!,
          scrollDirection: Axis.vertical,
          onPageChanged: (page) {
            setState(() {
              _pdfCurrentPage = page;
            });
          },
        );
      case 'video':
        if (_chewieController == null) return const Center(child: Text('Error loading Video'));
        return Center(
          child: AspectRatio(
            aspectRatio: _videoPlayerController!.value.aspectRatio,
            child: Chewie(controller: _chewieController!),
          ),
        );
      case 'doc':
        if (_webViewFailed || _webViewController == null) return _buildFallbackCard();
        return WebViewWidget(controller: _webViewController!);
      default:
        return _buildFallbackCard();
    }
  }

  Widget _buildFallbackCard() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.insert_drive_file_rounded, size: 48, color: Colors.grey),
          const SizedBox(height: 12),
          Text(_activeSubmission.fileName, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('No preview available in this panel.', style: GoogleFonts.inter(fontSize: 11, color: Colors.grey)),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => FileViewerPage(
                    url: _activeSubmission.fileUrl,
                    fileName: _activeSubmission.fileName,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: const Text('Open in Full Viewer'),
          ),
        ],
      ),
    );
  }

  Widget _buildRemarkPanel(bool isDark) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'GRADE & REMARK',
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF6366F1),
            ),
          ),
          const SizedBox(height: 16),
          // Marks input
          TextField(
            controller: _gradeController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Marks Obtained',
              hintText: '0 - ${widget.maxMarks}',
              border: const OutlineInputBorder(),
              suffixText: '/ ${widget.maxMarks}',
              floatingLabelBehavior: FloatingLabelBehavior.always,
            ),
            style: GoogleFonts.inter(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          // Feedback/Remarks input
          TextField(
            controller: _feedbackController,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Remarks / Comments',
              hintText: 'Type corrections, notes, or feedback...',
              border: OutlineInputBorder(),
              floatingLabelBehavior: FloatingLabelBehavior.always,
            ),
            style: GoogleFonts.inter(fontSize: 13),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              onPressed: _isSaving ? null : _saveReview,
              child: _isSaving
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Spinner(size: 16, color: Colors.white),
                        SizedBox(width: 8),
                        Text('Saving...'),
                      ],
                    )
                  : const Text('Save Review'),
            ),
          ),
        ],
      ),
    );
  }
}
