import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../services/auth_provider.dart';
import '../services/cloudinary_upload.dart';
import '../services/user_api.dart';
import '../services/student_progress_provider.dart';
import '../theme/app_theme.dart';
import '../theme/edu_icons.dart';
import '../theme/theme_controller.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/avatar.dart';
import '../widgets/badge.dart';
import '../widgets/navbar.dart';
import '../widgets/toast.dart';
import '../widgets/skeleton.dart';
import '../services/socket_service.dart';
import '../services/courses_api.dart';
import 'file_viewer_page.dart';
import '../services/sound_service.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _uploading = false;
  double _uploadProgress = 0.0;
  bool _saving = false;
  bool _hasUnsavedChanges = false;
  bool _loadingStats = false;
  final List<String> _registeredSocketEvents = [];

  late String _name;
  late String _about;
  String? _phone;
  DateTime? _dob;
  String? _qualification;
  String? _institution;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _name = user?.name ?? '';
    _about = user?.about ?? 'Hey there! I am using EduMeet.';
    _phone = user?.phone;
    _dob = user?.dateOfBirth;
    _qualification = user?.qualification;
    _institution = user?.institution;
    _avatarUrl = user?.avatarUrl;

    _loadProfileStats();
    _initSocketListeners();
  }

  @override
  void dispose() {
    _cleanupSocketListeners();
    super.dispose();
  }

  void _initSocketListeners() {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;

    final socket = getSocket();
    if (user.role == Role.teacher || user.role == Role.admin) {
      CoursesApi.mineTeaching().then((courses) {
        if (mounted) {
          for (final course in courses) {
            final evName = 'subscription:changed:${course.id}';
            socket.on(evName, _onSocketEvent);
            _registeredSocketEvents.add(evName);
          }
        }
      }).catchError((err) {
        debugPrint('Failed to load courses for socket listeners: $err');
      });
    } else {
      socket.on('progress:updated', _onSocketEvent);
      _registeredSocketEvents.add('progress:updated');
      socket.on('enrollment:changed', _onSocketEvent);
      _registeredSocketEvents.add('enrollment:changed');
    }
  }

  void _onSocketEvent(dynamic data) {
    if (mounted) {
      _loadProfileStats();
    }
  }

  void _cleanupSocketListeners() {
    final socket = getSocket();
    for (final ev in _registeredSocketEvents) {
      socket.off(ev, _onSocketEvent);
    }
    _registeredSocketEvents.clear();
  }

  Future<void> _loadProfileStats() async {
    if (_loadingStats) return;
    setState(() => _loadingStats = true);
    try {
      final updatedUser = await UserApi.getMyProfile();
      if (mounted) {
        context.read<AuthProvider>().setUser(updatedUser);
      }
    } catch (e) {
      debugPrint('Error loading stats: $e');
    } finally {
      if (mounted) {
        setState(() => _loadingStats = false);
      }
    }
  }

  Future<void> _pickAndUploadImage({required bool camera}) async {
    try {
      final picker = ImagePicker();
      XFile? file;

      try {
        if (camera) {
          toast.info('Starting camera. Please grant camera access if prompted.');
        }
        file = await picker.pickImage(
          source: camera ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 90,
        );
      } catch (e) {
        if (camera) {
          toast.error('Could not access camera. Please check permissions.');
        }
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

      final url = await uploadToCloudinary(
        bytes: bytes,
        filename: filename,
        onProgress: (p) => setState(() => _uploadProgress = p),
      );

      setState(() {
        _avatarUrl = url;
        _hasUnsavedChanges = true;
      });
      toast.success('Cropped image loaded. Save profile to apply changes.');
    } catch (e) {
      toast.error('Failed to upload image: ${e.toString()}');
    } finally {
      setState(() {
        _uploading = false;
      });
    }
  }

  void _showImagePickerOptions() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1A1F30) : Colors.white;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        _pickAndUploadImage(camera: true);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE91E63),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.photo_camera_rounded, color: Colors.white, size: 26),
                          ),
                          const SizedBox(height: 8),
                          Text('Camera', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        _pickAndUploadImage(camera: false);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: Color(0xFF2196F3),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.photo_library_rounded, color: Colors.white, size: 26),
                          ),
                          const SizedBox(height: 8),
                          Text('Gallery', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                    if (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                      InkWell(
                        onTap: () {
                          Navigator.pop(ctx);
                          setState(() {
                            _avatarUrl = null;
                            _hasUnsavedChanges = true;
                          });
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: const BoxDecoration(
                                color: Color(0xFFF44336),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.delete_rounded, color: Colors.white, size: 26),
                            ),
                            const SizedBox(height: 8),
                            Text('Remove', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _editField({
    required String label,
    required String initialValue,
    required String? Function(String?) validator,
    required void Function(String) onSave,
    TextInputType? keyboardType,
    int? maxLength,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = TextEditingController(text: initialValue);
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E243A) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: const EdgeInsets.all(20),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Edit $label',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: controller,
                    keyboardType: keyboardType,
                    maxLength: maxLength,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: label,
                      hintText: 'Enter your $label',
                    ),
                    validator: validator,
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    fullWidth: true,
                    onPressed: () {
                      if (formKey.currentState!.validate()) {
                        onSave(controller.text.trim());
                        Navigator.pop(ctx);
                      }
                    },
                    child: const Text('Apply'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _selectDateOfBirth() async {
    final initialDate = _dob ?? DateTime.now().subtract(const Duration(days: 365 * 18));
    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate.isAfter(DateTime.now()) ? DateTime.now() : initialDate,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (selected != null) {
      setState(() {
        _dob = selected;
        _hasUnsavedChanges = true;
      });
    }
  }

  void _showChangePasswordSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool loading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E243A) : Colors.white,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Change Password',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : AppColors.textPrimary,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: currentCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Current Password',
                        ),
                        validator: (v) => (v == null || v.isEmpty) ? 'Current password is required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: newCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'New Password (min 8 characters)',
                        ),
                        validator: (v) => (v == null || v.length < 8) ? 'New password must be at least 8 characters' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Confirm New Password',
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Please confirm new password';
                          if (v != newCtrl.text) return 'Passwords do not match';
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      AppButton(
                        fullWidth: true,
                        loading: loading,
                        onPressed: loading
                            ? null
                            : () async {
                                if (formKey.currentState!.validate()) {
                                  setModalState(() => loading = true);
                                  try {
                                    await UserApi.changePassword(
                                      currentPassword: currentCtrl.text,
                                      newPassword: newCtrl.text,
                                    );
                                    toast.success('Password changed successfully');
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  } catch (e) {
                                    toast.error(e.toString());
                                  } finally {
                                    setModalState(() => loading = false);
                                  }
                                }
                              },
                        child: const Text('Change Password'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _saveProfile() async {
    setState(() {
      _saving = true;
    });

    try {
      final updatedUser = await UserApi.updateProfile(
        name: _name,
        about: _about,
        phone: _phone,
        dateOfBirth: _dob,
        qualification: _qualification,
        institution: _institution,
        avatarUrl: _avatarUrl,
      );

      if (mounted) {
        context.read<AuthProvider>().setUser(updatedUser);
        setState(() {
          _hasUnsavedChanges = false;
        });
        toast.success('Profile updated successfully!');
      }
    } catch (e) {
      toast.error('Failed to save profile: ${e.toString()}');
    } finally {
      setState(() {
        _saving = false;
      });
    }
  }

  Widget _buildWhatsappRow({
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onTap,
    bool isReadOnly = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500,
              size: 22,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark ? const Color(0xFF64748B) : AppColors.ink500,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value.isEmpty ? 'Not set' : value,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: value.isEmpty
                          ? (isDark ? Colors.white38 : Colors.black38)
                          : (isDark ? Colors.white : AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            if (isReadOnly)
              Icon(
                Icons.lock_outline,
                size: 18,
                color: isDark ? Colors.white30 : Colors.black26,
              )
            else if (onTap != null)
              Icon(
                Icons.edit_outlined,
                size: 18,
                color: isDark ? const Color(0xFF6366F1) : AppColors.primary,
              ),
          ],
        ),
      ),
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
    final stats = user.stats;

    return PopScope(
      canPop: !_hasUnsavedChanges && !_saving,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final discard = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Discard changes?'),
            content: const Text('You have unsaved changes. Do you want to discard them?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Keep Editing'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: const Text('Discard'),
              ),
            ],
          ),
        );
        if (discard == true && mounted) {
          setState(() {
            _hasUnsavedChanges = false;
          });
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.maybePop(context),
            tooltip: 'Go Back',
          ),
          title: Text(
            'My Profile',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          actions: [
            if (_hasUnsavedChanges)
              Padding(
                padding: const EdgeInsets.only(right: 12, top: 8, bottom: 8),
                child: AppButton(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.confirm,
                  loading: _saving,
                  onPressed: _saveProfile,
                  child: const Text('Save'),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Compact Header Card (~96px tall)
                Container(
                  height: 96,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                    ),
                    boxShadow: AppShadows.card,
                  ),
                  child: Row(
                    children: [
                      // LEFT: 64px avatar with 2px gradient ring + camera badge
                      GestureDetector(
                        onTap: () {
                          if (_avatarUrl != null && _avatarUrl!.isNotEmpty) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FileViewerPage(
                                  url: _avatarUrl!,
                                  fileName: '${_name}_avatar.png',
                                  fileType: 'image',
                                ),
                              ),
                            );
                          }
                        },
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: kBrandGradient,
                              ),
                              child: Center(
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isDark ? AppColors.darkBackground : AppColors.background,
                                  ),
                                  child: Center(
                                    child: Avatar(
                                      name: _name,
                                      avatarColor: user.avatarColor,
                                      avatarUrl: _avatarUrl,
                                      size: 58,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Material(
                                color: AppColors.primary,
                                shape: const CircleBorder(),
                                elevation: 3,
                                child: InkWell(
                                  onTap: _uploading ? null : _showImagePickerOptions,
                                  customBorder: const CircleBorder(),
                                  child: Container(
                                    padding: const EdgeInsets.all(5),
                                    child: _uploading
                                        ? const SizedBox(
                                            width: 10,
                                            height: 10,
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 1.5,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.camera_alt_rounded,
                                            color: Colors.white,
                                            size: 10,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      // RIGHT: name, email, role chip
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: isDark ? Colors.white54 : AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 5),
                            // Role Chip (Indigo tint)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                user.role == Role.student ? 'Student' : 'Teacher',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? const Color(0xFF818CF8) : AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_uploading) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: _uploadProgress,
                      minHeight: 3,
                      backgroundColor: isDark ? const Color(0xFF1E243A) : const Color(0xFFE2E8F0),
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF6366F1)),
                    ),
                  ),
                ],
                
                const SizedBox(height: 12),
                
                // Stats Tiles moved UP directly under the header card (~76px high)
                SizedBox(
                  height: 76,
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildTintedStatCard(
                          context,
                          isStudent ? 'Courses' : 'Courses',
                          isStudent
                              ? (stats?['courses']?.toString() ?? '0')
                              : (stats?['courses']?.toString() ?? '0'),
                          Icons.school_rounded,
                          const Color(0xFF6366F1),
                          loading: _loadingStats && stats == null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildTintedStatCard(
                          context,
                          isStudent ? 'Avg Progress' : 'Students',
                          isStudent
                              ? TweenAnimationBuilder<double>(
                                  tween: Tween<double>(begin: 0, end: context.watch<StudentProgressProvider>().averageProgress),
                                  duration: const Duration(milliseconds: 500),
                                  builder: (context, val, _) => Text(
                                    '${val.toStringAsFixed(0)}%',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).brightness == Brightness.dark ? Colors.white : AppColors.textPrimary,
                                    ),
                                  ),
                                )
                              : (stats?['students']?.toString() ?? '0'),
                          isStudent ? Icons.trending_up_rounded : Icons.people_alt_rounded,
                          const Color(0xFF10B981),
                          loading: _loadingStats && stats == null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildTintedStatCard(
                          context,
                          isStudent ? 'Attendance' : 'Revenue',
                          isStudent
                              ? '${stats?['attendance'] ?? 0}%'
                              : _formatIndianCurrency(stats?['revenue']),
                          isStudent ? Icons.calendar_today_rounded : Icons.monetization_on_rounded,
                          const Color(0xFFF59E0B),
                          loading: _loadingStats && stats == null,
                        ),
                      ),
                    ],
                  ),
                ),
                
                _buildSectionHeader(context, 'Personal Info'),
                _buildFlatListItem(
                  context,
                  icon: Icons.person_outline,
                  label: 'Name',
                  value: _name,
                  onTap: () => _editField(
                    label: 'Name',
                    initialValue: _name,
                    maxLength: 50,
                    validator: (v) => (v == null || v.trim().length < 2 || v.trim().length > 50)
                        ? 'Name must be between 2 and 50 characters'
                        : null,
                    onSave: (v) => setState(() {
                      _name = v;
                      _hasUnsavedChanges = true;
                    }),
                  ),
                ),
                const SizedBox(height: 10),
                _buildFlatListItem(
                  context,
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: _phone ?? 'Not set',
                  onTap: () => _editField(
                    label: 'Phone',
                    initialValue: _phone ?? '',
                    keyboardType: TextInputType.phone,
                    validator: (v) => (v != null && v.trim().isNotEmpty && !RegExp(r'^[6-9]\d{9}$').hasMatch(v.trim()))
                        ? 'Enter a valid 10-digit Indian number'
                        : null,
                    onSave: (v) => setState(() {
                      _phone = v.isEmpty ? null : v;
                      _hasUnsavedChanges = true;
                    }),
                  ),
                ),
                const SizedBox(height: 10),
                _buildFlatListItem(
                  context,
                  icon: Icons.cake_outlined,
                  label: 'Date of Birth',
                  value: _dob != null ? DateFormat('dd MMMM yyyy').format(_dob!) : 'Not set',
                  onTap: _selectDateOfBirth,
                ),
                const SizedBox(height: 10),
                _buildFlatListItem(
                  context,
                  icon: Icons.info_outline_rounded,
                  label: 'About',
                  value: _about,
                  onTap: () => _editField(
                    label: 'About',
                    initialValue: _about,
                    maxLength: 140,
                    validator: (v) => (v != null && v.trim().length > 140)
                        ? 'Bio/About must be at most 140 characters'
                        : null,
                    onSave: (v) => setState(() {
                      _about = v;
                      _hasUnsavedChanges = true;
                    }),
                  ),
                ),
                const SizedBox(height: 10),
                _buildFlatListItem(
                  context,
                  icon: Icons.school_outlined,
                  label: 'Qualification',
                  value: _qualification ?? 'Not set',
                  onTap: () => _editField(
                    label: 'Qualification',
                    initialValue: _qualification ?? '',
                    validator: (v) => null,
                    onSave: (v) => setState(() {
                      _qualification = v.isEmpty ? null : v;
                      _hasUnsavedChanges = true;
                    }),
                  ),
                ),
                const SizedBox(height: 10),
                _buildFlatListItem(
                  context,
                  icon: Icons.business_outlined,
                  label: 'Institution',
                  value: _institution ?? 'Not set',
                  onTap: () => _editField(
                    label: 'Institution',
                    initialValue: _institution ?? '',
                    validator: (v) => null,
                    onSave: (v) => setState(() {
                      _institution = v.isEmpty ? null : v;
                      _hasUnsavedChanges = true;
                    }),
                  ),
                ),
                
                _buildSectionHeader(context, 'Settings'),
                // Dark Mode inside flat card style
                Material(
                  color: isDark ? AppColors.darkSurface : AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    child: Row(
                      children: [
                        _buildTintedIcon(Icons.dark_mode_outlined, Colors.purple),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Dark Mode',
                            style: GoogleFonts.inter(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Switch(
                          value: themeCtrl.themeMode == ThemeMode.dark,
                          activeColor: AppColors.primary,
                          onChanged: (val) {
                            themeCtrl.toggleTheme(context);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // App Sounds switch
                Material(
                  color: isDark ? AppColors.darkSurface : AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    child: Row(
                      children: [
                        _buildTintedIcon(Icons.volume_up_outlined, Colors.indigo),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'App sounds',
                                style: GoogleFonts.inter(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white70 : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Play sounds for interactions and notifications',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: AppColors.secondaryTextOf(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: SoundService.soundEnabled,
                          activeColor: AppColors.primary,
                          onChanged: (val) {
                            setState(() {});
                            SoundService.setEnabled(val);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _buildFlatListItem(
                  context,
                  icon: Icons.lock_outline_rounded,
                  label: 'Change Password',
                  value: '••••••••',
                  onTap: _showChangePasswordSheet,
                ),
                const SizedBox(height: 10),
                _buildFlatListItem(
                  context,
                  icon: Icons.logout_rounded,
                  label: 'Log out',
                  value: '',
                  onTap: () {
                    context.read<AuthProvider>().logout();
                    context.go('/login');
                  },
                  valueColor: AppColors.error,
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTintedIcon(IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, color: color, size: 18),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 16.0, bottom: 8.0, left: 4.0),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white54
              : AppColors.textSecondary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  String _formatIndianCurrency(dynamic val) {
    if (val == null) return '₹0';
    final amountDouble = (double.tryParse(val.toString()) ?? 0.0) / 100.0;
    final format = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: amountDouble == amountDouble.toInt() ? 0 : 2,
    );
    return format.format(amountDouble);
  }

  Widget _buildTintedStatCard(
      BuildContext context, String label, dynamic value, IconData icon, Color color,
      {bool loading = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(15),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: color.withAlpha(30),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white54 : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          loading
              ? const Skeleton(height: 18, width: 45)
              : (value is Widget
                  ? value
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value.toString(),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                    )),
        ],
      ),
    );
  }

  Widget _buildFlatListItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onTap,
    Color? valueColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.darkSurface : AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Row(
            children: [
              _buildTintedIcon(icon, AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      label,
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white70 : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: valueColor ?? (isDark ? Colors.white38 : AppColors.textSecondary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: isDark ? Colors.white30 : Colors.black26,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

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
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161B2E).withOpacity(0.4) : Colors.white.withOpacity(0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFF6366F1).withOpacity(0.2) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MY COURSE PROGRESS',
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              SizedBox(
                width: 90,
                height: 90,
                child: CustomPaint(
                  painter: _ProgressChartPainter(
                    completed: completedPct.toDouble(),
                    inProgress: inProgressPct.toDouble(),
                    notStarted: notStartedPct.toDouble(),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  children: [
                    _buildLegendItem(context, const Color(0xFF10B981), 'Completed', '$completedPct%'),
                    const SizedBox(height: 8),
                    _buildLegendItem(context, const Color(0xFF3B82F6), 'In Progress', '$inProgressPct%'),
                    const SizedBox(height: 8),
                    _buildLegendItem(context, const Color(0xFFEF4444), 'Not Started', '$notStartedPct%'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildMetricItem(context, EduIcons.school, '$lecturesAttended Lectures', 'Attended'),
              Container(width: 1, height: 30, color: isDark ? Colors.white10 : Colors.black12),
              _buildMetricItem(context, Icons.assignment_rounded, '$assignmentsSubmitted Tasks', 'Submitted'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(BuildContext context, Color color, String title, String value) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildMetricItem(BuildContext context, IconData icon, String value, String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: const Color(0xFF6366F1)),
            const SizedBox(width: 6),
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11,
            color: isDark ? Colors.white54 : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _ProgressChartPainter extends CustomPainter {
  final double completed;
  final double inProgress;
  final double notStarted;

  _ProgressChartPainter({
    required this.completed,
    required this.inProgress,
    required this.notStarted,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const strokeWidth = 10.0;

    final total = completed + inProgress + notStarted;
    if (total == 0) return;

    final bgPaint = Paint()
      ..color = Colors.black12
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius - strokeWidth / 2, bgPaint);

    final rect = Rect.fromCircle(center: center, radius: radius - strokeWidth / 2);
    var startAngle = -1.5708; // Start at top center (-90 degrees)

    // 1. Completed (Emerald)
    if (completed > 0) {
      final sweepAngle = (completed / total) * 6.28318;
      final paint = Paint()
        ..color = const Color(0xFF10B981)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }

    // 2. In Progress (Blue)
    if (inProgress > 0) {
      final sweepAngle = (inProgress / total) * 6.28318;
      final paint = Paint()
        ..color = const Color(0xFF3B82F6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
      startAngle += sweepAngle;
    }

    // 3. Not Started (Red)
    if (notStarted > 0) {
      final sweepAngle = (notStarted / total) * 6.28318;
      final paint = Paint()
        ..color = const Color(0xFFEF4444)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _ImageCropperDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final String filename;
  final void Function(Uint8List) onCropCompleted;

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
    setState(() {
      _cropping = true;
    });

    try {
      final matrix = _transformController.value;
      final decodedImage = await decodeImageFromList(widget.imageBytes);

      final pictureRecorder = ui.PictureRecorder();
      final canvas = Canvas(pictureRecorder);

      const targetSize = 512.0;
      canvas.drawColor(Colors.transparent, BlendMode.clear);

      final translation = matrix.getTranslation();
      final scaleX = matrix.getRow(0).x;

      canvas.save();
      canvas.translate(targetSize / 2, targetSize / 2);
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: targetSize / 2)));
      canvas.translate(-targetSize / 2, -targetSize / 2);

      final containerRatio = 320.0 / targetSize;
      final adjustedScale = scaleX / containerRatio;

      final dx = (translation.x - (320 - adjustedScale * decodedImage.width) / 2) / containerRatio;
      final dy = (translation.y - (320 - adjustedScale * decodedImage.height) / 2) / containerRatio;

      canvas.translate(dx, dy);
      canvas.scale(adjustedScale);

      canvas.drawImage(decodedImage, Offset.zero, Paint()..filterQuality = ui.FilterQuality.high);
      canvas.restore();

      final picture = pictureRecorder.endRecording();
      final img = await picture.toImage(targetSize.toInt(), targetSize.toInt());
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        final croppedBytes = byteData.buffer.asUint8List();
        widget.onCropCompleted(croppedBytes);
        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      toast.error('Error cropping image: $e');
    } finally {
      if (mounted) {
        setState(() {
          _cropping = false;
        });
      }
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
          
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 320,
              height: 320,
              child: Stack(
                children: [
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
    const radius = 140.0;

    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height)),
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
      ),
      maskPaint,
    );

    canvas.drawCircle(center, radius, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
