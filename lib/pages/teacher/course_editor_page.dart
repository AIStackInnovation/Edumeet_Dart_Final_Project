import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/cloudinary_upload.dart';
import '../../services/courses_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_input.dart';
import '../../widgets/badge.dart';
import '../../widgets/navbar.dart';
import '../../widgets/spinner.dart';
import '../../widgets/toast.dart';

/// Course editor - ported from pages/teacher/CourseEditorPage.tsx.
/// Edit course metadata, manage lectures (add/edit/delete), go live / end,
/// and upload media to Cloudinary.
class CourseEditorPage extends StatefulWidget {
  final String courseId;
  const CourseEditorPage({super.key, required this.courseId});

  @override
  State<CourseEditorPage> createState() => _CourseEditorPageState();
}

class _CourseEditorPageState extends State<CourseEditorPage> {
  bool _loading = true;
  bool _saving = false;
  Course? _course;

  final _title = TextEditingController();
  final _subtitle = TextEditingController();
  final _description = TextEditingController();
  final _category = TextEditingController();
  final _price = TextEditingController();
  final _thumbnail = TextEditingController();
  String _level = 'Beginner';
  bool _published = false;
  bool _uploadingThumb = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    _description.dispose();
    _category.dispose();
    _price.dispose();
    _thumbnail.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final detail = await CoursesApi.get(widget.courseId);
      if (!mounted) return;
      final c = detail.course;
      _title.text = c.title;
      _subtitle.text = c.subtitle ?? '';
      _description.text = c.description ?? '';
      _category.text = c.category;
      _price.text = (c.priceCents / 100).toStringAsFixed(0);
      _thumbnail.text = c.thumbnailUrl ?? '';
      _level = c.level.isEmpty ? 'Beginner' : c.level;
      _published = c.isPublished;
      setState(() {
        _course = c;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final priceCents =
          ((double.tryParse(_price.text.trim()) ?? 0) * 100).round();
      final updated = await CoursesApi.update(widget.courseId, {
        'title': _title.text.trim(),
        'subtitle': _subtitle.text.trim(),
        'description': _description.text.trim(),
        'category': _category.text.trim(),
        'level': _level,
        'priceCents': priceCents,
        'thumbnailUrl': _thumbnail.text.trim(),
        'isPublished': _published,
      });
      if (!mounted) return;
      setState(() => _course = updated);
      toast.success('Saved');
    } on Object catch (e) {
      toast.error(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteCourse() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Course?'),
        content: const Text('This course and all its lectures will be permanently removed. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.red500)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await CoursesApi.delete(widget.courseId);
      if (mounted) {
        if (Navigator.canPop(context)) {
          context.pop();
        } else {
          context.go('/teach');
        }
      }
    } on Object catch (e) {
      toast.error(e.toString());
    }
  }

  Future<void> _uploadThumbnail() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    if (file.bytes == null) return;
    setState(() => _uploadingThumb = true);
    try {
      final url = await uploadToCloudinary(
        bytes: file.bytes!,
        filename: file.name,
        video: false,
      );
      if (!mounted) return;
      setState(() => _thumbnail.text = url);
      toast.success('Thumbnail uploaded');
    } on Object catch (e) {
      toast.error(e.toString());
    } finally {
      if (mounted) setState(() => _uploadingThumb = false);
    }
  }

  Future<void> _addOrEditLecture([Lecture? existing]) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _LectureDialog(
        courseId: widget.courseId,
        lecture: existing,
        nextOrderIndex: _course?.lectures.length ?? 0,
      ),
    );
    if (changed == true) await _load();
  }

  Future<void> _deleteLecture(Lecture l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete lecture?'),
        content: Text('"${l.title}" will be permanently removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child:
                const Text('Delete', style: TextStyle(color: AppColors.red500)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await LecturesApi.delete(l.id);
      toast.success('Lecture deleted');
      await _load();
    } on Object catch (e) {
      toast.error(e.toString());
    }
  }

  Future<void> _goLive(Lecture l) async {
    try {
      await LecturesApi.goLive(l.id);
      if (!mounted) return;
      context.go('/live/${l.id}');
    } on Object catch (e) {
      toast.error(e.toString());
    }
  }

  Future<void> _endLecture(Lecture l) async {
    try {
      await LecturesApi.end(l.id);
      toast.success('Class ended');
      await _load();
    } on Object catch (e) {
      toast.error(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppScaffold(body: Center(child: Spinner(size: 32)));
    }
    if (_course == null) {
      return const AppScaffold(
          body: Center(child: Text('Course not found.')));
    }
    final lectures = [..._course!.lectures]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    return AppScaffold(
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          if (Navigator.canPop(context)) {
                            context.pop();
                          } else {
                            context.go('/teach');
                          }
                        },
                        icon: const Icon(Icons.arrow_back),
                      ),
                      const SizedBox(width: 4),
                      const Text('Edit course',
                          style: TextStyle(
                              fontSize: 26, fontWeight: FontWeight.w800)),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Delete course',
                        onPressed: _deleteCourse,
                        icon: const Icon(Icons.delete_outline, color: AppColors.red500),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _Card(
                    title: 'Details',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppInput(label: 'Title', controller: _title),
                        const SizedBox(height: 12),
                        AppInput(label: 'Subtitle', controller: _subtitle),
                        const SizedBox(height: 12),
                        AppInput(
                            label: 'Description',
                            controller: _description,
                            maxLines: 4),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: AppInput(
                                  label: 'Category',
                                  controller: _category),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  const Text('Level',
                                      style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.ink700)),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                          color: AppColors.line),
                                      borderRadius:
                                          BorderRadius.circular(
                                              AppRadius.md),
                                    ),
                                    child:
                                        DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        value: _level,
                                        isExpanded: true,
                                        items: const [
                                          DropdownMenuItem(
                                              value: 'Beginner',
                                              child: Text('Beginner')),
                                          DropdownMenuItem(
                                              value: 'Intermediate',
                                              child:
                                                  Text('Intermediate')),
                                          DropdownMenuItem(
                                              value: 'Advanced',
                                              child: Text('Advanced')),
                                        ],
                                        onChanged: (v) => setState(
                                            () => _level =
                                                v ?? 'Beginner'),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        AppInput(
                          label: 'Price (INR)',
                          controller: _price,
                          keyboardType: TextInputType.number,
                          hint: '0 for free',
                        ),
                        const SizedBox(height: 12),
                        AppInput(
                          label: 'Thumbnail URL',
                          controller: _thumbnail,
                          suffix: IconButton(
                            tooltip: 'Upload image',
                            onPressed:
                                _uploadingThumb ? null : _uploadThumbnail,
                            icon: _uploadingThumb
                                ? const Spinner(size: 18)
                                : const Icon(Icons.upload_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Switch(
                              value: _published,
                              activeColor: AppColors.brand600,
                              onChanged: (v) =>
                                  setState(() => _published = v),
                            ),
                            const Text('Published'),
                            const Spacer(),
                            AppButton(
                              loading: _saving,
                              onPressed: _save,
                              child: const Text('Save changes'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _Card(
                    title: 'Lectures',
                    trailing: AppButton(
                      size: ButtonSize.sm,
                      icon: Icons.add,
                      onPressed: () => _addOrEditLecture(),
                      child: const Text('Add lecture'),
                    ),
                    child: lectures.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text('No lectures yet.',
                                  style:
                                      TextStyle(color: AppColors.ink500)),
                            ),
                          )
                        : Column(
                            children: [
                              for (final l in lectures)
                                _LectureManageRow(
                                  lecture: l,
                                  onEdit: () => _addOrEditLecture(l),
                                  onDelete: () => _deleteLecture(l),
                                  onGoLive: () => _goLive(l),
                                  onEnd: () => _endLecture(l),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;
  const _Card({required this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700)),
              const Spacer(),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _LectureManageRow extends StatelessWidget {
  final Lecture lecture;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onGoLive;
  final VoidCallback onEnd;
  const _LectureManageRow({
    required this.lecture,
    required this.onEdit,
    required this.onDelete,
    required this.onGoLive,
    required this.onEnd,
  });

  @override
  Widget build(BuildContext context) {
    final l = lecture;
    final isLive = l.type == LectureType.live || l.type == LectureType.stream;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.canvas,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Icon(
              l.type == LectureType.document
                  ? Icons.description_outlined
                  : l.type == LectureType.live
                      ? Icons.sensors_rounded
                      : l.type == LectureType.stream
                          ? Icons.podcasts_rounded
                          : Icons.play_circle_outline,
              size: 20,
              color: AppColors.ink500,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(l.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14)),
                      ),
                      const SizedBox(width: 8),
                      if (l.status == LectureStatus.live)
                        const AppBadge('LIVE', tone: BadgeTone.danger),
                      if (l.isFreePreview)
                        const Padding(
                          padding: EdgeInsets.only(left: 6),
                          child:
                              AppBadge('Preview', tone: BadgeTone.success),
                        ),
                    ],
                  ),
                  Text(lectureTypeToString(l.type),
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.ink400)),
                ],
              ),
            ),
            if (isLive) ...[
              if (l.status == LectureStatus.live)
                IconButton(
                  tooltip: 'End class',
                  onPressed: onEnd,
                  icon: const Icon(Icons.stop_circle_outlined,
                      color: AppColors.red500),
                )
              else
                IconButton(
                  tooltip: 'Go live',
                  onPressed: onGoLive,
                  icon: const Icon(Icons.sensors_rounded,
                      color: AppColors.brand600),
                ),
            ],
            IconButton(
              tooltip: 'Edit',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
            IconButton(
              tooltip: 'Delete',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline,
                  size: 20, color: AppColors.red500),
            ),
          ],
        ),
      ),
    );
  }
}

