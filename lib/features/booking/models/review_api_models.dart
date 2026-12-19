import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/utils/timezone_utils.dart';

class SpaceReviewResponseDTO {
  final String reviewId;
  final String bookingId;
  final String customerUserId;
  final String customerName;
  final String? providerUserId;
  final String spaceType; // 'STUDIO' or 'DARKROOM'
  final String spaceId;
  final String? spaceName;
  final int rating;
  final String? comment;
  final DateTime createdAt;
  final String? providerReply;
  final DateTime? providerRepliedAt;

  const SpaceReviewResponseDTO({
    required this.reviewId,
    required this.bookingId,
    required this.customerUserId,
    required this.customerName,
    this.providerUserId,
    required this.spaceType,
    required this.spaceId,
    this.spaceName,
    required this.rating,
    this.comment,
    required this.createdAt,
    this.providerReply,
    this.providerRepliedAt,
  });

  bool get hasProviderReply =>
      providerReply != null && providerReply!.trim().isNotEmpty;

  factory SpaceReviewResponseDTO.fromJson(Map<String, dynamic> json) {
    return SpaceReviewResponseDTO(
      reviewId: json['reviewId']?.toString() ?? '',
      bookingId: json['bookingId']?.toString() ?? '',
      customerUserId: json['customerUserId']?.toString() ?? '',
      customerName:
          json['customerName']?.toString() ??
          appTr('Nhiếp ảnh gia', 'Photographer'),
      providerUserId: json['providerUserId']?.toString(),
      spaceType: json['spaceType']?.toString() ?? 'STUDIO',
      spaceId: json['spaceId']?.toString() ?? '',
      spaceName: json['spaceName']?.toString(),
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      comment: json['comment']?.toString(),
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
              DateTime.now().toUtc(),
      providerReply: json['providerReply']?.toString(),
      providerRepliedAt: TimezoneUtils.parseUtcIsoDate(
        json['providerRepliedAt']?.toString(),
      ),
    );
  }

  static String formatTimeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime.toLocal());
    if (diff.inMinutes < 1) return appTr('Vừa xong', 'Just now');
    if (diff.inMinutes < 60) {
      return appTr('${diff.inMinutes} phút trước', '${diff.inMinutes}m ago');
    }
    if (diff.inHours < 24) {
      return appTr('${diff.inHours} giờ trước', '${diff.inHours}h ago');
    }
    if (diff.inDays < 30) {
      return appTr('${diff.inDays} ngày trước', '${diff.inDays}d ago');
    }
    final local = TimezoneUtils.vietnamTime(dateTime);
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }
}

class SpaceReviewPageResponseDTO {
  final String spaceType;
  final String spaceId;
  final double averageRating;
  final int totalReviews;
  final int page;
  final int pageSize;
  final int totalPages;
  final List<SpaceReviewResponseDTO> items;

  const SpaceReviewPageResponseDTO({
    required this.spaceType,
    required this.spaceId,
    required this.averageRating,
    required this.totalReviews,
    required this.page,
    required this.pageSize,
    required this.totalPages,
    this.items = const [],
  });

