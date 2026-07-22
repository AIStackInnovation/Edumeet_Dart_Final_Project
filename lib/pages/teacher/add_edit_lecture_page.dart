import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/models.dart';
import '../../services/cloudinary_upload.dart';
import '../../services/upload_limits.dart';
import '../../services/courses_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_input.dart';
import '../../widgets/shared_widgets.dart' hide AppBadge, BadgeTone;
import '../../widgets/aurora_background.dart';
import '../../widgets/badge.dart';
import '../../widgets/spinner.dart';
import '../../widgets/toast.dart';

class AddEditLecturePage extends StatefulWidget {
  final String courseId;
  final Lecture? lecture;
  final int nextOrderIndex;
  const AddEditLecturePage({
    super.key,
    required this.courseId,
    required this.lecture,
    required this.nextOrderIndex,
  });

  @override
  State<AddEditLecturePage> createState() => _AddEditLecturePageState();
}

class _AddEditLecturePageState extends State<AddEditLecturePage> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  String _videoUrl = '';
  String _documentUrl = '';
  final _duration = TextEditingController();
  LectureType _type = LectureType.recorded;
  bool _freePreview = false;
  DateTime? _scheduledAt;
  bool _goLiveNowChoice = true;
  bool _saving = false;
  bool _uploading = false;
  double _uploadProgress = 0;
  int _uploadTotalBytes = 0;

  String _pickedVideoName = '';
  String _pickedDocName = '';

  bool get _isEdit => widget.lecture != null;

  @override
  void initState() {
    super.initState();
    final l = widget.lecture;
    if (l != null) {
      _title.text = l.title;
      _description.text = l.description ?? '';
      _videoUrl = l.videoUrl ?? '';
      _documentUrl = l.documentUrl ?? '';
      _duration.text = l.durationSec == null ? '' : '${l.durationSec}';
      _type = l.type;
      _freePreview = l.isFreePreview;
      _scheduledAt = l.scheduledAt;
      _goLiveNowChoice = l.scheduledAt == null;
      if (_videoUrl.isNotEmpty) {
        _pickedVideoName = _videoUrl.split('/').last.split('?').first;
      }
      if (_documentUrl.isNotEmpty) {
        _pickedDocName = _documentUrl.split('/').last.split('?').first;
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _pickAndUpload({required bool video}) async {
    final result = await FilePicker.platform.pickFiles(
      type: video ? FileType.video : FileType.custom,
      allowedExtensions: video ? null : ['pdf', 'doc', 'docx', 'jpg', 'png'],
      withData: false,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;

    setState(() {
      _uploading = true;
      _uploadProgress = 0;
      _uploadTotalBytes = file.size;
      if (video) {
        _pickedVideoName = file.name;
      } else {
        _pickedDocName = file.name;
      }
    });

    try {
      final limit = video ? kMaxVideoBytes : kMaxDocBytes;
      if (file.size > limit) {
        throw Exception(fileTooLargeMessage(file.size));
      }

      final String url;
      if (file.path != null) {
        url = await uploadFileToCloudinary(
          filePath: file.path!,
          filename: file.name,
          onProgress: (p) {
            if (mounted) setState(() => _uploadProgress = p);
          },
        );
      } else if (file.bytes != null) {
        url = await uploadBytesToCloudinary(
          bytes: file.bytes!,
          filename: file.name,
          onProgress: (p) {
            if (mounted) setState(() => _uploadProgress = p);
          },
        );
      } else {
        throw Exception('Could not read file.');
      }

      if (!mounted) return;
      setState(() {
        if (video) {
          _videoUrl = url;
        } else {
          _documentUrl = url;
        }
      });
      toast.success('Upload complete ✓');
    } on Object catch (e) {
      toast.error(e.toString());
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledAt ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null) return;
    if (!mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt ?? now),
    );
    if (time == null) return;
    setState(() {
      _scheduledAt = DateTime(
          date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty) {
      toast.error('Enter a title');
      return;
    }
    setState(() => _saving = true);
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'type': lectureTypeToString(_type),
      'isFreePreview': _freePreview,
    };
    if (_videoUrl.isNotEmpty) body['videoUrl'] = _videoUrl;
    if (_documentUrl.isNotEmpty) body['documentUrl'] = _documentUrl;
    final dur = int.tryParse(_duration.text.trim());
    if (dur != null) body['durationSec'] = dur;
    if (_scheduledAt != null) {
      body['scheduledAt'] = _scheduledAt!.toUtc().toIso8601String();
    }
    if (!_isEdit) body['orderIndex'] = widget.nextOrderIndex;

    try {
      if (_isEdit) {
        await LecturesApi.update(widget.lecture!.id, body);
        if (!mounted) return;
        Navigator.pop(context, true);
      } else {
        final lecture = await CoursesApi.addLecture(widget.courseId, body);
        if (!mounted) return;
        Navigator.pop(context, lecture);
      }
    } on Object catch (e) {
      toast.error(e.toString());
      setState(() => _saving = false);
    }
  }

  String _fmtMB(int bytes) =>
      '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';

  Widget _uploadedBadge(String filename) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF6EE7B7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_rounded,
              color: Color(0xFF059669), size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              filename,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF065F46),
                  fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filePicker({
    required String label,
    required IconData icon,
    required bool isVideo,
    required String uploadedName,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.ink700)),
        const SizedBox(height: 4),
        Row(
          children: [
            const Icon(Icons.info_outline, size: 13, color: AppColors.ink400),
            const SizedBox(width: 4),
            Text(
              isVideo
                  ? 'Maximum file size: ${kMaxVideoBytes ~/ 1024 ~/ 1024} MB'
                  : 'Maximum file size: ${kMaxDocBytes ~/ 1024 ~/ 1024} MB',
              style: const TextStyle(fontSize: 11, color: AppColors.ink400),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _uploading ? null : () => _pickAndUpload(video: isVideo),
              icon: Icon(icon, size: 18),
              label: Text(
                uploadedName.isEmpty ? 'Choose file from device' : 'Replace file',
                style: const TextStyle(fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                side: const BorderSide(color: AppColors.brand500),
                foregroundColor: AppColors.brand600,
              ),
            ),
            const SizedBox(width: 10),
            if (uploadedName.isNotEmpty)
              Flexible(child: _uploadedBadge(uploadedName)),
          ],
        ),
      ],
    );
  }

  Widget _uploadProgressWidget() {
    final pct = (_uploadProgress * 100).clamp(0, 100).round();
    final uploadedBytes =
        (_uploadProgress * _uploadTotalBytes).round();
    final remainingBytes = _uploadTotalBytes - uploadedBytes;
    final isIndeterminate = _uploadProgress == 0;

    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBFD7FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cloud_upload_outlined,
                  size: 18, color: AppColors.brand600),
              const SizedBox(width: 8),
              const Text('Uploading…',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppColors.brand700)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.brand500,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$pct%',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: isIndeterminate ? null : _uploadProgress,
              minHeight: 8,
              backgroundColor: const Color(0xFFD1E3FF),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.brand500),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _statPill(
                icon: Icons.upload_rounded,
                label: 'Uploaded',
                value: _fmtMB(uploadedBytes),
                color: const Color(0xFF059669),
              ),
              _statPill(
                icon: Icons.hourglass_bottom_rounded,
                label: 'Remaining',
                value: _fmtMB(remainingBytes.clamp(0, _uploadTotalBytes)),
                color: AppColors.brand500,
              ),
              Text(
                'Total: ${_fmtMB(_uploadTotalBytes)}',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.ink400),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statPill({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 3),
        Text('$label: ',
            style: TextStyle(
                fontSize: 11,
                color: AppColors.ink500,
                fontWeight: FontWeight.w500)),
        Text(value,
            style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: FontWeight.w700)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final showVideo = _type == LectureType.recorded;
    final showDocument = _type == LectureType.document;
    final showSchedule =
        _type == LectureType.live || _type == LectureType.stream;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final dialogBody = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppInput(label: 'Title', controller: _title),
        const SizedBox(height: 12),
        AppInput(
            label: 'Description',
            controller: _description,
            maxLines: 3),
        const SizedBox(height: 12),
        Text(
          'Type',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? const Color(0xFF94A3B8) : AppColors.ink700,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in LectureType.values)
              Builder(builder: (context) {
                final IconData typeIcon;
                final Color typeColor;
                switch (t) {
                  case LectureType.recorded:
                    typeIcon  = Icons.play_circle_fill_rounded;
                    typeColor = const Color(0xFF3B82F6);
                    break;
                  case LectureType.live:
                    typeIcon  = Icons.sensors_rounded;
                    typeColor = const Color(0xFF6366F1);
                    break;
                  case LectureType.stream:
                    typeIcon  = Icons.podcasts_rounded;
                    typeColor = const Color(0xFFEF4444);
                    break;
                  case LectureType.document:
                    typeIcon  = Icons.description_rounded;
                    typeColor = const Color(0xFF0891B2);
                    break;
                }
                final isSelected = _type == t;

                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: typeColor.withOpacity(0.35),
                              blurRadius: 10,
                              spreadRadius: -1,
                              offset: const Offset(0, 3),
                            )
                          ]
                        : null,
                  ),
                  child: ChoiceChip(
                    avatar: Icon(
                      typeIcon,
                      size: 15,
                      color: isSelected ? Colors.white : typeColor,
                    ),
                    label: Text(lectureTypeToUiString(t)),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _type = t),
                    selectedColor: typeColor,
                    backgroundColor: isDark ? const Color(0xFF1E243A) : const Color(0xFFF1F5F9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isSelected ? typeColor : typeColor.withOpacity(0.25),
                        width: 1.5,
                      ),
                    ),
                    labelStyle: GoogleFonts.poppins(
                      color: isSelected
                          ? Colors.white
                          : (isDark ? const Color(0xFF94A3B8) : AppColors.ink700),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                );
              }),
          ],
        ),
        const SizedBox(height: 14),

        if (showVideo) ...[
          _filePicker(
            label: 'Video File',
            icon: Icons.video_library_rounded,
            isVideo: true,
            uploadedName: _pickedVideoName,
          ),
          const SizedBox(height: 12),
        ],

        if (showDocument) ...[
          _filePicker(
            label: 'Document File',
            icon: Icons.upload_file_rounded,
            isVideo: false,
            uploadedName: _pickedDocName,
          ),
          const SizedBox(height: 12),
        ],

        if (showSchedule) ...[
          Text(
            'Timing',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDark ? const Color(0xFF94A3B8) : AppColors.ink700,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: _goLiveNowChoice
                      ? [
                          BoxShadow(
                            color: const Color(0xFF6366F1).withOpacity(0.35),
                            blurRadius: 10,
                            spreadRadius: -1,
                            offset: const Offset(0, 3),
                          )
                        ]
                      : null,
                ),
                child: ChoiceChip(
                  avatar: Icon(
                    Icons.flash_on_rounded,
                    size: 15,
                    color: _goLiveNowChoice
                        ? Colors.white
                        : (isDark ? const Color(0xFF94A3B8) : AppColors.ink700),
                  ),
                  label: const Text('Go Live Now'),
                  selected: _goLiveNowChoice,
                  onSelected: (val) {
                    if (val) {
                      setState(() {
                        _goLiveNowChoice = true;
                        _scheduledAt = null;
                      });
                    }
                  },
                  selectedColor: const Color(0xFF6366F1),
                  backgroundColor: isDark ? const Color(0xFF1E243A) : const Color(0xFFF1F5F9),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: _goLiveNowChoice
                          ? const Color(0xFF6366F1)
                          : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  labelStyle: GoogleFonts.poppins(
                    color: _goLiveNowChoice
                        ? Colors.white
                        : (isDark ? const Color(0xFF94A3B8) : AppColors.ink700),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: !_goLiveNowChoice
                      ? [
                          BoxShadow(
                            color: const Color(0xFF6366F1).withOpacity(0.35),
                            blurRadius: 10,
                            spreadRadius: -1,
                            offset: const Offset(0, 3),
                          )
                        ]
                      : null,
                ),
                child: ChoiceChip(
                  avatar: Icon(
                    Icons.calendar_month_rounded,
                    size: 15,
                    color: !_goLiveNowChoice
                        ? Colors.white
                        : (isDark ? const Color(0xFF94A3B8) : AppColors.ink700),
                  ),
                  label: Text(_type == LectureType.live
                      ? 'Schedule Meeting'
                      : 'Schedule Live Stream'),
                  selected: !_goLiveNowChoice,
                  onSelected: (val) {
                    if (val) {
                      setState(() => _goLiveNowChoice = false);
                      _pickSchedule();
                    }
                  },
                  selectedColor: const Color(0xFF6366F1),
                  backgroundColor: isDark ? const Color(0xFF1E243A) : const Color(0xFFF1F5F9),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: !_goLiveNowChoice
                          ? const Color(0xFF6366F1)
                          : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  labelStyle: GoogleFonts.poppins(
                    color: !_goLiveNowChoice
                        ? Colors.white
                        : (isDark ? const Color(0xFF94A3B8) : AppColors.ink700),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!_goLiveNowChoice) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    _scheduledAt == null
                        ? 'No schedule set'
                        : 'Scheduled: ${_scheduledAt!.toLocal()}',
                    style: GoogleFonts.poppins(
                      color: isDark ? const Color(0xFF94A3B8) : AppColors.ink600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _pickSchedule,
                  icon: const Icon(Icons.event),
                  label: const Text('Set time'),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ],

        if (_uploading) _uploadProgressWidget(),
      ],
    );

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        foregroundColor: isDark ? Colors.white : AppColors.textPrimary,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: (_saving || _uploading) ? null : () => Navigator.pop(context),
        ),
        title: Text(
          _isEdit ? 'Edit Lecture' : 'Add Lecture',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: AppButton(
              size: ButtonSize.sm,
              loading: _saving,
              onPressed: (_uploading || _saving) ? null : _submit,
              child: Text(_isEdit ? 'Save' : 'Add'),
            ),
          ),
        ],
      ),
      body: AuroraBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: dialogBody,
            ),
          ),
        ),
      ),
    );
  }
}
