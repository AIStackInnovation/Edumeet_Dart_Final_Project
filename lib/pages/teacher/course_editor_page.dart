import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/models.dart';
import '../../services/cloudinary_upload.dart';
import '../../services/courses_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_input.dart';
import '../../widgets/shared_widgets.dart' hide AppBadge, BadgeTone;
import '../../widgets/aurora_background.dart';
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
  bool _showingEdit = false; // edit panel is hidden by default
  Course? _course;
  bool _showAllLectures = false;

  final _title = TextEditingController();
  final _subtitle = TextEditingController();
  final _description = TextEditingController();
  final _category = TextEditingController();
  final _price = TextEditingController();
  final _thumbnail = TextEditingController();
  String _level = 'Beginner';
  bool _published = false;
  bool _uploadingThumb = false;

  // ── Subscription state ──────────────────────────────────────────────────
  SubscriptionType _subscriptionType = SubscriptionType.paid;
  ValidityPeriod _validityPeriod = ValidityPeriod.oneMonth;
  int _customDays = 30;
  RenewalPolicy _renewalPolicy = RenewalPolicy.enabled;
  final _customDaysCtrl = TextEditingController(text: '30');
  final _renewalPriceCtrl = TextEditingController();
  final _renewalDiscountPercentCtrl = TextEditingController();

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
    _customDaysCtrl.dispose();
    _renewalPriceCtrl.dispose();
    _renewalDiscountPercentCtrl.dispose();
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
      _subscriptionType = c.subscriptionType;
      _renewalPolicy = c.renewalPolicy;
      _renewalPriceCtrl.text = c.renewalPrice != null ? (c.renewalPrice! / 100).toStringAsFixed(0) : '';
      _renewalDiscountPercentCtrl.text = c.renewalDiscountPercent != null ? c.renewalDiscountPercent!.toString() : '';
      if (c.validityDays == null) {
        _validityPeriod = ValidityPeriod.lifetime;
      } else if (c.validityDays == 30) {
        _validityPeriod = ValidityPeriod.oneMonth;
      } else if (c.validityDays == 90) {
        _validityPeriod = ValidityPeriod.threeMonths;
      } else if (c.validityDays == 180) {
        _validityPeriod = ValidityPeriod.sixMonths;
      } else if (c.validityDays == 365) {
        _validityPeriod = ValidityPeriod.twelveMonths;
      } else {
        _validityPeriod = ValidityPeriod.custom;
        _customDays = c.validityDays!;
        _customDaysCtrl.text = c.validityDays!.toString();
      }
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
      final renPriceText = _renewalPriceCtrl.text.trim();
      final renDiscountText = _renewalDiscountPercentCtrl.text.trim();
      final isFreeOrLifetime = _subscriptionType == SubscriptionType.free || _subscriptionType == SubscriptionType.lifetime;

      final updated = await CoursesApi.update(widget.courseId, {
        'title': _title.text.trim(),
        'subtitle': _subtitle.text.trim(),
        'description': _description.text.trim(),
        'category': _category.text.trim(),
        'level': _level,
        'priceCents': priceCents,
        'thumbnailUrl': _thumbnail.text.trim(),
        'isPublished': _published,
        'subscriptionType': subscriptionTypeToString(_subscriptionType),
        'validityDays': isFreeOrLifetime
            ? null
            : (_validityPeriod == ValidityPeriod.custom
                ? _customDays
                : validityPeriodToDays(_validityPeriod)),
        'renewalPolicy': renewalPolicyToString(_renewalPolicy),
        'renewalPrice': isFreeOrLifetime || renPriceText.isEmpty
            ? null
            : ((double.tryParse(renPriceText) ?? 0) * 100).round(),
        'renewalDiscountPercent': isFreeOrLifetime || renDiscountText.isEmpty
            ? null
            : int.tryParse(renDiscountText),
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
    final ok = await AppDialog.show<bool>(
      context,
      title: 'Delete Course?',
      content: const Text('This course and all its lectures will be permanently removed. This cannot be undone.'),
      actions: [
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
        ),
        Builder(
          builder: (context) => AppButton(
            size: ButtonSize.sm,
            variant: ButtonVariant.danger,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ),
      ],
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
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final changed = isMobile
        ? await showModalBottomSheet<dynamic>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => _LectureDialog(
              courseId: widget.courseId,
              lecture: existing,
              nextOrderIndex: _course?.lectures.length ?? 0,
            ),
          )
        : await showDialog<dynamic>(
            context: context,
            builder: (_) => _LectureDialog(
              courseId: widget.courseId,
              lecture: existing,
              nextOrderIndex: _course?.lectures.length ?? 0,
            ),
          );
    if (changed == null) return;
    // If a brand-new live/stream was created with "Go Live Now", redirect host
    if (changed is Lecture &&
        (changed.type == LectureType.live || changed.type == LectureType.stream) &&
        changed.scheduledAt == null) {
      try {
        await LecturesApi.goLive(changed.id);
        if (!mounted) return;
        context.go('/live/${changed.id}');
        return;
      } on Object catch (e) {
        toast.error(e.toString());
      }
    }
    await _load();
  }

  Future<void> _deleteLecture(Lecture l) async {
    final ok = await AppDialog.show<bool>(
      context,
      title: 'Delete lecture?',
      content: Text('"${l.title}" will be permanently removed.'),
      actions: [
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
        ),
        Builder(
          builder: (context) => AppButton(
            size: ButtonSize.sm,
            variant: ButtonVariant.danger,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ),
      ],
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
      return const AppScaffold(body: Center(child: Text('Course not found.')));
    }
    final interactive = _course!.lectures.where((l) => l.type == LectureType.live).toList()
      ..sort((a, b) {
        final dateA = a.createdAt ?? a.scheduledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final dateB = b.createdAt ?? b.scheduledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return dateB.compareTo(dateA);
      });
    final streams = _course!.lectures.where((l) => l.type == LectureType.stream).toList()
      ..sort((a, b) {
        final dateA = a.createdAt ?? a.scheduledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final dateB = b.createdAt ?? b.scheduledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return dateB.compareTo(dateA);
      });
    final recorded = _course!.lectures.where((l) => l.type == LectureType.recorded).toList()
      ..sort((a, b) {
        final dateA = a.createdAt ?? a.scheduledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final dateB = b.createdAt ?? b.scheduledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return dateB.compareTo(dateA);
      });
    final documents = _course!.lectures.where((l) => l.type == LectureType.document).toList()
      ..sort((a, b) {
        final dateA = a.createdAt ?? a.scheduledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final dateB = b.createdAt ?? b.scheduledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return dateB.compareTo(dateA);
      });
    final lectures = _course!.lectures;

    return AppScaffold(
      body: AuroraBackground(
        child: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header row ──────────────────────────────────────────
                  Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          if (_showingEdit) {
                            setState(() => _showingEdit = false);
                          } else if (Navigator.canPop(context)) {
                            context.pop();
                          } else {
                            context.go('/teach');
                          }
                        },
                        icon: const Icon(Icons.arrow_back),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _showingEdit
                              ? 'Edit course'
                              : (_course!.title.isEmpty
                                  ? 'Course'
                                  : _course!.title),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w800),
                        ),
                      ),
                      // Pencil icon → toggle edit panel
                      if (!_showingEdit)
                        IconButton(
                          tooltip: 'Edit course details',
                          onPressed: () => setState(() => _showingEdit = true),
                          icon: const Icon(Icons.edit_outlined,
                              color: AppColors.ink500),
                        ),
                      if (_showingEdit)
                        IconButton(
                          tooltip: 'Delete course',
                          onPressed: _deleteCourse,
                          icon: const Icon(Icons.delete_outline,
                              color: AppColors.red500),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ── Edit course form (hidden by default) ─────────────────
                  if (_showingEdit) ...[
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
                                      padding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12),
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                            color: AppColors.line),
                                        borderRadius:
                                            BorderRadius.circular(
                                                AppRadius.md),
                                      ),
                                      child: DropdownButtonHideUnderline(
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
                    const SizedBox(height: 16),

                    // ── Subscription & Validity Settings ─────────────────────
                    _Card(
                      title: 'Subscription & Validity',
                      child: StatefulBuilder(
                        builder: (ctx, setLocal) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Subscription Type
                              const Text('Subscription Type',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink700)),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: SubscriptionType.values.map((t) {
                                  final labels = {
                                    SubscriptionType.free: 'Free',
                                    SubscriptionType.paid: 'Paid',
                                    SubscriptionType.subscription: 'Subscription',
                                    SubscriptionType.lifetime: 'Lifetime',
                                  };
                                  return ChoiceChip(
                                    label: Text(labels[t]!),
                                    selected: _subscriptionType == t,
                                    onSelected: (_) => setState(() {
                                      _subscriptionType = t;
                                      setLocal(() {});
                                    }),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 16),

                              // Validity Period
                              if (_subscriptionType != SubscriptionType.free &&
                                  _subscriptionType != SubscriptionType.lifetime) ...[
                                const Text('Validity Period',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink700)),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: ValidityPeriod.values.map((p) {
                                    return ChoiceChip(
                                      label: Text(validityPeriodLabel(p)),
                                      selected: _validityPeriod == p,
                                      onSelected: (_) => setState(() {
                                        _validityPeriod = p;
                                        setLocal(() {});
                                      }),
                                    );
                                  }).toList(),
                                ),
                                if (_validityPeriod == ValidityPeriod.custom) ...[
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _customDaysCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Custom Duration (days)',
                                      border: OutlineInputBorder(),
                                    ),
                                    onChanged: (v) {
                                      final d = int.tryParse(v);
                                      if (d != null) setState(() => _customDays = d);
                                    },
                                  ),
                                ],
                                const SizedBox(height: 16),

                                // Renewal Policy
                                const Text('Renewal Policy',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink700)),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: RenewalPolicy.values.map((r) {
                                    final labels = {
                                      RenewalPolicy.enabled:  'Enabled',
                                      RenewalPolicy.disabled: 'Disabled',
                                      RenewalPolicy.auto:     'Auto Renew',
                                      RenewalPolicy.manual:   'Manual Renew',
                                    };
                                    return ChoiceChip(
                                      label: Text(labels[r]!),
                                      selected: _renewalPolicy == r,
                                      onSelected: (_) => setState(() {
                                        _renewalPolicy = r;
                                        setLocal(() {});
                                      }),
                                    );
                                  }).toList(),
                                 ),
                                 const SizedBox(height: 16),
                                 const Text('Optional Renewal Pricing',
                                     style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink700)),
                                 const SizedBox(height: 8),
                                 Row(
                                   children: [
                                     Expanded(
                                       child: TextField(
                                         controller: _renewalPriceCtrl,
                                         keyboardType: TextInputType.number,
                                         decoration: const InputDecoration(
                                           labelText: 'Renewal Price (₹)',
                                           border: OutlineInputBorder(),
                                           hintText: 'e.g. 500',
                                         ),
                                         onChanged: (_) => setLocal(() {}),
                                       ),
                                     ),
                                     const SizedBox(width: 12),
                                     Expanded(
                                       child: TextField(
                                         controller: _renewalDiscountPercentCtrl,
                                         keyboardType: TextInputType.number,
                                         decoration: const InputDecoration(
                                           labelText: 'Renewal Discount %',
                                           border: OutlineInputBorder(),
                                           hintText: 'e.g. 20',
                                         ),
                                         onChanged: (_) => setLocal(() {}),
                                       ),
                                     ),
                                   ],
                                 ),
                              ],

                              const SizedBox(height: 16),
                              // Summary chip
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: AppColors.brand50,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppColors.brand200),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.brand600),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _subscriptionType == SubscriptionType.free
                                            ? 'Free course — no expiry, no renewal needed.'
                                            : _subscriptionType == SubscriptionType.lifetime
                                                ? 'Lifetime access — student pays once, never expires.'
                                                : 'Students get ${validityPeriodLabel(_validityPeriod)} access. Renewal: ${renewalPolicyToString(_renewalPolicy).toLowerCase()}.',
                                        style: const TextStyle(fontSize: 12, color: AppColors.brand700),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // ── Add lecture button ────────────────────────────────────
                  if (!_showingEdit) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Lectures',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w700)),
                        AppButton(
                          size: ButtonSize.sm,
                          icon: Icons.add,
                          onPressed: () => _addOrEditLecture(),
                          child: const Text('Add lecture'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (lectures.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(color: AppColors.line),
                        ),
                        child: const Center(
                          child: Text('No lectures yet. Tap + Add lecture.',
                              style: TextStyle(color: AppColors.ink500)),
                        ),
                      )
                    else
                      LayoutBuilder(builder: (ctx, bc) {
                        Widget buildCard({
                          required String title,
                          required IconData icon,
                          required Color iconBg,
                          required List<Lecture> list,
                        }) {
                          if (list.isEmpty) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => _TeacherLectureListPage(
                                        title: title,
                                        icon: icon,
                                        iconBg: iconBg,
                                        lectures: list,
                                        onJoin: (l) => context.go('/live/${l.id}'),
                                        onEdit: (l) {
                                          Navigator.pop(context);
                                          _addOrEditLecture(l);
                                        },
                                        onDelete: _deleteLecture,
                                        onGoLive: _goLive,
                                        onEnd: _endLecture,
                                      ),
                                    ),
                                  ).then((_) => _load());
                                },
                                borderRadius: BorderRadius.circular(AppRadius.lg),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 18),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.lg),
                                    border: Border.all(color: AppColors.line),
                                    boxShadow: AppShadows.card,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 56,
                                        height: 56,
                                        decoration: BoxDecoration(
                                          color: iconBg,
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        child: Icon(icon,
                                            color: Colors.white, size: 28),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${list.length}',
                                              style: const TextStyle(
                                                fontSize: 28,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.ink700,
                                                height: 1.1,
                                              ),
                                            ),
                                            Text(
                                              title,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                color: AppColors.ink400,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.arrow_forward_ios_rounded,
                                        color: AppColors.ink300,
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }

                        final wide = bc.maxWidth > 500;
                        final cards = <Widget>[
                          buildCard(
                            title: 'Interactive Sessions',
                            icon: Icons.sensors_rounded,
                            iconBg: const Color(0xFF6366F1),
                            list: interactive,
                          ),
                          buildCard(
                            title: 'Live Streams',
                            icon: Icons.podcasts_rounded,
                            iconBg: const Color(0xFFEC4899),
                            list: streams,
                          ),
                          buildCard(
                            title: 'Recorded Videos',
                            icon: Icons.play_circle_fill_rounded,
                            iconBg: const Color(0xFF7C3AED),
                            list: recorded,
                          ),
                          buildCard(
                            title: 'Documents / Notes',
                            icon: Icons.description_rounded,
                            iconBg: const Color(0xFF0891B2),
                            list: documents,
                          ),
                        ].where((w) => w is! SizedBox).toList();

                        if (wide && cards.length >= 2) {
                          return Column(
                            children: [
                              for (var i = 0; i < cards.length; i += 2)
                                Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: cards[i]),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: i + 1 < cards.length
                                          ? cards[i + 1]
                                          : const SizedBox.shrink(),
                                    ),
                                  ],
                                ),
                            ],
                          );
                        }
                        return Column(children: cards);
                      }),
                  ],

                  // ── If in edit mode also show the lectures section below ──
                  if (_showingEdit) ...[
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
                                    onJoin: (l.type == LectureType.live ||
                                            l.type == LectureType.stream)
                                        ? () => context.go('/live/${l.id}')
                                        : null,
                                    onEdit: () => _addOrEditLecture(l),
                                    onDelete: () => _deleteLecture(l),
                                    onGoLive: () => _goLive(l),
                                    onEnd: () => _endLecture(l),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ],
              ),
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
  final VoidCallback? onJoin;   // null for non-live types
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onGoLive;
  final VoidCallback onEnd;
  const _LectureManageRow({
    required this.lecture,
    this.onJoin,
    required this.onEdit,
    required this.onDelete,
    required this.onGoLive,
    required this.onEnd,
  });

  @override
  Widget build(BuildContext context) {
    final l = lecture;
    final isLiveType =
        l.type == LectureType.live || l.type == LectureType.stream;
    final isLive = l.status == LectureStatus.live;
    final isEnded = l.status == LectureStatus.ended;
    // Scheduled = not yet live and not ended (only LIVE/STREAM types)
    final isScheduled = isLiveType && !isLive && !isEnded;
    // Row is tappable for host when lecture is live-type and not ended
    final tappable = isLiveType && !isEnded && onJoin != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: tappable ? onJoin : null,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isLive
                  ? const Color(0xFFFFF1F1)
                  : AppColors.canvas,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: isLive
                    ? AppColors.red500.withOpacity(0.4)
                    : AppColors.line,
              ),
            ),
            child: Row(
              children: [
                // ── Type icon ────────────────────────────────────────────
                Icon(
                  l.type == LectureType.document
                      ? Icons.description_outlined
                      : l.type == LectureType.live
                          ? Icons.sensors_rounded
                          : l.type == LectureType.stream
                              ? Icons.podcasts_rounded
                              : Icons.play_circle_outline,
                  size: 20,
                  color: isLive ? AppColors.red500 : AppColors.ink400,
                ),
                const SizedBox(width: 10),

                // ── Title + badges ───────────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              l.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: isEnded
                                    ? AppColors.ink400
                                    : AppColors.ink700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Status badge
                          if (isLive)
                            _LiveBadge()
                          else if (isEnded)
                            _StatusChip('ENDED', AppColors.ink400)
                          else if (isLiveType && isScheduled)
                            _StatusChip('SCHEDULED', AppColors.brand500),
                          if (l.isFreePreview)
                            const Padding(
                              padding: EdgeInsets.only(left: 4),
                              child:
                                  AppBadge('Preview', tone: BadgeTone.success),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      // Hint text when tappable
                      Text(
                        tappable
                            ? '${lectureTypeToUiString(l.type)}  •  Tap to join'
                            : lectureTypeToUiString(l.type),
                        style: TextStyle(
                          fontSize: 11,
                          color: tappable
                              ? AppColors.brand500
                              : AppColors.ink400,
                        ),
                      ),
                      if (l.scheduledAt != null || l.createdAt != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          l.scheduledAt != null
                              ? 'Scheduled: ${DateFormat('dd MMM yyyy, hh:mm a').format(l.scheduledAt!.toLocal())}'
                              : 'Created: ${DateFormat('dd MMM yyyy, hh:mm a').format(l.createdAt!.toLocal())}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.ink400,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // ── Action buttons ───────────────────────────────────────
                if (isLive) ...[
                  // LIVE: Enter + End
                  IconButton(
                    tooltip: 'Join live',
                    onPressed: onJoin,
                    icon: const Icon(Icons.login_rounded,
                        color: AppColors.brand600, size: 22),
                  ),
                  IconButton(
                    tooltip: 'End class',
                    onPressed: onEnd,
                    icon: const Icon(Icons.stop_circle_outlined,
                        color: AppColors.red500, size: 22),
                  ),
                ] else if (isEnded) ...[
                  // ENDED: delete only
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline,
                        size: 20, color: AppColors.red500),
                  ),
                ] else if (isScheduled) ...[
                  // SCHEDULED: Enter (with countdown) + Edit + Delete
                  IconButton(
                    tooltip: 'Enter session',
                    onPressed: onJoin,
                    icon: const Icon(Icons.login_rounded,
                        color: AppColors.brand600, size: 22),
                  ),
                  IconButton(
                    tooltip: 'Edit',
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined,
                        size: 20, color: AppColors.ink500),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline,
                        size: 20, color: AppColors.red500),
                  ),
                ] else ...[
                  // Recorded / Document: Edit + Delete
                  IconButton(
                    tooltip: 'Edit',
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined,
                        size: 20, color: AppColors.ink500),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline,
                        size: 20, color: AppColors.red500),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Animated pulsing red LIVE badge.
