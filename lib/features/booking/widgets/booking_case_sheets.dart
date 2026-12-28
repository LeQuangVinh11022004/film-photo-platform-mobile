import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../../core/widgets/device_image_picker.dart';
import '../../community/services/community_post_api_service.dart';
import '../models/booking_api_models.dart';
import '../models/booking_case_models.dart';
import '../services/booking_case_api_service.dart';
import 'schedule_formatters.dart';

/// Kiểm tra đơn đặt có đủ điều kiện gửi Báo cáo hư hỏng (`IN_PROGRESS` hoặc `COMPLETED` và có `scheduleId`).
bool canReportBookingDamage(BookingResponseDTO booking) {
  final status = booking.status.trim().toUpperCase();
  if (status != 'IN_PROGRESS' && status != 'COMPLETED') return false;
  return booking.segments.any((s) => s.scheduleId.trim().isNotEmpty);
}

Future<DisputeResponseDTO?> showOpenDisputeSheet({
  required BuildContext context,
  BookingResponseDTO? preselectedBooking,
  List<BookingResponseDTO> availableBookings = const [],
  BookingCaseApiService? caseApiService,
}) {
  return showModalBottomSheet<DisputeResponseDTO>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _OpenDisputeSheet(
      preselectedBooking: preselectedBooking,
      availableBookings: availableBookings,
      caseApiService: caseApiService ?? BookingCaseApiService(),
    ),
  );
}

class _OpenDisputeSheet extends StatefulWidget {
  final BookingResponseDTO? preselectedBooking;
  final List<BookingResponseDTO> availableBookings;
  final BookingCaseApiService caseApiService;

  const _OpenDisputeSheet({
    this.preselectedBooking,
    required this.availableBookings,
    required this.caseApiService,
  });

  @override
  State<_OpenDisputeSheet> createState() => _OpenDisputeSheetState();
}

class _OpenDisputeSheetState extends State<_OpenDisputeSheet> {
  final TextEditingController _subjectCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  String _selectedCategory = 'BOOKING';
  String? _selectedOrderId;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedOrderId = widget.preselectedBooking?.bookingId ??
        (widget.availableBookings.isNotEmpty
            ? widget.availableBookings.first.bookingId
            : null);
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  String _shortBookingLabel(BookingResponseDTO b) {
    final shortId = b.bookingId.length > 8
        ? b.bookingId.substring(0, 8).toUpperCase()
        : b.bookingId.toUpperCase();
    return '#$shortId • ${b.spaceName} (${ScheduleHelpers.formatBookingDateDisplay(b)})';
  }