  factory SpaceReviewPageResponseDTO.fromJson(Map<String, dynamic> json) {
    return SpaceReviewPageResponseDTO(
      spaceType: json['spaceType']?.toString() ?? 'STUDIO',
      spaceId: json['spaceId']?.toString() ?? '',
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0.0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 20,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
      items: (json['items'] as List<dynamic>?)
              ?.map((e) =>
                  SpaceReviewResponseDTO.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class SpaceReviewWriteRequestDTO {
  final String spaceType; // 'STUDIO' or 'DARKROOM'
  final String spaceId;
  final int rating; // 1 to 5
  final String? comment;

  const SpaceReviewWriteRequestDTO({
    required this.spaceType,
    required this.spaceId,
    required this.rating,
    this.comment,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'spaceType': spaceType.trim().toUpperCase(),
      'spaceId': spaceId.trim(),
      'rating': rating,
    };
    if (comment != null && comment!.trim().isNotEmpty) {
      map['comment'] = comment!.trim();
    }
    return map;
  }
}

class PhotographerReviewUpdateRequestDTO {
  final int rating; // 1 to 5
  final String? comment;

  const PhotographerReviewUpdateRequestDTO({
    required this.rating,
    this.comment,
  });

  Map<String, dynamic> toJson() => {
        'rating': rating,
        'comment': (comment != null && comment!.trim().isNotEmpty)
            ? comment!.trim()
            : null,
      };
}

class ExpertEquipmentReviewResponseDTO {
  final String reviewId;
  final String equipmentUnitId;
  final String equipmentId;
  final String equipmentName;
  final String reviewerUserId;
  final String reviewerName;
  final String reviewerRole;
  final int rating;
  final String comment;
  final bool isExpertReview;
  final DateTime createdAt;

  const ExpertEquipmentReviewResponseDTO({
    required this.reviewId,
    required this.equipmentUnitId,
    required this.equipmentId,
    required this.equipmentName,
    required this.reviewerUserId,
    required this.reviewerName,
    this.reviewerRole = 'EXPERT',
    required this.rating,
    required this.comment,
    this.isExpertReview = true,
    required this.createdAt,
  });

  factory ExpertEquipmentReviewResponseDTO.fromJson(Map<String, dynamic> json) {
    return ExpertEquipmentReviewResponseDTO(
      reviewId: json['reviewId']?.toString() ?? '',
      equipmentUnitId: json['equipmentUnitId']?.toString() ?? '',
      equipmentId: json['equipmentId']?.toString() ?? '',
      equipmentName: json['equipmentName']?.toString() ?? '',
      reviewerUserId: json['reviewerUserId']?.toString() ?? '',
      reviewerName: json['reviewerName']?.toString() ??
          appTr('Chuyên gia Film', 'Film Expert'),
      reviewerRole: json['reviewerRole']?.toString() ?? 'EXPERT',
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      comment: json['comment']?.toString() ?? '',
      isExpertReview: json['isExpertReview'] != false,
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
              DateTime.now().toUtc(),
    );
  }
}

class EquipmentUnitReviewPageResponseDTO {
  final String equipmentUnitId;
  final String equipmentId;
  final String equipmentName;
  final double averageRating;
  final int totalReviews;
  final int page;
  final int pageSize;
  final int totalPages;
  final List<ExpertEquipmentReviewResponseDTO> items;

  const EquipmentUnitReviewPageResponseDTO({
    required this.equipmentUnitId,
    required this.equipmentId,
    required this.equipmentName,
    required this.averageRating,
    required this.totalReviews,
    required this.page,
    required this.pageSize,
    required this.totalPages,
    this.items = const [],
  });

  factory EquipmentUnitReviewPageResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return EquipmentUnitReviewPageResponseDTO(
      equipmentUnitId: json['equipmentUnitId']?.toString() ?? '',
      equipmentId: json['equipmentId']?.toString() ?? '',
      equipmentName: json['equipmentName']?.toString() ?? '',
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0.0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 20,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
      items: (json['items'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(ExpertEquipmentReviewResponseDTO.fromJson)
              .toList() ??
          const [],
    );
  }
}

class ExpertEquipmentReviewWriteRequestDTO {
  final String equipmentUnitId;
  final int rating;
  final String comment;

  const ExpertEquipmentReviewWriteRequestDTO({
    required this.equipmentUnitId,
    required this.rating,
    required this.comment,
  });

  Map<String, dynamic> toJson() => {
        'equipmentUnitId': equipmentUnitId.trim(),
        'rating': rating,
        'comment': comment.trim(),
      };
}

class ExpertEquipmentReviewUpdateRequestDTO {
  final int rating;
  final String comment;

  const ExpertEquipmentReviewUpdateRequestDTO({
    required this.rating,
    required this.comment,
  });

  Map<String, dynamic> toJson() => {
        'rating': rating,
        'comment': comment.trim(),
      };
}
