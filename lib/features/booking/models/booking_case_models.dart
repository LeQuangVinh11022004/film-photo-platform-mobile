import 'package:flutter/material.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/utils/timezone_utils.dart';

class DamageReportCreateRequestDTO {
  final String scheduleId;
  final String severity; // MINOR | MODERATE | MAJOR | CRITICAL
  final String description;
  final String? conditionBefore;
  final String? conditionAfter;
  final String? evidenceUrl;
  final double? repairEstimate;

  const DamageReportCreateRequestDTO({
    required this.scheduleId,
    this.severity = 'MINOR',
    required this.description,
    this.conditionBefore,
    this.conditionAfter,
    this.evidenceUrl,
    this.repairEstimate,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'scheduleId': scheduleId.trim(),
      'severity': severity.trim().toUpperCase(),
      'description': description.trim(),
    };
    if (conditionBefore != null && conditionBefore!.trim().isNotEmpty) {
      map['conditionBefore'] = conditionBefore!.trim();
    }
    if (conditionAfter != null && conditionAfter!.trim().isNotEmpty) {
      map['conditionAfter'] = conditionAfter!.trim();
    }
    if (evidenceUrl != null && evidenceUrl!.trim().isNotEmpty) {
      map['evidenceUrl'] = evidenceUrl!.trim();
    }
    if (repairEstimate != null && repairEstimate! >= 0) {
      map['repairEstimate'] = repairEstimate;
    }
    return map;
  }
}

class DamageReportResponseDTO {
  final String damageReportId;
  final String orderId;
  final String orderDetailId;
  final String scheduleId;
  final String reportedByUserId;
  final String severity;
  final String description;
  final String? conditionBefore;
  final String? conditionAfter;
  final String? evidenceUrl;
  final String status;
  final double? repairEstimate;
  final double? finalCost;
  final String? resolutionNote;
  final DateTime reportedAt;
  final DateTime? resolvedAt;

  const DamageReportResponseDTO({
    required this.damageReportId,
    required this.orderId,
    required this.orderDetailId,
    required this.scheduleId,
    required this.reportedByUserId,
    required this.severity,
    required this.description,
    this.conditionBefore,
    this.conditionAfter,
    this.evidenceUrl,
    required this.status,
    this.repairEstimate,
    this.finalCost,
    this.resolutionNote,
    required this.reportedAt,
    this.resolvedAt,
  });

  factory DamageReportResponseDTO.fromJson(Map<String, dynamic> json) {
    return DamageReportResponseDTO(
      damageReportId: json['damageReportId']?.toString() ?? '',
      orderId: json['orderId']?.toString() ?? '',
      orderDetailId: json['orderDetailId']?.toString() ?? '',
      scheduleId: json['scheduleId']?.toString() ?? '',
      reportedByUserId: json['reportedByUserId']?.toString() ?? '',
      severity: json['severity']?.toString() ?? 'MINOR',
      description: json['description']?.toString() ?? '',
      conditionBefore: json['conditionBefore']?.toString(),
      conditionAfter: json['conditionAfter']?.toString(),
      evidenceUrl: json['evidenceUrl']?.toString(),
      status: json['status']?.toString() ?? 'OPEN',
      repairEstimate: (json['repairEstimate'] as num?)?.toDouble(),
      finalCost: (json['finalCost'] as num?)?.toDouble(),
      resolutionNote: json['resolutionNote']?.toString(),
      reportedAt: TimezoneUtils.parseUtcIsoDate(json['reportedAt']?.toString()) ??
          DateTime.now().toUtc(),
      resolvedAt: TimezoneUtils.parseUtcIsoDate(json['resolvedAt']?.toString()),
    );
  }
}

class DisputeCreateRequestDTO {
  final String? orderId;
  final String? shareRequestId;
  final String category;
  final String subject;
  final String description;

  const DisputeCreateRequestDTO({
    this.orderId,
    this.shareRequestId,
    this.category = 'BOOKING',
    required this.subject,
    required this.description,
  });

  Map<String, dynamic> toJson() => {
        if (orderId != null && orderId!.trim().isNotEmpty)
          'orderId': orderId!.trim(),
        if (shareRequestId != null && shareRequestId!.trim().isNotEmpty)
          'shareRequestId': shareRequestId!.trim(),
        'category': category.trim().toUpperCase(),
        'subject': subject.trim(),
        'description': description.trim(),
      };
}