  Future<void> _submit() async {
    final orderId = _selectedOrderId?.trim() ?? '';
    final subject = _subjectCtrl.text.trim();
    final description = _descCtrl.text.trim();

    if (orderId.isEmpty) {
      setState(() {
        _errorText = context.tr(
          'Vui lòng chọn đơn đặt chỗ cần khiếu nại.',
          'Please select a booking to open a dispute.',
        );
      });
      return;
    }
    if (subject.isEmpty || description.isEmpty) {
      setState(() {
        _errorText = context.tr(
          'Vui lòng nhập đầy đủ tiêu đề và nội dung chi tiết khiếu nại.',
          'Please enter both a subject and detailed description.',
        );
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    final res = await widget.caseApiService.createDispute(
      DisputeCreateRequestDTO(
        orderId: orderId,
        category: _selectedCategory,
        subject: subject,
        description: description,
      ),
    );

    if (!mounted) return;
    if (res['success'] == true && res['dispute'] is DisputeResponseDTO) {
      Navigator.pop(context, res['dispute'] as DisputeResponseDTO);
      return;
    }
    setState(() {
      _isSubmitting = false;
      _errorText = res['message']?.toString() ??
          context.tr(
            'Không thể gửi khiếu nại. Vui lòng thử lại.',
            'Unable to submit dispute. Please try again.',
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.paddingOf(context).bottom,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr('Gửi Khiếu Nại / Tranh Chấp', 'Open Booking Dispute'),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Ban quản trị sẽ tiếp nhận và đối soát công bằng giữa Photographer và Chủ không gian.',
              'Platform administrators will review and mediate fairly between Photographer and Host.',
            ),
            style: TextStyle(fontSize: 13, color: context.textSecColor),
          ),
          const SizedBox(height: 18),
          if (_errorText != null) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _errorText!,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (widget.preselectedBooking != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.inputColor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _shortBookingLabel(widget.preselectedBooking!),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: context.textColor,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ] else if (widget.availableBookings.isNotEmpty) ...[
            Text(
              context.tr('Đơn đặt chỗ liên quan', 'Related booking'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
                color: context.textColor,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedOrderId,
              isExpanded: true,
              dropdownColor: context.cardColor,
              decoration: InputDecoration(
                filled: true,
                fillColor: context.inputColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
              items: widget.availableBookings
                  .map(
                    (b) => DropdownMenuItem<String>(
                      value: b.bookingId,
                      child: Text(
                        _shortBookingLabel(b),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (val) => setState(() => _selectedOrderId = val),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            context.tr('Danh mục khiếu nại', 'Dispute category'),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: BookingCaseFormatters.disputeCategories.map((cat) {
              final selected = _selectedCategory == cat;
              return ChoiceChip(
                label: Text(BookingCaseFormatters.disputeCategoryLabel(cat)),
                selected: selected,
                selectedColor: AppColors.primary,
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : context.textColor,
                ),
                onSelected: (_) => setState(() => _selectedCategory = cat),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _subjectCtrl,
            maxLength: 255,
            decoration: InputDecoration(
              labelText: context.tr('Tiêu đề khiếu nại *', 'Subject *'),
              hintText: context.tr(
                'VD: Máy phóng ảnh Beseler bị kẹt khay giữ film 120...',
                'e.g. Enlarger negative carrier was jammed prior to check-in...',
              ),
              filled: true,
              fillColor: context.inputColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            maxLines: 4,
            maxLength: 4000,
            decoration: InputDecoration(
              labelText: context.tr(
                'Mô tả chi tiết sự việc *',
                'Detailed description *',
              ),
              hintText: context.tr(
                'Mô tả rõ thời điểm phát hiện, tình trạng thực tế và yêu cầu giải quyết...',
                'Describe when the issue occurred, actual condition, and requested resolution...',
              ),
              filled: true,
              fillColor: context.inputColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSubmitting ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.gavel_rounded, size: 19),
              label: Text(
                context.tr('Gửi Khiếu Nại', 'Submit Dispute'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<DamageReportResponseDTO?> showReportDamageSheet({
  required BuildContext context,
  BookingResponseDTO? preselectedBooking,
  List<BookingResponseDTO> eligibleBookings = const [],
  BookingCaseApiService? caseApiService,
}) {
  return showModalBottomSheet<DamageReportResponseDTO>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ReportDamageSheet(
      preselectedBooking: preselectedBooking,
      eligibleBookings: eligibleBookings,
      caseApiService: caseApiService ?? BookingCaseApiService(),
    ),
  );
}

class _ReportDamageSheet extends StatefulWidget {
  final BookingResponseDTO? preselectedBooking;
  final List<BookingResponseDTO> eligibleBookings;
  final BookingCaseApiService caseApiService;

  const _ReportDamageSheet({
    this.preselectedBooking,
    required this.eligibleBookings,
    required this.caseApiService,
  });

  @override
  State<_ReportDamageSheet> createState() => _ReportDamageSheetState();
}

class _ReportDamageSheetState extends State<_ReportDamageSheet> {
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _beforeCtrl = TextEditingController();
  final TextEditingController _afterCtrl = TextEditingController();
  final TextEditingController _estimateCtrl = TextEditingController();
  final TextEditingController _evidenceUrlCtrl = TextEditingController();

  BookingResponseDTO? _selectedBooking;
  String? _selectedScheduleId;
  String _severity = 'MINOR';
  bool _isUploadingImage = false;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedBooking = widget.preselectedBooking ??
        (widget.eligibleBookings.isNotEmpty
            ? widget.eligibleBookings.first
            : null);
    _syncDefaultSchedule();
  }

  void _syncDefaultSchedule() {
    final segments = _selectedBooking?.segments
            .where((s) => s.scheduleId.trim().isNotEmpty)
            .toList() ??
        const [];
    _selectedScheduleId =
        segments.isNotEmpty ? segments.first.scheduleId : null;
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _beforeCtrl.dispose();
    _afterCtrl.dispose();
    _estimateCtrl.dispose();
    _evidenceUrlCtrl.dispose();
    super.dispose();
  }

  String _segmentLabel(BookingSegmentResponseDTO s) {
    if (s.startAt != null && s.endAt != null) {
      final st = TimezoneUtils.vietnamTime(s.startAt!);
      final en = TimezoneUtils.vietnamTime(s.endAt!);
      String p2(int n) => n.toString().padLeft(2, '0');
      return '${s.resourceName} (${p2(st.day)}/${p2(st.month)} ${p2(st.hour)}:${p2(st.minute)}-${p2(en.hour)}:${p2(en.minute)})';
    }
    return '${s.resourceName} (${s.resourceType})';
  }

  Future<void> _pickAndUploadEvidence() async {
    final pickedPath = await DeviceImagePicker.pickImageFromDevice(
      context,
      title: context.tr('Chọn Ảnh Minh Chứng Hư Hỏng', 'Select Damage Evidence'),
    );
    if (!mounted || pickedPath == null || pickedPath.isEmpty) return;
    final localPath =
        SafeNetworkImage.extractLocalFilePath(pickedPath) ?? pickedPath;
    if (localPath.isEmpty) return;

    setState(() {
      _isUploadingImage = true;
      _errorText = null;
    });

    final upload =
        await CommunityPostApiService().uploadPostImage(XFile(localPath));
    if (!mounted) return;
    if (upload['success'] == true && upload['imageUrl'] != null) {
      setState(() {
        _isUploadingImage = false;
        _evidenceUrlCtrl.text = upload['imageUrl'].toString().trim();
      });
    } else {
      setState(() {
        _isUploadingImage = false;
        _errorText = upload['message']?.toString() ??
            context.tr(
              'Không thể tải ảnh minh chứng lên máy chủ.',
              'Unable to upload evidence image.',
            );
      });
    }
  }

  Future<void> _submit() async {
    final scheduleId = _selectedScheduleId?.trim() ?? '';
    final desc = _descCtrl.text.trim();
    if (scheduleId.isEmpty) {
      setState(() {
        _errorText = context.tr(
          'Chỉ có thể gửi báo cáo hư hỏng cho phiên thuê đang diễn ra hoặc đã hoàn tất có lịch phân bổ hợp lệ.',
          'Damage reports can only be submitted for active or completed sessions with a valid schedule.',
        );
      });
      return;
    }
    if (desc.isEmpty) {
      setState(() {
        _errorText = context.tr(
          'Vui lòng nhập mô tả chi tiết tình trạng hư hỏng.',
          'Please enter a detailed damage description.',
        );
      });
      return;
    }

    double? estimate;
    final rawEstimate =
        _estimateCtrl.text.trim().replaceAll('.', '').replaceAll(',', '');
    if (rawEstimate.isNotEmpty) {
      estimate = double.tryParse(rawEstimate);
      if (estimate == null || estimate < 0) {
        setState(() {
          _errorText = context.tr(
            'Chi phí sửa chữa dự kiến không hợp lệ.',
            'Invalid estimated repair cost.',
          );
        });
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    final res = await widget.caseApiService.createDamageReport(
      DamageReportCreateRequestDTO(
        scheduleId: scheduleId,
        severity: _severity,
        description: desc,
        conditionBefore: _beforeCtrl.text.trim(),
        conditionAfter: _afterCtrl.text.trim(),
        evidenceUrl: _evidenceUrlCtrl.text.trim(),
        repairEstimate: estimate,
      ),
    );

    if (!mounted) return;
    if (res['success'] == true && res['report'] is DamageReportResponseDTO) {
      Navigator.pop(context, res['report'] as DamageReportResponseDTO);
      return;
    }
    setState(() {
      _isSubmitting = false;
      _errorText = res['message']?.toString() ??
          context.tr(
            'Không thể gửi báo cáo hư hỏng.',
            'Unable to submit damage report.',
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.paddingOf(context).bottom,
    );
    final segments = _selectedBooking?.segments
            .where((s) => s.scheduleId.trim().isNotEmpty)
            .toList() ??
        const [];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr('Báo Cáo Hư Hỏng Thiết Bị / Phòng', 'Report Damage'),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Ghi nhận sự cố thiết bị hoặc không gian trong phiên đang thuê (IN_PROGRESS) hoặc vừa hoàn tất (COMPLETED).',
              'Record equipment or space damage for an active (IN_PROGRESS) or completed (COMPLETED) session.',
            ),
            style: TextStyle(fontSize: 13, color: context.textSecColor),
          ),
          const SizedBox(height: 16),
          if (_errorText != null) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _errorText!,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (widget.preselectedBooking == null &&
              widget.eligibleBookings.isNotEmpty) ...[
            Text(
              context.tr('Chọn đơn đặt chỗ', 'Select booking'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
                color: context.textColor,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedBooking?.bookingId,
              isExpanded: true,
              dropdownColor: context.cardColor,
              decoration: InputDecoration(
                filled: true,
                fillColor: context.inputColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
              items: widget.eligibleBookings.map((b) {
                final shortId = b.bookingId.length > 8
                    ? b.bookingId.substring(0, 8).toUpperCase()
                    : b.bookingId.toUpperCase();
                return DropdownMenuItem<String>(
                  value: b.bookingId,
                  child: Text(
                    '#$shortId • ${b.spaceName}',
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (val) {
                final found = widget.eligibleBookings
                    .where((b) => b.bookingId == val)
                    .firstOrNull;
                setState(() {
                  _selectedBooking = found;
                  _syncDefaultSchedule();
                });
              },
            ),
            const SizedBox(height: 14),
          ],
          if (segments.isNotEmpty) ...[
            Text(
              context.tr(
                'Hạng mục / Lịch phân bổ bị ảnh hưởng',
                'Affected schedule item',
              ),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
                color: context.textColor,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedScheduleId,
              isExpanded: true,
              dropdownColor: context.cardColor,
              decoration: InputDecoration(
                filled: true,
                fillColor: context.inputColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
              items: segments
                  .map(
                    (s) => DropdownMenuItem<String>(
                      value: s.scheduleId,
                      child: Text(
                        _segmentLabel(s),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (val) => setState(() => _selectedScheduleId = val),
            ),
            const SizedBox(height: 14),
          ],
          Text(
            context.tr('Mức độ nghiêm trọng', 'Severity'),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: BookingCaseFormatters.damageSeverities.map((sev) {
              final selected = _severity == sev;
              final sevColor = BookingCaseFormatters.severityColor(sev);
              return ChoiceChip(
                label: Text(BookingCaseFormatters.severityLabel(sev)),
                selected: selected,
                selectedColor: sevColor,
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : context.textColor,
                ),
                onSelected: (_) => setState(() => _severity = sev),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _descCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: context.tr(
                'Mô tả chi tiết hư hỏng *',
                'Damage description *',
              ),
              hintText: context.tr(
                'VD: Bóng đèn safelight đỏ nhấp nháy, kính khay phóng xước nhẹ góc trái...',
                'e.g. Red safelight flickering, minor scratch on carrier glass...',
              ),
              filled: true,
              fillColor: context.inputColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _beforeCtrl,
            decoration: InputDecoration(
              labelText: context.tr(
                'Tình trạng trước buổi thuê (tùy chọn)',
                'Condition before session (optional)',
              ),
              filled: true,
              fillColor: context.inputColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _afterCtrl,
            decoration: InputDecoration(
              labelText: context.tr(
                'Tình trạng sau buổi thuê (tùy chọn)',
                'Condition after session (optional)',
              ),
              filled: true,
              fillColor: context.inputColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _estimateCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: context.tr(
                'Ước tính chi phí sửa chữa VNĐ (tùy chọn)',
                'Estimated repair cost VND (optional)',
              ),
              filled: true,
              fillColor: context.inputColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _evidenceUrlCtrl,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'URL ảnh minh chứng (tùy chọn)',
                      'Evidence image URL (optional)',
                    ),
                    filled: true,
                    fillColor: context.inputColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                onPressed: _isUploadingImage ? null : _pickAndUploadEvidence,
                tooltip: context.tr('Tải ảnh lên', 'Upload image'),
                icon: _isUploadingImage
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_a_photo_outlined),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed:
                  (_isSubmitting || _isUploadingImage) ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.report_problem_outlined, size: 19),
              label: Text(
                context.tr('Gửi Báo Cáo Hư Hỏng', 'Submit Damage Report'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
