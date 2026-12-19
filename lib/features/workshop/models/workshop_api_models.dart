import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/utils/timezone_utils.dart';

class WorkshopResponseDTO {
  final String workshopId;
  final String expertUserId;
  final String expertName;
  final String expertAvatarUrl;
  final String title;
  final String description;
  final String? category;
  final String coverImageUrl;
  final double price;
  final DateTime startsAt;
  final DateTime endsAt;
  final String location;
  final String? spaceId;
  final String? spaceName;
  final String? spaceType;
  final int? capacity;
  final int registeredCount;
  final int? remainingSpots;
  final String status; // SCHEDULED, CANCELLED, COMPLETED
  final String? myRegistrationStatus; // REGISTERED, CANCELLED, or null
  final DateTime createdAt;
  final DateTime? updatedAt;

  const WorkshopResponseDTO({
    required this.workshopId,
    required this.expertUserId,
    required this.expertName,
    this.expertAvatarUrl = '',
    required this.title,
    required this.description,
    this.category,
    this.coverImageUrl = '',
    this.price = 0.0,
    required this.startsAt,
    required this.endsAt,
    required this.location,
    this.spaceId,
    this.spaceName,
    this.spaceType,
    this.capacity,
    this.registeredCount = 0,
    this.remainingSpots,
    required this.status,
    this.myRegistrationStatus,
    required this.createdAt,
    this.updatedAt,
  });

  bool get isRegistered =>
      myRegistrationStatus?.toUpperCase() == 'REGISTERED';

  factory WorkshopResponseDTO.fromJson(Map<String, dynamic> json) {
    return WorkshopResponseDTO(
      workshopId: json['workshopId']?.toString() ?? '',
      expertUserId: json['expertUserId']?.toString() ?? '',
      expertName: json['expertName']?.toString() ??
          appTr('Chuyên gia Film', 'Film Expert'),
      expertAvatarUrl: json['expertAvatarUrl']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString(),
      coverImageUrl: json['coverImageUrl']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      startsAt:
          TimezoneUtils.parseUtcIsoDate(json['startsAt']?.toString()) ??
              DateTime.now().toUtc(),
      endsAt: TimezoneUtils.parseUtcIsoDate(json['endsAt']?.toString()) ??
          DateTime.now().toUtc(),
      location: json['location']?.toString() ?? '',
      spaceId: json['spaceId']?.toString(),
      spaceName: json['spaceName']?.toString(),
      spaceType: json['spaceType']?.toString(),
      capacity: (json['capacity'] as num?)?.toInt(),
      registeredCount: (json['registeredCount'] as num?)?.toInt() ?? 0,
      remainingSpots: (json['remainingSpots'] as num?)?.toInt(),
      status: json['status']?.toString() ?? 'SCHEDULED',
      myRegistrationStatus: json['myRegistrationStatus']?.toString(),
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
              DateTime.now().toUtc(),
      updatedAt: TimezoneUtils.parseUtcIsoDate(json['updatedAt']?.toString()),
    );
  }
}

class WorkshopWriteRequestDTO {
  final String title;
  final String description;
  final String? category;
  final String? coverImageUrl;
  final double price;
  final DateTime startsAt;
  final DateTime endsAt;
  final String location;
  final String? spaceId;
  final int? capacity;

  const WorkshopWriteRequestDTO({
    required this.title,
    required this.description,
    this.category,
    this.coverImageUrl,
    this.price = 0.0,
    required this.startsAt,
    required this.endsAt,
    required this.location,
    this.spaceId,
    this.capacity,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'title': title.trim(),
      'description': description.trim(),
      'startsAt': startsAt.toUtc().toIso8601String(),
      'endsAt': endsAt.toUtc().toIso8601String(),
      'location': location.trim(),
      'price': price < 0 ? 0.0 : price,
    };
    if (category != null && category!.trim().isNotEmpty) {
      map['category'] = category!.trim();
    }
    if (coverImageUrl != null && coverImageUrl!.trim().isNotEmpty) {
      map['coverImageUrl'] = coverImageUrl!.trim();
    }
    if (spaceId != null && spaceId!.trim().isNotEmpty) {
      map['spaceId'] = spaceId!.trim();
    }
    if (capacity != null && capacity! > 0) {
      map['capacity'] = capacity;
    }
    return map;
  }
}

class WorkshopRegistrationResponseDTO {
  final String registrationId;
  final String photographerUserId;
  final String photographerName;
  final String photographerUsername;
  final String photographerAvatarUrl;
  final DateTime registeredAt;
  final String status;
  final WorkshopResponseDTO? workshop;

  const WorkshopRegistrationResponseDTO({
    required this.registrationId,
    required this.photographerUserId,
    required this.photographerName,
    this.photographerUsername = '',
    this.photographerAvatarUrl = '',
    required this.registeredAt,
    required this.status,
    this.workshop,
  });

  factory WorkshopRegistrationResponseDTO.fromJson(Map<String, dynamic> json) {
    return WorkshopRegistrationResponseDTO(
      registrationId: json['registrationId']?.toString() ?? '',
      photographerUserId: json['photographerUserId']?.toString() ?? '',
      photographerName: json['photographerName']?.toString() ??
          appTr('Nhiếp ảnh gia', 'Photographer'),
      photographerUsername: json['photographerUsername']?.toString() ?? '',
      photographerAvatarUrl: json['photographerAvatarUrl']?.toString() ?? '',
      registeredAt:
          TimezoneUtils.parseUtcIsoDate(json['registeredAt']?.toString()) ??
              DateTime.now().toUtc(),
      status: json['status']?.toString() ?? 'REGISTERED',
      workshop: json['workshop'] is Map<String, dynamic>
          ? WorkshopResponseDTO.fromJson(
              json['workshop'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}
