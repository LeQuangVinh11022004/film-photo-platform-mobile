import 'dart:math' as math;

import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../../core/widgets/device_image_picker.dart';
import '../models/expert_workshop.dart';
import '../services/workshop_api_service.dart';

class WorkshopFormSheet extends StatefulWidget {
  final ExpertWorkshop? initial;
  final DateTime date;
  final int minCapacity;
  final Future<String?> Function(ExpertWorkshop draft)? onSubmit;

  const WorkshopFormSheet({
    super.key,
    this.initial,
    required this.date,
    this.minCapacity = 0,
    this.onSubmit,
  });

  @override
  State<WorkshopFormSheet> createState() => _WorkshopFormSheetState();
}

class _WorkshopFormSheetState extends State<WorkshopFormSheet> {
  static const Color _accent = AppColors.expertPrimary;

  List<String> _weekdays(BuildContext context) => [
        context.tr('Thứ 2', 'Monday'),
        context.tr('Thứ 3', 'Tuesday'),
        context.tr('Thứ 4', 'Wednesday'),
        context.tr('Thứ 5', 'Thursday'),
        context.tr('Thứ 6', 'Friday'),
        context.tr('Thứ 7', 'Saturday'),
        context.tr('Chủ nhật', 'Sunday'),
      ];

  static const List<String> _presetWorkshopCategories = [
    'Phòng tối B&W',
    'Tráng màu C-41',
    'Đo sáng & Máy cơ',
    'Chân dung Film',
  ];

