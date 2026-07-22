import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:saver_gallery/saver_gallery.dart';
import 'package:share_plus/share_plus.dart';

class LectureRecordingsPlayer extends StatefulWidget {
  final String videoUrl;
  final String title;

  const LectureRecordingsPlayer({
    super.key,
    required this.videoUrl,
    required this.title,
  });

  @override
  State<LectureRecordingsPlayer> createState() => _LectureRecordingsPlayerState();
}

class _LectureRecordingsPlayerState extends State<LectureRecordingsPlayer> {
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;
  bool _isLoading = true;

  // Download state
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  String _downloadStatusText = '';
  CancelToken? _cancelToken;
  String? _tempFilePath;

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    try {
      _videoPlayerController = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
      await _videoPlayerController!.initialize();

      _chewieController = ChewieController(
        videoPlayerController: _videoPlayerController!,
        autoPlay: true,
        looping: false,
        aspectRatio: _videoPlayerController!.value.aspectRatio,
        allowPlaybackSpeedChanging: true,
        playbackSpeeds: const [0.5, 1.0, 1.5, 2.0],
        materialProgressColors: ChewieProgressColors(
          playedColor: Colors.red,
          handleColor: Colors.redAccent,
          backgroundColor: Colors.white24,
          bufferedColor: Colors.white54,
        ),
        placeholder: Container(
          color: Colors.black,
          child: const Center(
            child: CircularProgressIndicator(color: Colors.red),
          ),
        ),
      );

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('[Player] Error initializing video player: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load recording: $e')),
        );
      }
    }
  }

  Future<void> _startDownload() async {
    if (_isDownloading) return;

    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
      _downloadStatusText = 'Starting download...';
    });

    _cancelToken = CancelToken();
    final dio = Dio();

    try {
      final tempDir = await getTemporaryDirectory();
      final extension = widget.videoUrl.split('.').last.split('?').first;
      final safeTitle = widget.title.replaceAll(RegExp(r'[^\w\s\-]'), '').replaceAll(' ', '_');
      final fileName = '${safeTitle}_${DateTime.now().millisecondsSinceEpoch}.$extension';
      final savePath = '${tempDir.path}/$fileName';
      _tempFilePath = savePath;

      await dio.download(
        widget.videoUrl,
        savePath,
        cancelToken: _cancelToken,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            final progress = received / total;
            final receivedMb = (received / (1024 * 1024)).toStringAsFixed(2);
            final totalMb = (total / (1024 * 1024)).toStringAsFixed(2);
            setState(() {
              _downloadProgress = progress;
              _downloadStatusText = 'Downloaded $receivedMb MB of $totalMb MB (${(progress * 100).toStringAsFixed(0)}%)';
            });
          } else {
            final receivedMb = (received / (1024 * 1024)).toStringAsFixed(2);
            setState(() {
              _downloadProgress = 0.0;
              _downloadStatusText = 'Downloaded $receivedMb MB (size unknown)';
            });
          }
        },
      );

      // Save to gallery
      final result = await SaverGallery.saveFile(
        filePath: savePath,
        fileName: fileName,
        androidRelativePath: 'Movies/EduMeet Recordings',
        skipIfExists: false,
      );

      if (mounted) {
        if (result.isSuccess == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Saved to gallery successfully! 🎬'),
              action: SnackBarAction(
                label: 'Share',
                onPressed: () {
                  Share.shareXFiles([XFile(savePath)], text: widget.title);
                },
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to save video to gallery.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        if (CancelToken.isCancel(e as DioException)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Download canceled.')),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Download failed: $e')),
          );
        }
      }
      _cleanupTempFile();
    } finally {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
      }
    }
  }

  void _cancelDownload() {
    _cancelToken?.cancel();
    _cleanupTempFile();
  }

  void _cleanupTempFile() {
    if (_tempFilePath != null) {
      final file = File(_tempFilePath!);
      if (file.existsSync()) {
        try {
          file.deleteSync();
        } catch (_) {}
      }
      _tempFilePath = null;
    }
  }

  @override
  void dispose() {
    _videoPlayerController?.dispose();
    _chewieController?.dispose();
    _cleanupTempFile();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          widget.title,
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (!_isLoading)
            IconButton(
              icon: const Icon(Icons.download, color: Colors.white),
              tooltip: 'Download Recording',
              onPressed: _startDownload,
            ),
        ],
      ),
      body: Stack(
        children: [
          Center(
            child: _isLoading
                ? const CircularProgressIndicator(color: Colors.red)
                : _chewieController != null
                    ? Chewie(controller: _chewieController!)
                    : const Text(
                        'Failed to play video',
                        style: TextStyle(color: Colors.white),
                      ),
          ),
          if (_isDownloading)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.75),
                child: Center(
                  child: Card(
                    color: const Color(0xFF1E293B),
                    margin: const EdgeInsets.symmetric(horizontal: 32),
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Downloading Lecture',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                          ),
                          const SizedBox(height: 16),
                          if (_downloadProgress > 0.0)
                            LinearProgressIndicator(
                              value: _downloadProgress,
                              color: Colors.red,
                              backgroundColor: Colors.white12,
                            )
                          else
                            const LinearProgressIndicator(
                              color: Colors.red,
                              backgroundColor: Colors.white12,
                            ),
                          const SizedBox(height: 12),
                          Text(
                            _downloadStatusText,
                            style: const TextStyle(color: Colors.white70, fontSize: 14),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: _cancelDownload,
                                child: const Text(
                                  'Cancel',
                                  style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          )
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
}