/// Add / edit lecture dialog with Cloudinary upload for video & documents.
class _LectureDialog extends StatefulWidget {
  final String courseId;
  final Lecture? lecture;
  final int nextOrderIndex;
  const _LectureDialog({
    required this.courseId,
    required this.lecture,
    required this.nextOrderIndex,
  });

  @override
  State<_LectureDialog> createState() => _LectureDialogState();
}

class _LectureDialogState extends State<_LectureDialog> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _videoUrl = TextEditingController();
  final _documentUrl = TextEditingController();
  final _duration = TextEditingController();
  LectureType _type = LectureType.recorded;
  bool _freePreview = false;
  DateTime? _scheduledAt;
  bool _saving = false;
  bool _uploading = false;
  double _uploadProgress = 0;

  bool get _isEdit => widget.lecture != null;

  @override
  void initState() {
    super.initState();
    final l = widget.lecture;
    if (l != null) {
      _title.text = l.title;
      _description.text = l.description ?? '';
      _videoUrl.text = l.videoUrl ?? '';
      _documentUrl.text = l.documentUrl ?? '';
      _duration.text = l.durationSec == null ? '' : '${l.durationSec}';
      _type = l.type;
      _freePreview = l.isFreePreview;
      _scheduledAt = l.scheduledAt;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _videoUrl.dispose();
    _documentUrl.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _pickAndUpload({required bool video}) async {
    final result = await FilePicker.platform.pickFiles(
      type: video ? FileType.video : FileType.any,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    if (file.bytes == null) return;
    setState(() {
      _uploading = true;
      _uploadProgress = 0;
    });
    try {
      final url = await uploadToCloudinary(
        bytes: file.bytes!,
        filename: file.name,
        video: video,
        onProgress: (p) => setState(() => _uploadProgress = p),
      );
      if (!mounted) return;
      setState(() {
        if (video) {
          _videoUrl.text = url;
        } else {
          _documentUrl.text = url;
        }
      });
      toast.success('Upload complete');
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
    if (_videoUrl.text.trim().isNotEmpty) {
      body['videoUrl'] = _videoUrl.text.trim();
    }
    if (_documentUrl.text.trim().isNotEmpty) {
      body['documentUrl'] = _documentUrl.text.trim();
    }
    final dur = int.tryParse(_duration.text.trim());
    if (dur != null) body['durationSec'] = dur;
    if (_scheduledAt != null) {
      body['scheduledAt'] = _scheduledAt!.toUtc().toIso8601String();
    }
    if (!_isEdit) body['orderIndex'] = widget.nextOrderIndex;

    try {
      if (_isEdit) {
        await LecturesApi.update(widget.lecture!.id, body);
      } else {
        await CoursesApi.addLecture(widget.courseId, body);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on Object catch (e) {
      toast.error(e.toString());
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showVideo =
        _type == LectureType.recorded || _type == LectureType.stream;
    final showDocument = _type == LectureType.document;
    final showSchedule =
        _type == LectureType.live || _type == LectureType.stream;

    return AlertDialog(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(_isEdit ? 'Edit lecture' : 'Add lecture'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppInput(label: 'Title', controller: _title),
              const SizedBox(height: 12),
              AppInput(
                  label: 'Description',
                  controller: _description,
                  maxLines: 2),
              const SizedBox(height: 12),
              const Text('Type',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final t in LectureType.values)
                    ChoiceChip(
                      label: Text(lectureTypeToString(t)),
                      selected: _type == t,
                      onSelected: (_) => setState(() => _type = t),
                      selectedColor: AppColors.brand500,
                      labelStyle: TextStyle(
                        color: _type == t
                            ? Colors.white
                            : AppColors.ink700,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                      backgroundColor: AppColors.surface,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (showVideo) ...[
                AppInput(
                  label: 'Video URL',
                  controller: _videoUrl,
                  suffix: IconButton(
                    tooltip: 'Upload video',
                    onPressed:
                        _uploading ? null : () => _pickAndUpload(video: true),
                    icon: const Icon(Icons.upload_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                AppInput(
                  label: 'Duration (seconds)',
                  controller: _duration,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
              ],
              if (showDocument) ...[
                AppInput(
                  label: 'Document URL',
                  controller: _documentUrl,
                  suffix: IconButton(
                    tooltip: 'Upload document',
                    onPressed: _uploading
                        ? null
                        : () => _pickAndUpload(video: false),
                    icon: const Icon(Icons.upload_rounded),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (showSchedule) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _scheduledAt == null
                            ? 'No schedule set'
                            : 'Scheduled: ${_scheduledAt!.toLocal()}',
                        style:
                            const TextStyle(color: AppColors.ink600),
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
              if (_uploading) ...[
                LinearProgressIndicator(
                  value: _uploadProgress == 0 ? null : _uploadProgress,
                  backgroundColor: AppColors.ink100,
                  valueColor:
                      const AlwaysStoppedAnimation(AppColors.brand500),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Checkbox(
                    value: _freePreview,
                    activeColor: AppColors.brand600,
                    onChanged: (v) =>
                        setState(() => _freePreview = v ?? false),
                  ),
                  const Text('Free preview'),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        AppButton(
          size: ButtonSize.sm,
          loading: _saving,
          onPressed: _submit,
          child: Text(_isEdit ? 'Save' : 'Add'),
        ),
      ],
    );
  }
}