  final _key = GlobalKey<FormState>();
  late final TextEditingController _title,
      _description,
      _location,
      _capacity,
      _price,
      _workshopCategoryCtrl;
  late DateTime _date;
  late TimeOfDay _start, _end;
  String _coverImageUrl = '';
  bool _isUploadingCover = false;
  bool _isSaving = false;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final x = widget.initial;
    _title = TextEditingController(text: x?.title ?? '');
    _description = TextEditingController(text: x?.description ?? '');
    _location = TextEditingController(text: x?.location ?? '');
    _capacity = TextEditingController(
      text: '${(x != null && x.capacity > 0) ? x.capacity : 15}',
    );
    _price = TextEditingController(
      text: (x != null && x.price > 0) ? '${x.price.toInt()}' : '0',
    );
    _workshopCategoryCtrl = TextEditingController(
      text: x?.workshopCategory?.trim() ?? '',
    );
    _coverImageUrl = x?.coverImageUrl ?? '';
    if (x != null) {
      _date = x.date;
      _start = _parse(x.startTime);
      _end = _parse(x.endTime);
    } else {
      final now = TimezoneUtils.vietnamNow();
      final candidate = TimezoneUtils.vietnamDateTime(
        widget.date.year,
        widget.date.month,
        widget.date.day,
        9,
        0,
      );
      if (!candidate.isAfter(now)) {
        final tomorrow = now.add(const Duration(days: 1));
        _date = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
      } else {
        _date = DateTime(widget.date.year, widget.date.month, widget.date.day);
      }
      _start = const TimeOfDay(hour: 9, minute: 0);
      _end = const TimeOfDay(hour: 11, minute: 0);
    }
  }

  TimeOfDay _parse(String value) {
    final p = value.split(':');
    return TimeOfDay(
      hour: p.isNotEmpty ? (int.tryParse(p[0]) ?? 9) : 9,
      minute: p.length > 1 ? (int.tryParse(p[1]) ?? 0) : 0,
    );
  }

  String _time(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  int get _durationMinutes =>
      (_end.hour * 60 + _end.minute) - (_start.hour * 60 + _start.minute);

  String _durationLabel(BuildContext context) {
    final mins = _durationMinutes;
    if (mins <= 0) {
      return context.tr(
        'Giờ kết thúc cần sau giờ bắt đầu',
        'End time must be after start time',
      );
    }
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h > 0 && m > 0) {
      return context.tr(
        'Thời lượng: $h giờ $m phút',
        'Duration: ${h}h ${m}m',
      );
    }
    if (h > 0) {
      return context.tr('Thời lượng: $h giờ', 'Duration: ${h}h');
    }
    return context.tr('Thời lượng: $m phút', 'Duration: ${m}m');
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    _capacity.dispose();
    _price.dispose();
    _workshopCategoryCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadCover() async {
    final picked = await DeviceImagePicker.pickImageFromDevice(
      context,
      title: context.tr('Chọn ảnh bìa Workshop', 'Select workshop cover image'),
    );
    if (!mounted || picked == null || picked.isEmpty) return;
    final localPath = SafeNetworkImage.extractLocalFilePath(picked) ?? picked;
    if (localPath.isEmpty) return;

    setState(() => _isUploadingCover = true);
    final res = await WorkshopApiService()
        .uploadWorkshopCoverImage(XFile(localPath));
    if (!mounted) return;
    setState(() => _isUploadingCover = false);
    if (res['success'] == true) {
      setState(() => _coverImageUrl = res['coverImageUrl']?.toString() ?? '');
    } else if (res['message'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'].toString()),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  InputDecoration _dec({
    required String hint,
    required IconData icon,
    bool alignTop = false,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: context.textSecColor, fontSize: 13.5),
      prefixIcon: alignTop
          ? Padding(
              padding: const EdgeInsets.only(bottom: 42),
              child: Icon(icon, size: 20, color: _accent),
            )
          : Icon(icon, size: 20, color: _accent),
      filled: true,
      fillColor: context.bgColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: context.borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: context.borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = TimezoneUtils.vietnamNow();
    final minDate = DateTime(now.year, now.month, now.day);
    final initial = _date.isBefore(minDate) ? minDate : _date;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: now.add(const Duration(days: 730)),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickStart() async {
    final t = await showTimePicker(context: context, initialTime: _start);
    if (t != null) setState(() => _start = t);
  }

  Future<void> _pickEnd() async {
    final t = await showTimePicker(context: context, initialTime: _end);
    if (t != null) setState(() => _end = t);
  }

  void _stepCapacity(int delta) {
    final current = int.tryParse(_capacity.text.trim()) ?? 10;
    final next = (current + delta).clamp(1, 500);
    setState(() {
      _capacity.text = '$next';
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_key.currentState!.validate()) return;
    if (_durationMinutes <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Giờ kết thúc phải sau giờ bắt đầu.',
              'End time must be after start time.',
            ),
          ),
        ),
      );
      return;
    }
    final startDateTime = TimezoneUtils.vietnamDateTime(
      _date.year,
      _date.month,
      _date.day,
      _start.hour,
      _start.minute,
    );
    if (!startDateTime.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Thời gian bắt đầu workshop phải ở tương lai.',
              'Workshop start time must be in the future.',
            ),
          ),
        ),
      );
      return;
    }
    final parsedPrice = double.tryParse(
          _price.text.trim().replaceAll('.', '').replaceAll(',', ''),
        ) ??
        0.0;
    final draft = ExpertWorkshop(
      id: widget.initial?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: _title.text.trim(),
      description: _description.text.trim(),
      date: DateTime(_date.year, _date.month, _date.day),
      startTime: _time(_start),
      endTime: _time(_end),
      location: _location.text.trim(),
      capacity: int.parse(_capacity.text.trim()),
      category: widget.initial?.category ?? 'SCHEDULED',
      workshopCategory: _workshopCategoryCtrl.text.trim().isNotEmpty
          ? _workshopCategoryCtrl.text.trim()
          : null,
      coverImageUrl: _coverImageUrl,
      price: parsedPrice < 0 ? 0.0 : parsedPrice,
      spaceId: widget.initial?.spaceId,
      spaceName: widget.initial?.spaceName,
    );
    if (widget.onSubmit != null) {
      setState(() => _isSaving = true);
      final errorMessage = await widget.onSubmit!(draft);
      if (!mounted) return;
      setState(() => _isSaving = false);
      if (errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
    }
    Navigator.pop(context, draft);
  }

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: TextStyle(
            color: context.textColor,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.90;
    final dateFormatted =
        '${_weekdays(context)[_date.weekday - 1]}, ${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}';
    final validDuration = _durationMinutes > 0;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: Container(
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: context.textSecColor.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        _editing
                            ? Icons.edit_calendar_rounded
                            : Icons.school_rounded,
                        color: _accent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _editing
                                ? context.tr(
                                    'Chỉnh Sửa Workshop',
                                    'Edit Workshop',
                                  )
                                : context.tr(
                                    'Tạo Workshop Mới',
                                    'Create New Workshop',
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.textColor,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.tr(
                              'Thiết lập buổi chia sẻ kỹ thuật dành cho Photographer',
                              'Set up a technical workshop session for Photographers',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.textSecColor,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.close_rounded,
                        color: context.textSecColor,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: context.borderColor),
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + safeBottom),
                  child: Form(
                    key: _key,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fieldLabel(
                          context.tr('Chủ đề Workshop', 'Workshop Topic'),
                        ),
                        TextFormField(
                          controller: _title,
                          textInputAction: TextInputAction.next,
                          style: TextStyle(
                            color: context.textColor,
                            fontSize: 14,
                          ),
                          decoration: _dec(
                            hint: context.tr(
                              'VD: Kỹ thuật tráng film đen trắng D-76 cơ bản',
                              'E.g. Intro to B&W D-76 Film Developing',
                            ),
                            icon: Icons.title_rounded,
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? context.tr(
                                  'Vui lòng nhập tiêu đề workshop.',
                                  'Please enter a workshop title.',
                                )
                              : null,
                        ),
                        const SizedBox(height: 14),
                        _fieldLabel(
                          context.tr(
                            'Nội dung & Mô tả chi tiết',
                            'Content & Description',
                          ),
                        ),
                        TextFormField(
                          controller: _description,
                          minLines: 3,
                          maxLines: 5,
                          style: TextStyle(
                            color: context.textColor,
                            fontSize: 14,
                          ),
                          decoration: _dec(
                            hint: context.tr(
                              'Tóm tắt kiến thức sẽ hướng dẫn, dụng cụ cần chuẩn bị...',
                              'Summarize key topics covered, required equipment...',
                            ),
                            icon: Icons.notes_rounded,
                            alignTop: true,
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? context.tr(
                                  'Vui lòng nhập mô tả nội dung.',
                                  'Please enter a description.',
                                )
                              : null,
                        ),
                        const SizedBox(height: 16),
                        _fieldLabel(
                          context.tr('Thời gian tổ chức', 'Schedule'),
                        ),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: context.bgColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: context.borderColor),
                          ),
                          child: Column(
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: _pickDate,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.calendar_month_rounded,
                                        color: _accent,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              context.tr('Ngày diễn ra', 'Date'),
                                              style: TextStyle(
                                                color: context.textSecColor,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              dateFormatted,
                                              style: TextStyle(
                                                color: context.textColor,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        context.tr('Đổi ngày', 'Change'),
                                        style: const TextStyle(
                                          color: _accent,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Divider(
                                  height: 1,
                                  color: context.borderColor,
                                ),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: _TimeSelectBox(
                                      label: context.tr(
                                        'Giờ bắt đầu',
                                        'Start time',
                                      ),
                                      value: _time(_start),
                                      onTap: _pickStart,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _TimeSelectBox(
                                      label: context.tr(
                                        'Giờ kết thúc',
                                        'End time',
                                      ),
                                      value: _time(_end),
                                      onTap: _pickEnd,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: (validDuration
                                          ? _accent
                                          : Colors.redAccent)
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      validDuration
                                          ? Icons.timelapse_rounded
                                          : Icons.error_outline_rounded,
                                      size: 15,
                                      color: validDuration
                                          ? _accent
                                          : Colors.redAccent,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        _durationLabel(context),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: validDuration
                                              ? _accent
                                              : Colors.redAccent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _fieldLabel(
                          context.tr(
                            'Địa điểm hoặc Link trực tuyến',
                            'Location or Online Link',
                          ),
                        ),
                        TextFormField(
                          controller: _location,
                          textInputAction: TextInputAction.next,
                          style: TextStyle(
                            color: context.textColor,
                            fontSize: 14,
                          ),
                          decoration: _dec(
                            hint: context.tr(
                              'VD: Saigon Analog Lab - Q.1 hoặc Google Meet',
                              'E.g. Saigon Analog Lab - Dist. 1 or Google Meet',
                            ),
                            icon: Icons.location_on_outlined,
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? context.tr(
                                  'Vui lòng nhập địa điểm tổ chức.',
                                  'Please enter a location.',
                                )
                              : null,
                        ),
                        const SizedBox(height: 14),
                        _fieldLabel(
                          context.tr(
                            'Số lượng học viên tối đa',
                            'Maximum Attendees',
                          ),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _capacity,
                                keyboardType: TextInputType.number,
                                style: TextStyle(
                                  color: context.textColor,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                                decoration: _dec(
                                  hint: context.tr(
                                    'Số người tối đa',
                                    'Max attendees',
                                  ),
                                  icon: Icons.groups_2_outlined,
                                ),
                                validator: (v) {
                                  final n = int.tryParse((v ?? '').trim());
                                  if (n == null || n < 1) {
                                    return context.tr(
                                      'Nhập số lớn hơn 0.',
                                      'Enter a number greater than 0.',
                                    );
                                  }
                                  if (widget.minCapacity > 0 &&
                                      n < widget.minCapacity) {
                                    return context.tr(
                                      'Không nhỏ hơn ${widget.minCapacity} người đã đăng ký.',
                                      'Cannot be less than ${widget.minCapacity} already registered.',
                                    );
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.outlined(
                              onPressed: () => _stepCapacity(-5),
                              tooltip: context.tr(
                                'Giảm 5 người',
                                'Decrease by 5',
                              ),
                              icon: const Icon(Icons.remove_rounded, size: 18),
                            ),
                            IconButton.outlined(
                              onPressed: () => _stepCapacity(5),
                              tooltip: context.tr(
                                'Tăng 5 người',
                                'Increase by 5',
                              ),
                              icon: const Icon(Icons.add_rounded, size: 18),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _fieldLabel(
                          context.tr(
                            'Học phí tham dự (VNĐ — 0 = Miễn phí)',
                            'Fee (VND — 0 = Free)',
                          ),
                        ),
                        TextFormField(
                          controller: _price,
                          keyboardType: TextInputType.number,
                          style: TextStyle(
                            color: context.textColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: _dec(
                            hint: context.tr(
                              '0 (Miễn phí) hoặc nhập số tiền VNĐ',
                              '0 (Free) or fee in VND',
                            ),
                            icon: Icons.payments_outlined,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _fieldLabel(
                          context.tr(
                            'Phân loại Workshop (Tùy chọn)',
                            'Workshop Category (Optional)',
                          ),
                        ),
                        TextFormField(
                          controller: _workshopCategoryCtrl,
                          style: TextStyle(
                            color: context.textColor,
                            fontSize: 14,
                          ),
                          decoration: _dec(
                            hint: context.tr(
                              'VD: Phòng tối B&W, Tráng màu C-41...',
                              'e.g. B&W Darkroom, C-41 Developing...',
                            ),
                            icon: Icons.category_outlined,
                          ),
                          validator: (v) =>
                              (v != null && v.trim().length > 100)
                                  ? context.tr(
                                      'Tối đa 100 ký tự.',
                                      'Maximum 100 characters.',
                                    )
                                  : null,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _presetWorkshopCategories
                              .map(
                                (preset) => ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    preset,
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  onPressed: () => setState(
                                    () => _workshopCategoryCtrl.text = preset,
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 14),
                        _fieldLabel(
                          context.tr(
                            'Ảnh bìa Workshop (Tùy chọn)',
                            'Workshop Cover Image (Optional)',
                          ),
                        ),
                        if (_coverImageUrl.trim().isNotEmpty) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SafeNetworkImage(
                              url: _coverImageUrl,
                              width: double.infinity,
                              height: 130,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        OutlinedButton.icon(
                          onPressed:
                              _isUploadingCover ? null : _pickAndUploadCover,
                          icon: _isUploadingCover
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 18,
                                ),
                          label: Text(
                            _coverImageUrl.isEmpty
                                ? context.tr('Tải ảnh bìa', 'Upload cover image')
                                : context.tr('Đổi ảnh bìa', 'Change cover image'),
                          ),
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _isSaving ? null : _save,
                            style: FilledButton.styleFrom(
                              backgroundColor: _accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            icon: Icon(
                              _editing
                                  ? Icons.save_outlined
                                  : Icons.check_circle_outline_rounded,
                              size: 20,
                            ),
                            label: Text(
                              _editing
                                  ? context.tr(
                                      'Lưu Thay Đổi Workshop',
                                      'Save Workshop Changes',
                                    )
                                  : context.tr(
                                      'Tạo Lịch Workshop',
                                      'Schedule Workshop',
                                    ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeSelectBox extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _TimeSelectBox({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.borderColor),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.access_time_rounded,
                size: 18,
                color: AppColors.expertPrimary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textSecColor,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: TextStyle(
                        color: context.textColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WorkshopDetailSheet extends StatelessWidget {
  final ExpertWorkshop item;
  final DateTime? rawStartsAt;
  final DateTime? rawEndsAt;
  final int? registeredCount;

  const WorkshopDetailSheet({
    super.key,
    required this.item,
    this.rawStartsAt,
    this.rawEndsAt,
    this.registeredCount,
  });

  static (String, Color) _statusStyle(BuildContext context, String rawStatus) {
    switch (rawStatus.trim().toUpperCase()) {
      case 'COMPLETED':
        return (context.tr('Đã hoàn thành', 'Completed'), Colors.green);
      case 'CANCELLED':
        return (context.tr('Đã hủy', 'Cancelled'), Colors.orange);
      default:
        return (
          context.tr('Sắp diễn ra', 'Upcoming'),
          AppColors.expertPrimary,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final upperStatus = item.category.trim().toUpperCase();
    final isScheduled =
        upperStatus == 'SCHEDULED' ||
        (upperStatus != 'CANCELLED' && upperStatus != 'COMPLETED');
    final nowUtc = DateTime.now().toUtc();
    final canEdit =
        isScheduled &&
        (rawStartsAt == null || rawStartsAt!.toUtc().isAfter(nowUtc));
    final canComplete =
        isScheduled &&
        rawEndsAt != null &&
        !rawEndsAt!.toUtc().isAfter(nowUtc);
    final (statusLabel, statusColor) = _statusStyle(context, upperStatus);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    final safeBottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );

    final capacityText = item.capacity > 0
        ? (registeredCount != null
              ? context.tr(
                  '$registeredCount/${item.capacity} học viên đã đăng ký',
                  '$registeredCount/${item.capacity} attendees registered',
                )
              : context.tr(
                  'Tối đa ${item.capacity} học viên',
                  'Up to ${item.capacity} attendees',
                ))
        : (registeredCount != null
              ? context.tr(
                  '$registeredCount học viên đã đăng ký',
                  '$registeredCount attendees registered',
                )
              : context.tr(
                  'Không giới hạn số lượng',
                  'Unlimited capacity',
                ));

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(22, 14, 22, 24 + safeBottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.textSecColor.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                item.title,
                style: TextStyle(
                  color: context.textColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 16),
              _line(
                context,
                Icons.calendar_month_rounded,
                '${item.date.day.toString().padLeft(2, '0')}/${item.date.month.toString().padLeft(2, '0')}/${item.date.year}',
              ),
              _line(
                context,
                Icons.access_time_rounded,
                '${item.startTime} – ${item.endTime}',
              ),
              _line(context, Icons.location_on_outlined, item.location),
              if (item.spaceName != null &&
                  item.spaceName!.trim().isNotEmpty)
                _line(
                  context,
                  Icons.storefront_outlined,
                  context.tr(
                    'Không gian liên kết: ${item.spaceName}',
                    'Linked space: ${item.spaceName}',
                  ),
                ),
              _line(
                context,
                Icons.payments_outlined,
                item.price <= 0
                    ? context.tr('Miễn phí tham dự', 'Free admission')
                    : '${item.price.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ',
              ),
              _line(context, Icons.groups_2_outlined, capacityText),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.bgColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.borderColor),
                ),
                child: Text(
                  item.description,
                  style: TextStyle(
                    color: context.textSecColor,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context, 'registrations'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.expertPrimary,
                    side: BorderSide(
                      color: AppColors.expertPrimary.withValues(alpha: 0.5),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.people_outline_rounded, size: 19),
                  label: Text(
                    context.tr(
                      'Xem danh sách người đăng ký',
                      'View registered attendees',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (isScheduled) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.pop(context, 'delete'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: const BorderSide(color: Colors.redAccent),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: Text(
                          context.tr('Hủy lịch', 'Cancel'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    if (canEdit) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () => Navigator.pop(context, 'edit'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.expertPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(
                            context.tr('Chỉnh sửa', 'Edit'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ] else if (canComplete) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () => Navigator.pop(context, 'complete'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.green,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                          label: Text(
                            context.tr('Hoàn thành', 'Complete'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(BuildContext c, IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.expertPrimary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: c.textColor,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
}
