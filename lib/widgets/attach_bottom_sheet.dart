import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../theme/app_theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// AttachPickResult — unified result from any picker
// ─────────────────────────────────────────────────────────────────────────────
enum AttachSource { gallery, camera, document, video }

class AttachPickResult {
  final AttachSource source;
  final String? filePath;   // null on web
  final List<int>? bytes;   // fallback for web
  final String filename;
  final int fileSize;       // bytes

  const AttachPickResult({
    required this.source,
    this.filePath,
    this.bytes,
    required this.filename,
    required this.fileSize,
  });
}


// ─────────────────────────────────────────────────────────────────────────────
// AttachBottomSheet — WhatsApp-style 4-option modal
// ─────────────────────────────────────────────────────────────────────────────
class AttachBottomSheet {
  /// Shows the sheet and returns a picked file, or null if dismissed.
  static Future<AttachPickResult?> show(BuildContext context) async {
    final AttachSource? source = await showModalBottomSheet<AttachSource>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const _AttachSheetContent(),
    );
    if (source == null) return null;
    return _handleSource(context, source);
  }

  static Future<AttachPickResult?> _handleSource(
      BuildContext context, AttachSource source) async {
    final picker = ImagePicker();

    switch (source) {
      case AttachSource.gallery:
        final img = await picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 85,
        );
        if (img == null) return null;
        final file = File(img.path);
        return AttachPickResult(
          source: source,
          filePath: img.path,
          filename: img.name,
          fileSize: await file.length(),
        );

      case AttachSource.camera:
        final granted = await _requestCamera(context);
        if (!granted) return null;
        final img = await picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
        );
        if (img == null) return null;
        final file = File(img.path);
        return AttachPickResult(
          source: source,
          filePath: img.path,
          filename: img.name,
          fileSize: await file.length(),
        );

      case AttachSource.document:
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'zip', 'txt'],
          allowMultiple: false,
          withData: false,
        );
        if (result == null || result.files.isEmpty) return null;
        final f = result.files.first;
        return AttachPickResult(
          source: source,
          filePath: f.path,
          bytes: f.bytes != null ? List<int>.from(f.bytes!) : null,
          filename: f.name,
          fileSize: f.size,
        );

      case AttachSource.video:
        final vid = await picker.pickVideo(source: ImageSource.gallery);
        if (vid == null) return null;
        final file = File(vid.path);
        return AttachPickResult(
          source: source,
          filePath: vid.path,
          filename: vid.name,
          fileSize: await file.length(),
        );
    }
  }

  static Future<bool> _requestCamera(BuildContext context) async {
    var status = await Permission.camera.status;
    if (status.isGranted) return true;
    status = await Permission.camera.request();
    if (status.isGranted) return true;
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Camera permission denied. Enable it in Settings to take photos.',
            style: GoogleFonts.inter(),
          ),
          action: SnackBarAction(
            label: 'Settings',
            onPressed: openAppSettings,
          ),
        ),
      );
    }
    return false;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sheet UI
// ─────────────────────────────────────────────────────────────────────────────
class _AttachSheetContent extends StatelessWidget {
  const _AttachSheetContent();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1A1F30) : Colors.white;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(60),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _AttachOption(
                  icon: Icons.photo_library_rounded,
                  label: 'Gallery',
                  color: const Color(0xFF2196F3),
                  source: AttachSource.gallery,
                ),
                _AttachOption(
                  icon: Icons.photo_camera_rounded,
                  label: 'Camera',
                  color: const Color(0xFFE91E63),
                  source: AttachSource.camera,
                ),
                _AttachOption(
                  icon: Icons.description_rounded,
                  label: 'Document',
                  color: const Color(0xFF9C27B0),
                  source: AttachSource.document,
                ),
                _AttachOption(
                  icon: Icons.videocam_rounded,
                  label: 'Video',
                  color: const Color(0xFF4CAF50),
                  source: AttachSource.video,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final AttachSource source;

  const _AttachOption({
    required this.icon,
    required this.label,
    required this.color,
    required this.source,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(40),
      onTap: () => Navigator.pop(context, source),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withAlpha(100),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