class DisputeResponseDTO {
  final String disputeId;
  final String? orderId;
  final String? shareRequestId;
  final String openedByUserId;
  final String? againstUserId;
  final String? assignedAdminUserId;
  final String category;
  final String subject;
  final String description;
  final String status;
  final String? resolutionNote;
  final DateTime openedAt;
  final DateTime? resolvedAt;

  const DisputeResponseDTO({
    required this.disputeId,
    this.orderId,
    this.shareRequestId,
    required this.openedByUserId,
    this.againstUserId,
    this.assignedAdminUserId,
    required this.category,
    required this.subject,
    required this.description,
    required this.status,
    this.resolutionNote,
    required this.openedAt,
    this.resolvedAt,
  });

  factory DisputeResponseDTO.fromJson(Map<String, dynamic> json) {
    return DisputeResponseDTO(
      disputeId: json['disputeId']?.toString() ?? '',
      orderId: json['orderId']?.toString(),
      shareRequestId: json['shareRequestId']?.toString(),
      openedByUserId: json['openedByUserId']?.toString() ?? '',
      againstUserId: json['againstUserId']?.toString(),
      assignedAdminUserId: json['assignedAdminUserId']?.toString(),
      category: json['category']?.toString() ?? 'OTHER',
      subject: json['subject']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? 'OPEN',
      resolutionNote: json['resolutionNote']?.toString(),
      openedAt: TimezoneUtils.parseUtcIsoDate(json['openedAt']?.toString()) ??
          DateTime.now().toUtc(),
      resolvedAt: TimezoneUtils.parseUtcIsoDate(json['resolvedAt']?.toString()),
    );
  }
}

class BookingCaseFormatters {
  static const List<String> damageSeverities = [
    'MINOR',
    'MODERATE',
    'MAJOR',
    'CRITICAL',
  ];

  static const List<String> disputeCategories = [
    'BOOKING',
    'PAYMENT',
    'SERVICE_QUALITY',
    'EQUIPMENT',
    'DAMAGE',
    'REFUND',
    'OTHER',
  ];

  static String severityLabel(String raw) {
    switch (raw.trim().toUpperCase()) {
      case 'MINOR':
        return appTr('Nhẹ', 'Minor');
      case 'MODERATE':
        return appTr('Trung bình', 'Moderate');
      case 'MAJOR':
        return appTr('Nghiêm trọng', 'Major');
      case 'CRITICAL':
        return appTr('Rất nghiêm trọng', 'Critical');
      default:
        return raw;
    }
  }

  static Color severityColor(String raw) {
    switch (raw.trim().toUpperCase()) {
      case 'MINOR':
        return Colors.blueGrey;
      case 'MODERATE':
        return Colors.orange;
      case 'MAJOR':
        return Colors.deepOrange;
      case 'CRITICAL':
        return Colors.redAccent;
      default:
        return Colors.blueGrey;
    }
  }

  static String disputeCategoryLabel(String raw) {
    switch (raw.trim().toUpperCase()) {
      case 'PAYMENT':
        return appTr('Thanh toán', 'Payment');
      case 'BOOKING':
        return appTr('Đặt lịch', 'Booking');
      case 'SERVICE_QUALITY':
        return appTr('Chất lượng dịch vụ', 'Service quality');
      case 'EQUIPMENT':
        return appTr('Thiết bị', 'Equipment');
      case 'DAMAGE':
        return appTr('Bồi thường hư hỏng', 'Damage claim');
      case 'REFUND':
        return appTr('Hoàn tiền / Đặt cọc', 'Refund / Deposit');
      case 'EQUIPMENT_SHARING':
        return appTr('Chia sẻ thiết bị', 'Equipment sharing');
      case 'OTHER':
        return appTr('Khác', 'Other');
      default:
        return raw;
    }
  }

  static (String label, Color color) caseStatusStyle(String raw) {
    switch (raw.trim().toUpperCase()) {
      case 'OPEN':
        return (appTr('Mới gửi', 'Open'), Colors.orange);
      case 'UNDER_REVIEW':
        return (appTr('Đang xem xét', 'Under review'), Colors.blue);
      case 'WAITING_FOR_PARTY':
        return (appTr('Chờ phản hồi', 'Waiting for party'), Colors.purple);
      case 'RESOLVED':
        return (appTr('Đã giải quyết', 'Resolved'), Colors.green);
      case 'REJECTED':
        return (appTr('Từ chối', 'Rejected'), Colors.redAccent);
      case 'CLOSED':
        return (appTr('Đã đóng', 'Closed'), Colors.grey);
      default:
        return (raw, Colors.blueGrey);
    }
  }
}