class _LiveBadge extends StatefulWidget {
  @override
  State<_LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<_LiveBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: Color.lerp(AppColors.red500, const Color(0xFFFF6B6B),
              _anim.value)!,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            const Text('LIVE',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5)),
          ],
        ),
      ),
    );
  }
}

/// Simple small status chip (SCHEDULED, ENDED, etc.).
class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusChip(this.label, this.color);
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4),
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
  // These store the Cloudinary URLs after successful upload
  String _videoUrl = '';
  String _documentUrl = '';
  final _duration = TextEditingController();
  LectureType _type = LectureType.recorded;
  bool _freePreview = false;
  DateTime? _scheduledAt;
  bool _goLiveNowChoice = true;
  bool _saving = false;
  bool _uploading = false;
  double _uploadProgress = 0; // 0.0 – 1.0
  int _uploadTotalBytes = 0;

  // Names of picked files (for display only)
  String _pickedVideoName = '';
  String _pickedDocName = '';

  static const int _maxBytes = 100 * 1024 * 1024; // 100 MB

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
      if (_videoUrl.isNotEmpty) _pickedVideoName = 'Existing upload';
      if (_documentUrl.isNotEmpty) _pickedDocName = 'Existing upload';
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
      type: video ? FileType.video : FileType.any,
      withData: true,
      allowCompression: false,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;

    Uint8List? bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }
    if (bytes == null) {
      toast.error('Could not read file');
      return;
    }

    // 100 MB size guard
    if (bytes.length > _maxBytes) {
      toast.error(
          'File exceeds 100 MB limit (${(bytes.length / 1024 / 1024).toStringAsFixed(1)} MB)');
      return;
    }

    setState(() {
      _uploading = true;
      _uploadProgress = 0;
      _uploadTotalBytes = bytes!.length;
    });

    try {
      final url = await uploadToCloudinary(
        bytes: bytes,
        filename: file.name,
        video: video,
        onProgress: (p) => setState(() => _uploadProgress = p),
      );
      if (!mounted) return;
      setState(() {
        if (video) {
          _videoUrl = url;
          _pickedVideoName = file.name;
        } else {
          _documentUrl = url;
          _pickedDocName = file.name;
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

  // ── Helpers ──────────────────────────────────────────────────────────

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
        // 100 MB limit note
        Row(
          children: [
            const Icon(Icons.info_outline, size: 13, color: AppColors.ink400),
            const SizedBox(width: 4),
            Text(
              'Maximum file size: 100 MB',
              style: const TextStyle(fontSize: 11, color: AppColors.ink400),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            // Pick file button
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
            // Show uploaded file badge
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
          // Title row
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
              // Percentage badge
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
          // Progress bar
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
          // Uploaded / Remaining row — use Wrap to avoid overflow on small screens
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

  // ── build ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final showVideo = _type == LectureType.recorded;
    final showDocument = _type == LectureType.document;
    final showSchedule =
        _type == LectureType.live || _type == LectureType.stream;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.sizeOf(context).width < 600;

    final dialogBody = Column(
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

    final actionsList = [
      TextButton(
        onPressed:
            (_saving || _uploading) ? null : () => Navigator.pop(context, false),
        child: Text(
          'Cancel',
          style: GoogleFonts.poppins(
            color: isDark ? const Color(0xFF94A3B8) : AppColors.ink600,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      AppButton(
        size: ButtonSize.sm,
        loading: _saving,
        onPressed: (_uploading || _saving) ? null : _submit,
        child: Text(_isEdit ? 'Save' : 'Add'),
      ),
    ];

    if (isMobile) {
      return Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl2)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: kBrandGradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.note_add_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Text(
                  _isEdit ? 'Edit Lecture' : 'Add Lecture',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Flexible(
              child: SingleChildScrollView(
                child: dialogBody,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: actionsList,
            ),
          ],
        ),
      );
    }

    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF161B2E) : Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: isDark ? Colors.black.withOpacity(0.6) : Colors.black.withOpacity(0.15),
      elevation: 24,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0),
          width: 1.5,
        ),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: kBrandGradient,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.note_add_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Text(
            _isEdit ? 'Edit Lecture' : 'Add Lecture',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w800,
              fontSize: 20,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: dialogBody,
        ),
      ),
      actions: actionsList,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Teacher's full-page lecture list per category with manage actions
// ─────────────────────────────────────────────────────────────────────────────

class _TeacherLectureListPage extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconBg;
  final List<Lecture> lectures;
  final void Function(Lecture) onJoin;
  final void Function(Lecture) onEdit;
  final Future<void> Function(Lecture) onDelete;
  final Future<void> Function(Lecture) onGoLive;
  final Future<void> Function(Lecture) onEnd;

  const _TeacherLectureListPage({
    required this.title,
    required this.icon,
    required this.iconBg,
    required this.lectures,
    required this.onJoin,
    required this.onEdit,
    required this.onDelete,
    required this.onGoLive,
    required this.onEnd,
  });

  String _fmtDate(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${local.day}/${local.month}, $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink700,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: lectures.isEmpty
          ? const Center(
              child: Text('No items in this section.',
                  style: TextStyle(color: AppColors.ink400)))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: lectures.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (ctx, i) {
                final l = lectures[i];
                final isLiveType =
                    l.type == LectureType.live || l.type == LectureType.stream;
                final isLive = l.status == LectureStatus.live;
                final isEnded = l.status == LectureStatus.ended;
                final isScheduled = isLiveType && !isLive && !isEnded;

                return Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      children: [
                        // Main info row
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: iconBg.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(icon, color: iconBg, size: 22),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14.5,
                                        color: AppColors.ink700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        if (isLive) ...[
                                          _statusPill('LIVE', Colors.red),
                                          const SizedBox(width: 8),
                                        ] else if (isEnded) ...[
                                          _statusPill('ENDED', AppColors.ink400),
                                          const SizedBox(width: 8),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    if (isScheduled && l.scheduledAt != null)
                                      Text(
                                        'Scheduled: ${_fmtDate(l.scheduledAt!)}',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.ink400),
                                      )
                                    else if (l.createdAt != null)
                                      Text(
                                        'Created: ${_fmtDate(l.createdAt!)}',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.ink400),
                                      ),
                                  ],
                                ),
                              ),
                              // Edit button (not for live streams, nor for live/ended live-type lectures)
                              if (!isLive &&
                                  l.type != LectureType.stream &&
                                  !(l.type == LectureType.live && isEnded))
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined,
                                      size: 20, color: AppColors.ink400),
                                  onPressed: () => onEdit(l),
                                  tooltip: 'Edit',
                                ),
                              // Delete button
                              IconButton(
                                icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 20,
                                    color: AppColors.red500),
                                onPressed: () => onDelete(l),
                                tooltip: 'Delete',
                              ),
                            ],
                          ),
                        ),
                        // Action bar for live-type lectures
                        if (isLiveType) ...[
                          const Divider(height: 1, color: AppColors.line),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            child: Row(
                              children: [
                                if (isLive) ...[
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => onJoin(l),
                                      icon: const Icon(
                                          Icons.login_rounded,
                                          size: 16),
                                      label: const Text('Join'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.brand600,
                                        side: const BorderSide(
                                            color: AppColors.brand500),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => onEnd(l),
                                      icon: const Icon(
                                          Icons.stop_circle_outlined,
                                          size: 16),
                                      label: const Text('End class'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.red500,
                                        side: const BorderSide(
                                            color: AppColors.red500),
                                      ),
                                    ),
                                  ),
                                ] else if (isScheduled) ...[
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => onGoLive(l),
                                      icon: const Icon(
                                          Icons.sensors_rounded,
                                          size: 16,
                                          color: Colors.white),
                                      label: const Text('Go Live',
                                          style:
                                              TextStyle(color: Colors.white)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.brand600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _statusPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5),
      ),
    );
  }
}
