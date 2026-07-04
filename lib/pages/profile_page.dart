import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/auth_provider.dart';
import '../services/cloudinary_upload.dart';
import '../theme/app_theme.dart';
import '../theme/edu_icons.dart';
import '../theme/theme_controller.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/avatar.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/particle_background.dart';
import '../widgets/toast.dart';

/// User profile page with dark/light mode toggle, camera captures, and student profile metadata.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _uploading = false;
  double _uploadProgress = 0.0;

  late TextEditingController _nameCtrl;
  late TextEditingController _dobCtrl;
  late TextEditingController _professionCtrl;
  late TextEditingController _detailsCtrl;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _dobCtrl = TextEditingController(text: '15/08/2005');
    _professionCtrl = TextEditingController(text: 'Student Class X-B');
    _detailsCtrl = TextEditingController(text: 'Enthusiastic science and computer programming student.');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dobCtrl.dispose();
    _professionCtrl.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImage({required bool camera}) async {
    try {
      final picker = ImagePicker();
      XFile? file;

      // ── Request Camera / Gallery and pick image ─────────────────────────────
      try {
        if (camera) {
          // Visual toast permission reminder
          toast.info('Starting camera. Please grant camera access if prompted.');
        }
        file = await picker.pickImage(
          source: camera ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 1024, // High resolution for cropping
          maxHeight: 1024,
          imageQuality: 90,
        );
      } catch (e) {
        if (camera) {
          toast.error('Could not access camera. Please check browser permissions.');
        }
        // Fallback to file picker
        final result = await FilePicker.platform.pickFiles(
          type: FileType.image,
          allowMultiple: false,
        );
        if (result != null && result.files.isNotEmpty) {
          final first = result.files.first;
          if (first.bytes != null) {
            _openCropper(first.bytes!, first.name);
          }
        }
        return;
      }

      if (file != null) {
        final bytes = await file.readAsBytes();
        _openCropper(bytes, file.name);
      }
    } catch (e) {
      toast.error('Error selecting image: ${e.toString()}');
    }
  }

  void _openCropper(Uint8List imageBytes, String filename) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _ImageCropperDialog(
        imageBytes: imageBytes,
        filename: filename,
        onCropCompleted: (croppedBytes) => _uploadProfilePhoto(croppedBytes, filename),
      ),
    );
  }

  Future<void> _uploadProfilePhoto(Uint8List bytes, String filename) async {
    try {
      setState(() {
        _uploading = true;
        _uploadProgress = 0.0;
      });

      // Upload cropped photo to Cloudinary
      final url = await uploadToCloudinary(
        bytes: bytes,
        filename: filename,
        onProgress: (p) => setState(() => _uploadProgress = p),
      );

      // Save locally to AuthProvider
      if (mounted) {
        context.read<AuthProvider>().updateAvatar(url);
        toast.success('Profile picture updated successfully!');
      }
    } catch (e) {
      if (mounted) {
        toast.error('Failed to upload image: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  void _showImagePickerOptions() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF161B2E) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Change Profile Photo',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Color(0xFF6366F1)),
                ),
                title: Text(
                  'Take Photo from Camera',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadImage(camera: true);
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00D4FF).withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.photo_library_rounded, color: Color(0xFF00D4FF)),
                ),
                title: Text(
                  'Choose from Gallery',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadImage(camera: false);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final themeCtrl = context.watch<ThemeController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isStudent = user.role == Role.student;

    return AppScaffold(
      body: AuroraBackground(
        child: ParticleBackground(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: GlassCard(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header info with Back button
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back_rounded),
                            onPressed: () => Navigator.maybePop(context),
                            tooltip: 'Go Back',
                          ),
                          const SizedBox(width: 8),
                          Icon(EduIcons.certificate, color: const Color(0xFF6366F1), size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'My Profile',
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),

                      // Avatar photo edit state
                      Stack(
                        children: [
                          Avatar(
                            name: user.name,
                            avatarColor: user.avatarColor,
                            avatarUrl: user.avatarUrl,
                            size: 110,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Material(
                              color: const Color(0xFF6366F1),
                              shape: const CircleBorder(),
                              elevation: 6,
                              child: InkWell(
                                onTap: _uploading ? null : _showImagePickerOptions,
                                customBorder: const CircleBorder(),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  child: _uploading
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.edit_rounded,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_uploading) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: _uploadProgress,
                            minHeight: 6,
                            backgroundColor: isDark ? const Color(0xFF1E243A) : const Color(0xFFE2E8F0),
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF6366F1)),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),

                      // User name & Role badge
                      Text(
                        user.name,
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      AppBadge(
                        user.role == Role.student ? 'Student' : (user.role == Role.teacher ? 'Teacher' : 'Administrator'),
                        tone: user.role == Role.student
                            ? BadgeTone.brand
                            : (user.role == Role.teacher ? BadgeTone.warning : BadgeTone.danger),
                        icon: user.role == Role.student ? EduIcons.school : EduIcons.teacher,
                      ),
                      const SizedBox(height: 24),
                      Divider(color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
                      const SizedBox(height: 18),

                      // Basic Details Fields
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(labelText: 'Full Name'),
                      ),
                      const SizedBox(height: 16),

                      if (isStudent) ...[
                        // Student-only meta fields: DOB, Profession, Personal Details
                        TextField(
                          controller: _dobCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Date of Birth (DOB)',
                            hintText: 'DD/MM/YYYY',
                            prefixIcon: Icon(Icons.cake_outlined),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _professionCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Profession / Class',
                            prefixIcon: Icon(Icons.school_outlined),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _detailsCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Personal Details / Bio',
                            prefixIcon: Icon(Icons.info_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],

                      // Email info row details
                      Row(
                        children: [
                          Icon(Icons.email_outlined, color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500, size: 18),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'EMAIL ADDRESS',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? const Color(0xFF64748B) : AppColors.ink500,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  user.email,
                                  style: GoogleFonts.poppins(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    color: isDark ? const Color(0xFFCBD5E1) : AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Light/dark theme toggle setting
                      Row(
                        children: [
                          Icon(Icons.dark_mode_outlined, color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500, size: 18),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'THEME MODE',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? const Color(0xFF64748B) : AppColors.ink500,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isDark ? 'Dark Mode Active' : 'Light Mode Active',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    color: isDark ? const Color(0xFFCBD5E1) : AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Toggle switch
                          Switch(
                            value: themeCtrl.themeMode == ThemeMode.dark,
                            activeColor: const Color(0xFF6366F1),
                            onChanged: (val) {
                              themeCtrl.toggleTheme(context);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Divider(color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
                      const SizedBox(height: 18),

                      // My Progress Mockup Card (Only visible for Student)
                      if (isStudent) ...[
                        const StudentProgressCard(
                          completedPct: 76,
                          inProgressPct: 20,
                          notStartedPct: 4,
                          lecturesAttended: 12,
                          assignmentsSubmitted: 5,
                        ),
                        const SizedBox(height: 32),
                      ],

                      // Done button
                      AppButton(
                        fullWidth: true,
                        onPressed: () {
                          // Update name on auth provider local state
                          if (_nameCtrl.text.trim().isNotEmpty) {
                            context.read<AuthProvider>().updateUserName(_nameCtrl.text.trim());
                          }
                          Navigator.maybePop(context);
                        },
                        child: const Text('Save Profile'),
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

/// Custom painted circular progress card from user mockup - Centered and Smaller.
class StudentProgressCard extends StatelessWidget {
  final int completedPct;
  final int inProgressPct;
  final int notStartedPct;
  final int lecturesAttended;
  final int assignmentsSubmitted;

  const StudentProgressCard({
    super.key,
    required this.completedPct,
    required this.inProgressPct,
    required this.notStartedPct,
    required this.lecturesAttended,
    required this.assignmentsSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final totalProgress = completedPct + inProgressPct;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'My Progress',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 15.5,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        // Centered Small progress ring and legends
        Center(
          child: Wrap(
            spacing: 20,
            runSpacing: 16,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Smaller Circular chart (80x80 size)
              SizedBox(
                width: 80,
                height: 80,
                child: CustomPaint(
                  painter: _CircularProgressPainter(
                    progress: totalProgress / 100.0,
                    isDark: isDark,
                  ),
                ),
              ),
              // Legends
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _legendItem('Completed', '$completedPct%', const Color(0xFF0038FF), true, isDark),
                  const SizedBox(height: 6),
                  _legendItem('In Progress', '$inProgressPct%', const Color(0xFF00D4FF), true, isDark),
                  const SizedBox(height: 6),
                  _legendItem('Not Started', '$notStartedPct%', const Color(0xFF6366F1), false, isDark),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Divider(color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lectures Attended',
                  style: GoogleFonts.poppins(fontSize: 11, color: isDark ? Colors.white.withOpacity(0.5) : AppColors.ink500),
                ),
                Text(
                  '$lecturesAttended Sessions',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, color: const Color(0xFF00D4FF)),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Assignments Done',
                  style: GoogleFonts.poppins(fontSize: 11, color: isDark ? Colors.white.withOpacity(0.5) : AppColors.ink500),
                ),
                Text(
                  '$assignmentsSubmitted Submissions',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, color: const Color(0xFF6366F1)),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _legendItem(String label, String val, Color color, bool filled, bool isDark) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? color : Colors.transparent,
            border: Border.all(color: color, width: 2),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : AppColors.ink700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          val,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _CircularProgressPainter extends CustomPainter {
  final double progress;
  final bool isDark;

  _CircularProgressPainter({required this.progress, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = 6.0;
    final center = Offset(size.width / 2, size.height / 2);
    final r = (size.width - strokeWidth) / 2;

    final bgPaint = Paint()
      ..color = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFF1F5F9)
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final activePaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF0038FF), Color(0xFF8B5CF6)],
      ).createShader(Rect.fromCircle(center: center, radius: r))
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(center, r, bgPaint);

    final sweepAngle = 2 * 3.14159 * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r),
      -3.14159 / 2,
      sweepAngle,
      false,
      activePaint,
    );

    // Text Painter
    final textPainter = TextPainter(
      text: TextSpan(
        children: [
          TextSpan(
            text: '${(progress * 100).toStringAsFixed(0)}%\n',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          TextSpan(
            text: 'Completed',
            style: GoogleFonts.poppins(
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white30 : AppColors.ink400,
            ),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      center - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_CircularProgressPainter old) =>
      old.progress != progress || old.isDark != isDark;
}

/// Custom premium image cropper dialog using Flutter's canvas recording.
/// Displays a high-fidelity glassmorphic crop window with interactive pan/zoom
/// and exports a pixel-perfect 512x512 circular cropped profile picture.
class _ImageCropperDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final String filename;
  final ValueChanged<Uint8List> onCropCompleted;

  const _ImageCropperDialog({
    required this.imageBytes,
    required this.filename,
    required this.onCropCompleted,
  });

  @override
  State<_ImageCropperDialog> createState() => _ImageCropperDialogState();
}

class _ImageCropperDialogState extends State<_ImageCropperDialog> {
  final TransformationController _transformController = TransformationController();
  bool _cropping = false;

  Future<void> _executeCrop() async {
    setState(() => _cropping = true);
    try {
      // 1. Decode original image bytes
      final codec = await ui.instantiateImageCodec(widget.imageBytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;

      // 2. Compute scale and crop viewport
      final Matrix4 matrix = _transformController.value;
      final double scale = matrix.getMaxScaleOnAxis();
      final double translationX = matrix.entry(0, 3);
      final double translationY = matrix.entry(1, 3);

      // The crop window in the viewport is centered, sized 280x280.
      // We map this viewport crop box back to the original image coordinates.
      // Target viewport size of InteractiveViewer is 320x320.
      const double viewportSize = 320.0;
      const double cropSize = 280.0;
      const double margin = (viewportSize - cropSize) / 2.0;

      // Map viewport coordinates back to source image
      // X = (viewport_x - translation_x) / scale
      // Y = (viewport_y - translation_y) / scale
      final double srcX = (margin - translationX) / scale;
      final double srcY = (margin - translationY) / scale;
      final double srcW = cropSize / scale;
      final double srcH = cropSize / scale;

      // Bound cropping rectangle to physical image boundaries
      final double croppedX = srcX.clamp(0.0, image.width.toDouble());
      final double croppedY = srcY.clamp(0.0, image.height.toDouble());
      final double croppedW = srcW.clamp(10.0, image.width.toDouble() - croppedX);
      final double croppedH = srcH.clamp(10.0, image.height.toDouble() - croppedY);

      // 3. Render onto new high-res 512x512 canvas
      final pictureRecorder = ui.PictureRecorder();
      final canvas = Canvas(pictureRecorder);
      final paint = Paint()
        ..isAntiAlias = true
        ..filterQuality = FilterQuality.high;

      final srcRect = Rect.fromLTWH(croppedX, croppedY, croppedW, croppedH);
      const dstRect = Rect.fromLTWH(0, 0, 512, 512);

      canvas.drawImageRect(image, srcRect, dstRect, paint);

      // 4. Export cropped bytes as PNG
      final picture = pictureRecorder.endRecording();
      final croppedImage = await picture.toImage(512, 512);
      final byteData = await croppedImage.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        widget.onCropCompleted(byteData.buffer.asUint8List());
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      toast.error('Cropping failed: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _cropping = false);
    }
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF161B2E) : Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Center(
        child: Text(
          'Crop Profile Image',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Drag to position & pinch to zoom inside the circle.',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: isDark ? Colors.white60 : AppColors.ink500,
            ),
          ),
          const SizedBox(height: 18),
          
          // Crop Viewport Container
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 320,
              height: 320,
              child: Stack(
                children: [
                  // Interactive Image Viewer
                  Positioned.fill(
                    child: Container(
                      color: isDark ? const Color(0xFF0F1322) : const Color(0xFFF1F5F9),
                      child: InteractiveViewer(
                        transformationController: _transformController,
                        boundaryMargin: const EdgeInsets.all(120),
                        minScale: 0.1,
                        maxScale: 4.0,
                        child: Image.memory(
                          widget.imageBytes,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),

                  // Circular Overlay Mask
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _CropMaskPainter(isDark: isDark),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Output metadata display
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.photo_size_select_large_rounded, 
                size: 14, 
                color: isDark ? Colors.white54 : AppColors.ink500
              ),
              const SizedBox(width: 6),
              Text(
                'Size: 512 × 512 px (1:1 Aspect Ratio)',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white54 : AppColors.ink500,
                ),
              ),
            ],
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.spaceEvenly,
      actions: [
        TextButton(
          onPressed: _cropping ? null : () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          ),
        ),
        AppButton(
          loading: _cropping,
          onPressed: _cropping ? null : _executeCrop,
          child: const Text('Crop & Save'),
        ),
      ],
    );
  }
}

/// Custom painter to draw semi-transparent mask with clear circle in the middle.
class _CropMaskPainter extends CustomPainter {
  final bool isDark;
  _CropMaskPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final maskPaint = Paint()
      ..color = (isDark ? const Color(0xFF0B0F1F) : const Color(0xFF0F172A)).withOpacity(0.7)
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = const Color(0xFF6366F1)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final center = Offset(size.width / 2, size.height / 2);
    const radius = 140.0; // matching 280px diameter crop circle

    // Draw dark mask path with a cutout circle
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height)),
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
      ),
      maskPaint,
    );

    // Draw neon border around circular cutout
    canvas.drawCircle(center, radius, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
