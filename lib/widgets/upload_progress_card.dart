import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/cloudinary_upload.dart';
import '../theme/app_theme.dart';

class UploadProgressCard extends StatelessWidget {
  final UploadState state;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;

  const UploadProgressCard({
    super.key,
    required this.state,
    this.onCancel,
    this.onRetry,
  });

  String _formatBytes(int bytes) {
    if (bytes <= 0) return "0 B";
    const suffixes = ["B", "KB", "MB", "GB"];
    var i = (log(bytes) / log(1024)).floor();
    i = i.clamp(0, suffixes.length - 1);
    return "${(bytes / pow(1024, i)).toStringAsFixed(1)} ${suffixes[i]}";
  }

  IconData _getFileIcon(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.pdf')) return Icons.picture_as_pdf_rounded;
    if (lower.endsWith('.mp4') || lower.endsWith('.mov') || lower.endsWith('.avi') || lower.endsWith('.mkv')) {
      return Icons.video_library_rounded;
    }
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg') || lower.endsWith('.png') || lower.endsWith('.webp')) {
      return Icons.image_rounded;
    }
    return Icons.insert_drive_file_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fileIcon = _getFileIcon(state.fileName);
    final sizeText = _formatBytes(state.fileSize);
    final sentText = _formatBytes(state.bytesSent);

    String statusText = '';
    Color statusColor = isDark ? Colors.white70 : AppColors.textSecondary;
    bool showCancel = state.status == UploadStatus.uploading || state.status == UploadStatus.preparing;

    switch (state.status) {
      case UploadStatus.preparing:
        statusText = 'Preparing…';
        break;
      case UploadStatus.uploading:
        statusText = 'Uploading… ${(state.percent * 100).toStringAsFixed(0)}%';
        break;
      case UploadStatus.processing:
        statusText = 'Processing…';
        break;
      case UploadStatus.done:
        statusText = 'Uploaded';
        statusColor = const Color(0xFF10B981);
        break;
      case UploadStatus.error:
        statusText = state.error ?? 'Upload failed';
        statusColor = const Color(0xFFEF4444);
        break;
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: state.status == UploadStatus.error
              ? const Color(0xFFEF4444).withAlpha(100)
              : (state.status == UploadStatus.done
                  ? const Color(0xFF10B981).withAlpha(100)
                  : AppColors.borderOf(context)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row: Icon, Filename, Size, Action (Cancel / Retry / Done Icon)
          Row(
            children: [
              Icon(fileIcon, size: 28, color: state.status == UploadStatus.error ? const Color(0xFFEF4444) : AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sizeText,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.secondaryTextOf(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (showCancel && onCancel != null)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: onCancel,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  splashRadius: 16,
                )
              else if (state.status == UploadStatus.error && onRetry != null)
                TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Retry',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                )
              else if (state.status == UploadStatus.done)
                const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 20),
            ],
          ),

          if (state.status != UploadStatus.done) ...[
            const SizedBox(height: 10),
            // Progress Bar
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: state.status == UploadStatus.error ? 0.0 : state.percent,
                minHeight: 6,
                backgroundColor: isDark ? Colors.white.withAlpha(20) : const Color(0xFFE2E8F0),
                valueColor: AlwaysStoppedAnimation(
                  state.status == UploadStatus.error
                      ? const Color(0xFFEF4444)
                      : (state.status == UploadStatus.processing
                          ? const Color(0xFF3B82F6)
                          : AppColors.primary),
                ),
              ),
            ),
            const SizedBox(height: 6),
            // Footer: Status and progress bytes
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    statusText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                  ),
                ),
                if (state.status == UploadStatus.uploading)
                  Text(
                    "$sentText / $sizeText",
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      color: AppColors.secondaryTextOf(context),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
