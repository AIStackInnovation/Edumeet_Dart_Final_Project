import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:chewie/chewie.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/toast.dart';

class FileViewerPage extends StatefulWidget {
  final String url;
  final String fileName;
  final String? fileType; // image, video, pdf, file, etc.

  const FileViewerPage({
    super.key,
    required this.url,
    required this.fileName,
    this.fileType,
  });

  @override
  State<FileViewerPage> createState() => _FileViewerPageState();
}

class _FileViewerPageState extends State<FileViewerPage> {
  late final String _ext;
  late final String _category;

  // State flags
  bool _isLoading = true;
  String? _errorMsg;
  double _downloadProgress = 0.0;
  File? _localFile;

  // View-specific controllers
  PdfController? _pdfController;
  int _pdfPageCount = 0;
  int _pdfCurrentPage = 1;

  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;

  WebViewController? _webViewController;
  bool _webViewFailed = false;

  // Audio state
  bool _isPlayingAudio = false;
  Duration _audioPosition = Duration.zero;
  Duration _audioDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ext = widget.fileName.split('.').last.toLowerCase();
    _category = _determineCategory(widget.fileType, _ext);
    _initializeViewer();
  }

  String _determineCategory(String? passedType, String ext) {
    if (passedType != null) {
      if (passedType == 'image' || passedType == 'pdf' || passedType == 'video') return passedType;
    }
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

  Future<void> _initializeViewer() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMsg = null;
      });

      if (_category == 'image') {
        // CachedNetworkImage handles its own caching/loading.
        setState(() {
          _isLoading = false;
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
          _isLoading = false;
        });
      } else if (_category == 'video') {
        _videoPlayerController = VideoPlayerController.networkUrl(Uri.parse(widget.url));
        await _videoPlayerController!.initialize();
        _chewieController = ChewieController(
          videoPlayerController: _videoPlayerController!,
          autoPlay: true,
          looping: false,
        );
        setState(() {
          _isLoading = false;
        });
      } else if (_category == 'audio') {
        _videoPlayerController = VideoPlayerController.networkUrl(Uri.parse(widget.url));
        await _videoPlayerController!.initialize();
        _videoPlayerController!.addListener(() {
          if (mounted) {
            setState(() {
              _audioPosition = _videoPlayerController!.value.position;
              _audioDuration = _videoPlayerController!.value.duration;
              _isPlayingAudio = _videoPlayerController!.value.isPlaying;
            });
          }
        });
        setState(() {
          _isLoading = false;
        });
      } else if (_category == 'doc') {
        final encodedUrl = Uri.encodeComponent(widget.url);
        final viewerUrl = 'https://docs.google.com/viewer?embedded=true&url=$encodedUrl';
        _webViewController = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageFinished: (_) {
                if (mounted) {
                  setState(() {
                    _isLoading = false;
                  });
                }
              },
              onWebResourceError: (error) {
                if (mounted) {
                  setState(() {
                    _webViewFailed = true;
                    _isLoading = false;
                  });
                }
              },
            ),
          )
          ..loadRequest(Uri.parse(viewerUrl));
      } else if (_category == 'txt') {
        await _downloadFileWithProgress();
        setState(() {
          _isLoading = false;
        });
      } else {
        // Fallback file card
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'Failed to load file: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _downloadFileWithProgress() async {
    final cacheManager = DefaultCacheManager();
    final fileInfo = await cacheManager.getFileFromCache(widget.url);

    if (fileInfo != null) {
      _localFile = fileInfo.file;
      _downloadProgress = 1.0;
      return;
    }

    // Stream download to track progress percentage
    final client = http.Client();
    final response = await client.send(http.Request('GET', Uri.parse(widget.url)));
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
    final tempFile = File('${tempDir.path}/temp_${DateTime.now().millisecondsSinceEpoch}_${widget.fileName}');
    await tempFile.writeAsBytes(bytesList);
    
    // Put into cache manually
    await cacheManager.putFile(widget.url, Uint8List.fromList(bytesList), fileExtension: _ext);
    
    _localFile = tempFile;
    client.close();
  }

  Future<void> _saveToDevice() async {
    try {
      if (kIsWeb) {
        if (await canLaunchUrl(Uri.parse(widget.url))) {
          await launchUrl(Uri.parse(widget.url), mode: LaunchMode.externalApplication);
        }
        return;
      }

      // Permissions check
      if (Platform.isAndroid) {
        await Permission.storage.request();
      }

      toast.info('Downloading file...');
      
      // Get directory to save
      Directory? targetDir;
      if (Platform.isAndroid) {
        targetDir = Directory('/storage/emulated/0/Download');
        if (!await targetDir.exists()) {
          targetDir = await getExternalStorageDirectory();
        }
      } else {
        targetDir = await getApplicationDocumentsDirectory();
      }

      if (targetDir == null) throw Exception('Unable to locate download directory.');

      final savePath = '${targetDir.path}/${widget.fileName}';
      final fileInfo = await DefaultCacheManager().getFileFromCache(widget.url);
      
      if (fileInfo != null) {
        await fileInfo.file.copy(savePath);
      } else {
        final res = await http.get(Uri.parse(widget.url));
        if (res.statusCode >= 400) throw Exception('Download failed (${res.statusCode})');
        final file = File(savePath);
        await file.writeAsBytes(res.bodyBytes);
      }

      toast.success('Saved file to: $savePath');
    } catch (e) {
      toast.error('Could not save file: ${e.toString()}');
    }
  }

  @override
  void dispose() {
    _pdfController?.dispose();
    _chewieController?.dispose();
    _videoPlayerController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0F111E) : Colors.grey[50]!;

    return Scaffold(
      backgroundColor: _category == 'image' ? Colors.black : bg,
      appBar: AppBar(
        backgroundColor: _category == 'image' ? Colors.black87 : AppColors.surface,
        elevation: 0.5,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.fileName,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _category == 'image' ? Colors.white : AppColors.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            if (_category == 'pdf' && _pdfPageCount > 0)
              Text(
                'Page $_pdfCurrentPage of $_pdfPageCount',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: Colors.grey,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_rounded),
            color: _category == 'image' ? Colors.white : AppColors.primary,
            onPressed: _saveToDevice,
            tooltip: 'Download to device',
          ),
        ],
      ),
      body: _errorMsg != null
          ? _buildErrorView()
          : _isLoading
              ? _buildLoadingView()
              : _buildContentView(),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 56),
            const SizedBox(height: 16),
            Text(
              _errorMsg ?? "Couldn't load this file.",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _initializeViewer,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          if (_downloadProgress > 0 && _downloadProgress < 1.0)
            Text(
              'Downloading file… ${(_downloadProgress * 100).toStringAsFixed(0)}%',
              style: GoogleFonts.inter(fontSize: 13, color: Colors.grey),
            )
          else
            Text(
              'Loading viewer…',
              style: GoogleFonts.inter(fontSize: 13, color: Colors.grey),
            ),
        ],
      ),
    );
  }

  Widget _buildContentView() {
    switch (_category) {
      case 'image':
        return _buildImageView();
      case 'pdf':
        return _buildPdfView();
      case 'video':
        return _buildVideoView();
      case 'audio':
        return _buildAudioView();
      case 'doc':
        return _buildDocView();
      case 'txt':
        return _buildTxtView();
      default:
        return _buildFallbackView();
    }
  }

  Widget _buildImageView() {
    return Container(
      color: Colors.black,
      child: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: CachedNetworkImage(
            imageUrl: widget.url,
            fit: BoxFit.contain,
            placeholder: (_, __) => const Center(child: CircularProgressIndicator(color: Colors.white)),
            errorWidget: (_, __, ___) => const Icon(Icons.broken_image_rounded, color: Colors.white, size: 48),
          ),
        ),
      ),
    );
  }

  Widget _buildPdfView() {
    if (_pdfController == null) return _buildFallbackView();
    return PdfView(
      controller: _pdfController!,
      scrollDirection: Axis.vertical,
      onPageChanged: (page) {
        setState(() {
          _pdfCurrentPage = page;
        });
      },
    );
  }

  Widget _buildVideoView() {
    if (_chewieController == null) return _buildFallbackView();
    return Center(
      child: AspectRatio(
        aspectRatio: _videoPlayerController!.value.aspectRatio,
        child: Chewie(controller: _chewieController!),
      ),
    );
  }

  Widget _buildAudioView() {
    if (_videoPlayerController == null) return _buildFallbackView();
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(20),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.audiotrack_rounded,
                size: 56,
                color: AppColors.primary,
              ),
              const SizedBox(height: 16),
              Text(
                widget.fileName,
                style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Slider(
                value: _audioPosition.inMilliseconds.toDouble(),
                max: _audioDuration.inMilliseconds.toDouble(),
                onChanged: (val) {
                  _videoPlayerController!.seekTo(Duration(milliseconds: val.toInt()));
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_formatDuration(_audioPosition), style: GoogleFonts.inter(fontSize: 11, color: Colors.grey)),
                  Text(_formatDuration(_audioDuration), style: GoogleFonts.inter(fontSize: 11, color: Colors.grey)),
                ],
              ),
              const SizedBox(height: 12),
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.primary,
                child: IconButton(
                  icon: Icon(
                    _isPlayingAudio ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                  onPressed: () {
                    if (_isPlayingAudio) {
                      _videoPlayerController!.pause();
                    } else {
                      _videoPlayerController!.play();
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.toString().padLeft(2, '0');
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Widget _buildDocView() {
    if (_webViewFailed) return _buildFallbackView();
    if (_webViewController == null) return _buildFallbackView();
    return WebViewWidget(controller: _webViewController!);
  }

  Widget _buildTxtView() {
    if (_localFile == null) return _buildFallbackView();
    return FutureBuilder<String>(
      future: _localFile!.readAsString(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error rendering text: ${snapshot.error}'));
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: SelectableText(
            snapshot.data ?? '',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          ),
        );
      },
    );
  }

  Widget _buildFallbackView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.withAlpha(40)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.insert_drive_file_rounded,
                size: 64,
                color: Colors.grey,
              ),
              const SizedBox(height: 16),
              Text(
                widget.fileName,
                style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'This file type ($_ext) cannot be previewed in the app.',
                style: GoogleFonts.inter(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _saveToDevice,
                icon: const Icon(Icons.download_rounded),
                label: const Text('Save to Device'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
