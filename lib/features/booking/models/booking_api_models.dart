import 'dart:convert';

import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/utils/timezone_utils.dart';
import 'booking_item.dart';

class BookingResponseDTO {
  final String bookingId;
  final String photographerId;
  final String providerId;
  final String spaceId;
  final String? packageId;
  final String bookingDate; // YYYY-MM-DD
  final String startTime; // HH:mm:ss
  final String endTime; // HH:mm:ss
  final double totalAmount;
  final double depositAmount;
  final String? depositDueAt;
  final String depositStatus;
  final String status;
  final String sessionStatus;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final DateTime? actualStartAt;
  final DateTime? actualEndAt;
  final int? actualDurationMinutes;
  final String photographerName;
  final String providerName;
  final String spaceName;
  final String? equipmentName;
  final String? packageName;
  final DateTime createdAt;
  final List<BookingSegmentResponseDTO> segments;
  final List<BookingEquipmentResponseDTO> equipment;
  final List<BookingChemicalResponseDTO> chemicals;

  BookingResponseDTO({
    required this.bookingId,
    required this.photographerId,
    required this.providerId,
    required this.spaceId,
    this.packageId,
    required this.bookingDate,
    required this.startTime,
    required this.endTime,
    required this.totalAmount,
    this.depositAmount = 0.0,
    this.depositDueAt,
    this.depositStatus = '',
    required this.status,
    this.sessionStatus = '',
    this.checkInAt,
    this.checkOutAt,
    this.actualStartAt,
    this.actualEndAt,
    this.actualDurationMinutes,
    required this.photographerName,
    required this.providerName,
    required this.spaceName,
    this.equipmentName,
    this.packageName,
    required this.createdAt,
    this.segments = const [],
    required this.equipment,
    this.chemicals = const [],
  });

  factory BookingResponseDTO.fromJson(Map<String, dynamic> json) {
    return BookingResponseDTO(
      bookingId: json['bookingId']?.toString() ?? '',
      photographerId: json['photographerId']?.toString() ?? '',
      providerId: json['providerId']?.toString() ?? '',
      spaceId: json['spaceId']?.toString() ?? '',
      packageId: json['packageId']?.toString(),
      bookingDate: json['bookingDate']?.toString() ?? '',
      startTime: json['startTime']?.toString() ?? '',
      endTime: json['endTime']?.toString() ?? '',
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      depositAmount: (json['depositAmount'] as num?)?.toDouble() ?? 0.0,
      depositDueAt: json['depositDueAt']?.toString(),
      depositStatus: json['depositStatus']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      sessionStatus: json['sessionStatus']?.toString() ?? '',
      checkInAt: TimezoneUtils.parseUtcIsoDate(json['checkInAt']?.toString()),
      checkOutAt: TimezoneUtils.parseUtcIsoDate(json['checkOutAt']?.toString()),
      actualStartAt: TimezoneUtils.parseUtcIsoDate(
        json['actualStartAt']?.toString(),
      ),
      actualEndAt: TimezoneUtils.parseUtcIsoDate(
        json['actualEndAt']?.toString(),
      ),
      actualDurationMinutes: (json['actualDurationMinutes'] as num?)?.toInt(),
      photographerName: json['photographerName']?.toString() ?? '',
      providerName: json['providerName']?.toString() ?? '',
      spaceName: json['spaceName']?.toString() ?? '',
      equipmentName: json['equipmentName']?.toString(),
      packageName: json['packageName']?.toString(),
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
          DateTime.now().toUtc(),
      segments:
          (json['segments'] as List<dynamic>?)
              ?.map(
                (e) => BookingSegmentResponseDTO.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          [],
      equipment:
          (json['equipment'] as List<dynamic>?)
              ?.map(
                (e) => BookingEquipmentResponseDTO.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          [],
      chemicals:
          (json['chemicals'] as List<dynamic>?)
              ?.map(
                (e) => BookingChemicalResponseDTO.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          [],
    );
  }

  /// Khung giờ Việt Nam, quy đổi từ UTC của BE.
  ({DateTime start, DateTime end})? get localTimeRange {
    final fromSlot = TimezoneUtils.utcSlotToLocalRange(
      bookingDate,
      startTime,
      endTime,
    );
    if (fromSlot != null) return fromSlot;
    if (segments.isNotEmpty) {
      final first = segments.first;
      final last = segments.last;
      if (first.startAt != null && last.endAt != null) {
        return (
          start: TimezoneUtils.vietnamTime(first.startAt!),
          end: TimezoneUtils.vietnamTime(last.endAt!),
        );
      }
    }
    return null;
  }

  DateTime? get localStartAt => localTimeRange?.start;
  DateTime? get localEndAt => localTimeRange?.end;

  ({String date, String startTime, String endTime}) get localSlot =>
      TimezoneUtils.utcSlotToLocal(bookingDate, startTime, endTime);
}

class BookingSegmentResponseDTO {
  final String scheduleId;
  final String availabilityId;
  final String resourceType;
  final String resourceId;
  final String resourceName;
  final DateTime? startAt;
  final DateTime? endAt;
  final String status;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final DateTime? actualStartAt;
  final DateTime? actualEndAt;
  final int? actualDurationMinutes;
  final List<BookingEquipmentResponseDTO> equipment;

  const BookingSegmentResponseDTO({
    required this.scheduleId,
    required this.availabilityId,
    required this.resourceType,
    required this.resourceId,
    required this.resourceName,
    this.startAt,
    this.endAt,
    required this.status,
    this.checkInAt,
    this.checkOutAt,
    this.actualStartAt,
    this.actualEndAt,
    this.actualDurationMinutes,
    this.equipment = const [],
  });

  factory BookingSegmentResponseDTO.fromJson(Map<String, dynamic> json) {
    return BookingSegmentResponseDTO(
      scheduleId: json['scheduleId']?.toString() ?? '',
      availabilityId: json['availabilityId']?.toString() ?? '',
      resourceType: json['resourceType']?.toString() ?? '',
      resourceId: json['resourceId']?.toString() ?? '',
      resourceName: json['resourceName']?.toString() ?? '',
      startAt: TimezoneUtils.parseUtcIsoDate(json['startAt']?.toString()),
      endAt: TimezoneUtils.parseUtcIsoDate(json['endAt']?.toString()),
      status: json['status']?.toString() ?? '',
      checkInAt: TimezoneUtils.parseUtcIsoDate(json['checkInAt']?.toString()),
      checkOutAt: TimezoneUtils.parseUtcIsoDate(json['checkOutAt']?.toString()),
      actualStartAt: TimezoneUtils.parseUtcIsoDate(
        json['actualStartAt']?.toString(),
      ),
      actualEndAt: TimezoneUtils.parseUtcIsoDate(
        json['actualEndAt']?.toString(),
      ),
      actualDurationMinutes: (json['actualDurationMinutes'] as num?)?.toInt(),
      equipment:
          (json['equipment'] as List<dynamic>?)
              ?.map(
                (e) => BookingEquipmentResponseDTO.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          [],
    );
  }
}

class BookingEquipmentResponseDTO {
  final String equipmentId;
  final String? equipmentUnitId;
  final String? serialNumber;
  final String name;
  final String imageUrl;
  final int quantity;
  final double unitPrice;

  BookingEquipmentResponseDTO({
    required this.equipmentId,
    this.equipmentUnitId,
    this.serialNumber,
    required this.name,
    this.imageUrl = '',
    required this.quantity,
    required this.unitPrice,
  });

  factory BookingEquipmentResponseDTO.fromJson(Map<String, dynamic> json) {
    return BookingEquipmentResponseDTO(
      equipmentId: json['equipmentId']?.toString() ?? '',
      equipmentUnitId: json['equipmentUnitId']?.toString(),
      serialNumber: json['serialNumber']?.toString(),
      name: json['name']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class BookingChemicalResponseDTO {
  final String chemicalId;
  final String name;
  final String imageUrl;
  final double quantity;
  final String stockUnit;
  final double unitPrice;
  final double lineTotal;

  const BookingChemicalResponseDTO({
    required this.chemicalId,
    required this.name,
    this.imageUrl = '',
    required this.quantity,
    required this.stockUnit,
    required this.unitPrice,
    required this.lineTotal,
  });

  factory BookingChemicalResponseDTO.fromJson(Map<String, dynamic> json) {
    return BookingChemicalResponseDTO(
      chemicalId: json['chemicalId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0.0,
      stockUnit: json['stockUnit']?.toString() ?? '',
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0.0,
      lineTotal: (json['lineTotal'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class PhotographerAvailableChemicalResponseDTO {
  final String chemicalId;
  final String darkroomId;
  final String name;
  final String chemicalType;
  final String? brand;
  final double stockQuantity;
  final String stockUnit;
  final String? imageUrl;
  final double unitSellingPrice;
  final bool isIncludedInSpaceRate;
  final String? expiresOn;

  const PhotographerAvailableChemicalResponseDTO({
    required this.chemicalId,
    required this.darkroomId,
    required this.name,
    required this.chemicalType,
    this.brand,
    required this.stockQuantity,
    required this.stockUnit,
    this.imageUrl,
    required this.unitSellingPrice,
    this.isIncludedInSpaceRate = false,
    this.expiresOn,
  });

  double get effectiveUnitPrice =>
      isIncludedInSpaceRate ? 0.0 : unitSellingPrice;

  double? get millilitersPerStockUnit {
    switch (stockUnit.trim().toLowerCase()) {
      case 'ml':
      case 'milliliter':
      case 'millilitre':
        return 1;
      case 'l':
      case 'lit':
      case 'lít':
      case 'liter':
      case 'litre':
        return 1000;
      default:
        return null;
    }
  }

  double? stockUnitsForMilliliters(int milliliters) {
    final factor = millilitersPerStockUnit;
    return factor == null ? null : milliliters / factor;
  }

  List<int> get availableMilliliterAmounts {
    final factor = millilitersPerStockUnit;
    if (factor == null) return const [];
    final maxMl = (stockQuantity * factor).floor();
    if (maxMl <= 0) return const [];
    if (maxMl < 100) return [maxMl];
    return [100, 250, 500, 1000, 2000, 5000]
        .where((amount) => amount <= maxMl)
        .toList();
  }

  factory PhotographerAvailableChemicalResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return PhotographerAvailableChemicalResponseDTO(
      chemicalId: json['chemicalId']?.toString() ?? '',
      darkroomId: json['darkroomId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      chemicalType: json['chemicalType']?.toString() ?? '',
      brand: json['brand']?.toString(),
      stockQuantity: (json['stockQuantity'] as num?)?.toDouble() ?? 0.0,
      stockUnit: json['stockUnit']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString(),
      unitSellingPrice: (json['unitSellingPrice'] as num?)?.toDouble() ?? 0.0,
      isIncludedInSpaceRate: json['isIncludedInSpaceRate'] == true,
      expiresOn: json['expiresOn']?.toString(),
    );
  }
}

class BookingChemicalRequestDTO {
  final String chemicalId;
  final double quantity;

  const BookingChemicalRequestDTO({
    required this.chemicalId,
    required this.quantity,
  });

  Map<String, dynamic> toJson() => {
    'chemicalId': chemicalId,
    'quantity': quantity,
  };
}

class BookingCancellationResponseDTO {
  final String bookingId;
  final String status;
  final double refundAmount;
  final String? refundTransactionId;
  final String refundStatus;
  final bool packageUseRestored;
  final String policy;

  const BookingCancellationResponseDTO({
    required this.bookingId,
    required this.status,
    required this.refundAmount,
    this.refundTransactionId,
    required this.refundStatus,
    required this.packageUseRestored,
    this.policy = '',
  });

  factory BookingCancellationResponseDTO.fromJson(Map<String, dynamic> json) {
    return BookingCancellationResponseDTO(
      bookingId: json['bookingId']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      refundAmount: (json['refundAmount'] as num?)?.toDouble() ?? 0,
      refundTransactionId: json['refundTransactionId']?.toString(),
      refundStatus: json['refundStatus']?.toString() ?? '',
      packageUseRestored: json['packageUseRestored'] == true,
      policy: json['policy']?.toString() ?? '',
    );
  }
}

class PackageBookingSegmentRequestDTO {
  final int stepOrder;
  final String availabilityId;
  final List<String> equipmentIds;

  const PackageBookingSegmentRequestDTO({
    required this.stepOrder,
    required this.availabilityId,
    this.equipmentIds = const [],
  });

  Map<String, dynamic> toJson() => {
    'stepOrder': stepOrder,
    'availabilityId': availabilityId,
    'equipmentIds': equipmentIds,
  };
}

/// Làm tròn lên theo bội số 1.000đ (ví dụ: 123.833đ -> 124.000đ).
double roundUpVndToThousand(double amount) {
  if (amount <= 0) return 0.0;
  return ((amount / 1000.0) - 1e-9).ceil() * 1000.0;
}

class HourlyBookingPeriodDTO {
  final String spaceId;
  final String date; // YYYY-MM-DD (UTC)
  final String startTime; // HH:mm:ss (UTC)
  final String endTime; // HH:mm:ss (UTC)

  const HourlyBookingPeriodDTO({
    required this.spaceId,
    required this.date,
    required this.startTime,
    required this.endTime,
  });

  /// Tạo period chuẩn UTC trên cùng một ngày UTC (khớp `HourlyBookingPeriodDTO.TryGetRange` trên BE).
  factory HourlyBookingPeriodDTO.fromUtcRange({
    required String spaceId,
    required DateTime startUtc,
    required DateTime endUtc,
  }) {
    final s = DateTime.utc(
      startUtc.toUtc().year,
      startUtc.toUtc().month,
      startUtc.toUtc().day,
      startUtc.toUtc().hour,
      startUtc.toUtc().minute,
    );
    final e = DateTime.utc(
      endUtc.toUtc().year,
      endUtc.toUtc().month,
      endUtc.toUtc().day,
      endUtc.toUtc().hour,
      endUtc.toUtc().minute,
    );
    String pad2(int n) => n.toString().padLeft(2, '0');
    final dateStr =
        '${s.year.toString().padLeft(4, '0')}-${pad2(s.month)}-${pad2(s.day)}';
    final startStr = '${pad2(s.hour)}:${pad2(s.minute)}:00';
    final endStr = '${pad2(e.hour)}:${pad2(e.minute)}:00';
    return HourlyBookingPeriodDTO(
      spaceId: spaceId.trim(),
      date: dateStr,
      startTime: startStr,
      endTime: endStr,
    );
  }

  static bool isValidSameUtcDayRange(DateTime startUtc, DateTime endUtc) {
    final s = startUtc.toUtc();
    final e = endUtc.toUtc();
    return s.year == e.year &&
        s.month == e.month &&
        s.day == e.day &&
        s.isBefore(e);
  }

  Map<String, dynamic> toJson() => {
        'spaceId': spaceId,
        'date': date,
        'startTime': startTime,
        'endTime': endTime,
      };
}

class HourlyAvailabilityWindowDTO {
  final String availabilityId;
  final DateTime startAt;
  final DateTime endAt;
  final int minBookingHours;

  const HourlyAvailabilityWindowDTO({
    required this.availabilityId,
    required this.startAt,
    required this.endAt,
    required this.minBookingHours,
  });

  DateTime get localStartAt => TimezoneUtils.vietnamTime(startAt);
  DateTime get localEndAt => TimezoneUtils.vietnamTime(endAt);
  int get totalMinutes => endAt.difference(startAt).inMinutes;

  factory HourlyAvailabilityWindowDTO.fromJson(Map<String, dynamic> json) {
    return HourlyAvailabilityWindowDTO(
      availabilityId: json['availabilityId']?.toString() ?? '',
      startAt: TimezoneUtils.parseUtcIsoDate(json['startAt']?.toString()) ??
          DateTime.now().toUtc(),
      endAt: TimezoneUtils.parseUtcIsoDate(json['endAt']?.toString()) ??
          DateTime.now().toUtc(),
      minBookingHours: (json['minBookingHours'] as num?)?.toInt() ?? 1,
    );
  }
}

class HourlySpaceQuoteDTO {
  final String spaceId;
  final DateTime startAt;
  final DateTime endAt;
  final double spacePrice;
  final double estimatedRoomTotal;
  final double estimatedRoomDeposit;

  const HourlySpaceQuoteDTO({
    required this.spaceId,
    required this.startAt,
    required this.endAt,
    required this.spacePrice,
    required this.estimatedRoomTotal,
    required this.estimatedRoomDeposit,
  });

  factory HourlySpaceQuoteDTO.fromJson(Map<String, dynamic> json) {
    return HourlySpaceQuoteDTO(
      spaceId: json['spaceId']?.toString() ?? '',
      startAt: TimezoneUtils.parseUtcIsoDate(json['startAt']?.toString()) ??
          DateTime.now().toUtc(),
      endAt: TimezoneUtils.parseUtcIsoDate(json['endAt']?.toString()) ??
          DateTime.now().toUtc(),
      spacePrice: (json['spacePrice'] as num?)?.toDouble() ?? 0.0,
      estimatedRoomTotal:
          (json['estimatedRoomTotal'] as num?)?.toDouble() ?? 0.0,
      estimatedRoomDeposit:
          (json['estimatedRoomDeposit'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class BookingCreateRequestDTO {
  final String? availabilityId;
  final String? subscriptionId;
  final HourlyBookingPeriodDTO? hourly;
  final List<String> equipmentIds;
  final List<BookingChemicalRequestDTO> chemicals;
  final List<PackageBookingSegmentRequestDTO> segments;

  BookingCreateRequestDTO({
    this.availabilityId,
    this.subscriptionId,
    this.hourly,
    this.equipmentIds = const [],
    this.chemicals = const [],
    this.segments = const [],
  });

  factory BookingCreateRequestDTO.fromSubscription({
    required String subscriptionId,
    required List<PackageBookingSegmentRequestDTO> segments,
  }) {
    return BookingCreateRequestDTO(
      subscriptionId: subscriptionId,
      segments: segments,
    );
  }

  factory BookingCreateRequestDTO.fromHourly({
    required HourlyBookingPeriodDTO hourly,
    List<String> equipmentIds = const [],
    List<BookingChemicalRequestDTO> chemicals = const [],
  }) {
    return BookingCreateRequestDTO(
      hourly: hourly,
      equipmentIds: equipmentIds,
      chemicals: chemicals,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{'equipmentIds': equipmentIds};
    if (chemicals.isNotEmpty) {
      map['chemicals'] = chemicals.map((c) => c.toJson()).toList();
    }
    if (hourly != null) {
      map['hourly'] = hourly!.toJson();
    } else if (availabilityId != null && availabilityId!.isNotEmpty) {
      map['availabilityId'] = availabilityId;
    }
    if (subscriptionId != null && subscriptionId!.isNotEmpty) {
      map['subscriptionId'] = subscriptionId;
    }
    if (segments.isNotEmpty) {
      map['segments'] = segments.map((s) => s.toJson()).toList();
    }
    return map;
  }
}

class PhotographerEquipmentAvailabilityResponseDTO {
  final String availabilityId;
  final String equipmentId;
  final String? equipmentUnitId;
  final DateTime? startAt;
  final DateTime? endAt;
  final double? price;

  PhotographerEquipmentAvailabilityResponseDTO({
    required this.availabilityId,
    required this.equipmentId,
    this.equipmentUnitId,
    this.startAt,
    this.endAt,
    required this.price,
  });

  factory PhotographerEquipmentAvailabilityResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return PhotographerEquipmentAvailabilityResponseDTO(
      availabilityId: json['availabilityId']?.toString() ?? '',
      equipmentId: json['equipmentId']?.toString() ?? '',
      equipmentUnitId: json['equipmentUnitId']?.toString(),
      startAt: TimezoneUtils.parseUtcIsoDate(json['startAt']?.toString()),
      endAt: TimezoneUtils.parseUtcIsoDate(json['endAt']?.toString()),
      price: (json['price'] as num?)?.toDouble(),
    );
  }
}

class EquipmentImageResponseDTO {
  final String imageId;
  final String imageUrl;
  final int displayOrder;
  final DateTime? createdAt;

  const EquipmentImageResponseDTO({
    required this.imageId,
    required this.imageUrl,
    this.displayOrder = 0,
    this.createdAt,
  });

  factory EquipmentImageResponseDTO.fromJson(Map<String, dynamic> json) {
    return EquipmentImageResponseDTO(
      imageId: json['imageId']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString() ?? '',
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      createdAt: TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()),
    );
  }
}

class PhotographerEquipmentResponseDTO {
  final String equipmentId;
  final String? equipmentUnitId;
  final String spaceId;
  final String spaceType;
  final String? equipmentAvailabilityId;
  final String equipmentType;
  final String name;
  final String category;
  final String? variant;
  final String? description;
  final String? specificationsJson;
  final String? imageUrl;
  final List<EquipmentImageResponseDTO> images;
  final double? rentalPrice;
  final bool isIncludedInSpaceRate;
  final double? overrideRentalPrice;
  final double? priceForSelectedSlot;

  PhotographerEquipmentResponseDTO({
    required this.equipmentId,
    this.equipmentUnitId,
    required this.spaceId,
    required this.spaceType,
    this.equipmentAvailabilityId,
    required this.equipmentType,
    required this.name,
    required this.category,
    this.variant,
    this.description,
    this.specificationsJson,
    this.imageUrl,
    this.images = const [],
    this.rentalPrice,
    this.isIncludedInSpaceRate = false,
    this.overrideRentalPrice,
    this.priceForSelectedSlot,
  });

  double get effectiveHourlyPrice => isIncludedInSpaceRate
      ? 0.0
      : (priceForSelectedSlot ?? overrideRentalPrice ?? rentalPrice ?? 0.0);

  List<String> get allImageUrls {
    final urls = <String>[];
    final primary = imageUrl?.trim() ?? '';
    if (primary.isNotEmpty) {
      urls.add(primary);
    }
    final sorted = List<EquipmentImageResponseDTO>.from(images)
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    for (final img in sorted) {
      final url = img.imageUrl.trim();
      if (url.isNotEmpty && !urls.contains(url)) {
        urls.add(url);
      }
    }
    return urls;
  }

  factory PhotographerEquipmentResponseDTO.fromJson(Map<String, dynamic> json) {
    final parsedImages = ((json['images'] as List<dynamic>?)
                ?.whereType<Map<String, dynamic>>()
                .map(EquipmentImageResponseDTO.fromJson)
                .toList() ??
            <EquipmentImageResponseDTO>[])
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    final rawPrimary = json['imageUrl']?.toString();
    final resolvedPrimary = (rawPrimary != null && rawPrimary.trim().isNotEmpty)
        ? rawPrimary.trim()
        : (parsedImages.isNotEmpty ? parsedImages.first.imageUrl : rawPrimary);

    return PhotographerEquipmentResponseDTO(
      equipmentId: json['equipmentId']?.toString() ?? '',
      equipmentUnitId: json['equipmentUnitId']?.toString(),
      spaceId: json['spaceId']?.toString() ?? '',
      spaceType: json['spaceType']?.toString() ?? '',
      equipmentAvailabilityId: json['equipmentAvailabilityId']?.toString(),
      equipmentType: json['equipmentType']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      variant: json['variant']?.toString(),
      description: json['description']?.toString(),
      specificationsJson: json['specificationsJson']?.toString(),
      imageUrl: resolvedPrimary,
      images: parsedImages,
      rentalPrice: (json['rentalPrice'] as num?)?.toDouble(),
      isIncludedInSpaceRate: json['isIncludedInSpaceRate'] == true,
      overrideRentalPrice: (json['overrideRentalPrice'] as num?)?.toDouble(),
      priceForSelectedSlot: (json['priceForSelectedSlot'] as num?)?.toDouble(),
    );
  }
}

class PhotographerCustomizeSubscriptionItemDTO {
  final String subscriptionItemId;
  final String? equipmentId;
  final String? chemicalId;
  final String? notes;

  const PhotographerCustomizeSubscriptionItemDTO({
    required this.subscriptionItemId,
    this.equipmentId,
    this.chemicalId,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        'subscriptionItemId': subscriptionItemId,
        if (equipmentId != null && equipmentId!.trim().isNotEmpty)
          'equipmentId': equipmentId!.trim(),
        if (chemicalId != null && chemicalId!.trim().isNotEmpty)
          'chemicalId': chemicalId!.trim(),
        if (notes != null) 'notes': notes,
      };
}

class PhotographerCustomizeSubscriptionRequestDTO {
  final List<PhotographerCustomizeSubscriptionItemDTO> items;

  const PhotographerCustomizeSubscriptionRequestDTO({required this.items});

  Map<String, dynamic> toJson() => {
        'items': items.map((e) => e.toJson()).toList(),
      };
}

class PhotographerServicePackageItemResponseDTO {
  final String packageItemId;
  final String? subscriptionItemId;
  final String componentType; // STUDIO, DARKROOM, EQUIPMENT, CHEMICAL, SERVICE
  final String resourceId;
  final String resourceName;
  final int stepOrder;
  final int quantity;
  final int? includedDurationMinutes;
  final double? includedChemicalQuantity;
  final String? notes;
  final List<PhotographerPackageResourceOptionDTO>? availableResources;

  PhotographerServicePackageItemResponseDTO({
    required this.packageItemId,
    this.subscriptionItemId,
    required this.componentType,
    required this.resourceId,
    required this.resourceName,
    required this.stepOrder,
    required this.quantity,
    this.includedDurationMinutes,
    this.includedChemicalQuantity,
    this.notes,
    this.availableResources,
  });

  factory PhotographerServicePackageItemResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return PhotographerServicePackageItemResponseDTO(
      packageItemId: json['packageItemId']?.toString() ?? '',
      subscriptionItemId: json['subscriptionItemId']?.toString(),
      componentType: json['componentType']?.toString() ?? '',
      resourceId: json['resourceId']?.toString() ?? '',
      resourceName: json['resourceName']?.toString() ?? '',
      stepOrder: (json['stepOrder'] as num?)?.toInt() ?? 1,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      includedDurationMinutes: (json['includedDurationMinutes'] as num?)
          ?.toInt(),
      includedChemicalQuantity: (json['includedChemicalQuantity'] as num?)
          ?.toDouble(),
      notes: json['notes']?.toString(),
      availableResources: (json['availableResources'] as List<dynamic>?)
          ?.whereType<Map<String, dynamic>>()
          .map(PhotographerPackageResourceOptionDTO.fromJson)
          .toList(),
    );
  }

  /// Kiểm tra mục phòng (STUDIO/DARKROOM) trong gói có áp dụng được cho [spaceId] hay không.
  bool matchesSpace(String spaceId) {
    final type = componentType.trim().toUpperCase();
    if (type != 'STUDIO' && type != 'DARKROOM') return false;
    final target = spaceId.trim().toLowerCase();
    if (target.isEmpty) return false;
    if (availableResources != null) {
      return availableResources!.any(
        (r) => r.resourceId.trim().toLowerCase() == target,
      );
    }
    return resourceId.trim().toLowerCase() == target;
  }
}

class PhotographerPackageResourceOptionDTO {
  final String resourceId;
  final String resourceType;
  final String name;

  const PhotographerPackageResourceOptionDTO({
    required this.resourceId,
    required this.resourceType,
    required this.name,
  });

  factory PhotographerPackageResourceOptionDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return PhotographerPackageResourceOptionDTO(
      resourceId: json['resourceId']?.toString() ?? '',
      resourceType: json['resourceType']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
    );
  }
}

class PhotographerServicePackageResponseDTO {
  final String packageId;
  final String providerId;
  final String providerName;
  final String name;
  final String? description;
  final double price;
  final int usesPerMonth;
  final int validityMonths;
  final List<PhotographerServicePackageItemResponseDTO> items;

  PhotographerServicePackageResponseDTO({
    required this.packageId,
    required this.providerId,
    required this.providerName,
    required this.name,
    this.description,
    required this.price,
    required this.usesPerMonth,
    required this.validityMonths,
    this.items = const [],
  });

  factory PhotographerServicePackageResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return PhotographerServicePackageResponseDTO(
      packageId: json['packageId']?.toString() ?? '',
      providerId: json['providerId']?.toString() ?? '',
      providerName: json['providerName']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      usesPerMonth: (json['usesPerMonth'] as num?)?.toInt() ?? 1,
      validityMonths: (json['validityMonths'] as num?)?.toInt() ?? 1,
      items:
          (json['items'] as List<dynamic>?)
              ?.map(
                (e) => PhotographerServicePackageItemResponseDTO.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          [],
    );
  }
}

class PhotographerPackageSubscriptionResponseDTO {
  final String subscriptionId;
  final String packageId;
  final String purchaseOrderId;
  final String packageName;
  final String providerName;
  final DateTime startsAt;
  final DateTime endsAt;
  final int usesPerMonth;
  final int usedThisPeriod;
  final int reservedThisPeriod;
  final int remainingUsesThisPeriod;
  final DateTime usagePeriodStart;
  final DateTime usagePeriodEnd;
  final String status;
  final List<PhotographerServicePackageItemResponseDTO> items;

  PhotographerPackageSubscriptionResponseDTO({
    required this.subscriptionId,
    required this.packageId,
    required this.purchaseOrderId,
    required this.packageName,
    required this.providerName,
    required this.startsAt,
    required this.endsAt,
    required this.usesPerMonth,
    required this.usedThisPeriod,
    required this.reservedThisPeriod,
    required this.remainingUsesThisPeriod,
    required this.usagePeriodStart,
    required this.usagePeriodEnd,
    required this.status,
    this.items = const [],
  });

  factory PhotographerPackageSubscriptionResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return PhotographerPackageSubscriptionResponseDTO(
      subscriptionId: json['subscriptionId']?.toString() ?? '',
      packageId: json['packageId']?.toString() ?? '',
      purchaseOrderId: json['purchaseOrderId']?.toString() ?? '',
      packageName: json['packageName']?.toString() ?? '',
      providerName: json['providerName']?.toString() ?? '',
      startsAt:
          TimezoneUtils.parseUtcIsoDate(json['startsAt']?.toString()) ??
          DateTime.now().toUtc(),
      endsAt:
          TimezoneUtils.parseUtcIsoDate(json['endsAt']?.toString()) ??
          DateTime.now().toUtc(),
      usesPerMonth: (json['usesPerMonth'] as num?)?.toInt() ?? 0,
      usedThisPeriod: (json['usedThisPeriod'] as num?)?.toInt() ?? 0,
      reservedThisPeriod: (json['reservedThisPeriod'] as num?)?.toInt() ?? 0,
      remainingUsesThisPeriod:
          (json['remainingUsesThisPeriod'] as num?)?.toInt() ?? 0,
      usagePeriodStart:
          TimezoneUtils.parseUtcIsoDate(json['usagePeriodStart']?.toString()) ??
          DateTime.now().toUtc(),
      usagePeriodEnd:
          TimezoneUtils.parseUtcIsoDate(json['usagePeriodEnd']?.toString()) ??
          DateTime.now().toUtc(),
      status: json['status']?.toString() ?? '',
      items:
          (json['items'] as List<dynamic>?)
              ?.map(
                (e) => PhotographerServicePackageItemResponseDTO.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          [],
    );
  }
}

class PackagePurchasePaymentResponseDTO {
  final String orderId;
  final String transactionId;
  final String packageId;
  final double amount;
  final String paymentMethod;
  final String status;
  final String paymentUrl;

  PackagePurchasePaymentResponseDTO({
    required this.orderId,
    required this.transactionId,
    required this.packageId,
    required this.amount,
    required this.paymentMethod,
    required this.status,
    required this.paymentUrl,
  });

  factory PackagePurchasePaymentResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return PackagePurchasePaymentResponseDTO(
      orderId: json['orderId']?.toString() ?? '',
      transactionId: json['transactionId']?.toString() ?? '',
      packageId: json['packageId']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: json['paymentMethod']?.toString() ?? 'VNPAY',
      status: json['status']?.toString() ?? 'PENDING',
      paymentUrl: json['paymentUrl']?.toString() ?? '',
    );
  }
}

class ProviderSpaceAvailabilityResponseDTO {
  final String availabilityId;
  final String spaceId;
  final String date;
  final String startTime;
  final String endTime;
  final double? price;

  ProviderSpaceAvailabilityResponseDTO({
    required this.availabilityId,
    required this.spaceId,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.price,
  });

  factory ProviderSpaceAvailabilityResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    final resolvedDate = json['availableDate'] ?? json['date'] ?? '';
    return ProviderSpaceAvailabilityResponseDTO(
      availabilityId: json['availabilityId']?.toString() ?? '',
      spaceId: json['spaceId']?.toString() ?? '',
      date: resolvedDate.toString(),
      startTime: json['startTime']?.toString() ?? '',
      endTime: json['endTime']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble(),
    );
  }

  /// Khoảng thời gian gốc theo UTC từ BE (`date` + `startTime`/`endTime`).
  ({DateTime start, DateTime end})? get utcTimeRange =>
      TimezoneUtils.utcSlotToUtcRange(date, startTime, endTime);

  /// Khoảng thời gian theo giờ Việt Nam để hiển thị UI.
  ({DateTime start, DateTime end})? get localTimeRange =>
      TimezoneUtils.utcSlotToLocalRange(date, startTime, endTime);

  ({String date, String startTime, String endTime}) get localSlot =>
      TimezoneUtils.utcSlotToLocal(date, startTime, endTime);
}

class PagedResponseDTO<T> {
  final int totalCount;
  final int page;
  final int pageSize;
  final int totalPages;
  final List<T> items;

  PagedResponseDTO({
    required this.totalCount,
    required this.page,
    required this.pageSize,
    int? totalPages,
    required this.items,
  }) : totalPages =
           totalPages ??
           (pageSize > 0 ? (totalCount / pageSize).ceil() : 0);

  factory PagedResponseDTO.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) fromJsonT,
  ) {
    final rawTotal = json['totalItems'] ?? json['totalCount'];
    final total = (rawTotal as num?)?.toInt() ?? 0;
    final parsedPageSize = (json['pageSize'] as num?)?.toInt() ?? 20;
    final parsedTotalPages = (json['totalPages'] as num?)?.toInt();
    return PagedResponseDTO(
      totalCount: total,
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: parsedPageSize,
      totalPages: parsedTotalPages,
      items:
          (json['items'] as List<dynamic>?)
              ?.map((item) => fromJsonT(item as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class ResourceDetailDTO {
  final double lengthM;
  final double widthM;
  final double heightM;
  final String artisticStyle;
  final String supportedProcesses;
  final bool hasNaturalLight;
  final bool hasBlackoutCurtains;
  final String backdropTypes;
  final int? powerCapacityAmps;
  final bool hasThreePhasePower;
  final bool hasMakeupRoom;
  final String supportedFilmFormats;
  final bool isTotalLightTight;
  final String safelightTypes;
  final int enlargerStationCount;
  final String waterSupplyDetails;
  final bool hasTempControlledWater;
  final String chemicalPolicy;
  final String safetyEquipment;
  final String lightingConditions;
  final String ventilationDetails;
  final String acousticDetails;
  final String amenities;
  final List<String> amenitiesList;
  final String operatingHours;
  final Map<String, String> operatingHoursSchedule;
  final String usagePolicies;

  ResourceDetailDTO({
    this.lengthM = 0,
    this.widthM = 0,
    this.heightM = 0,
    this.artisticStyle = '',
    this.supportedProcesses = '',
    this.hasNaturalLight = false,
    this.hasBlackoutCurtains = false,
    this.backdropTypes = '',
    this.powerCapacityAmps,
    this.hasThreePhasePower = false,
    this.hasMakeupRoom = false,
    this.supportedFilmFormats = '',
    this.isTotalLightTight = false,
    this.safelightTypes = '',
    this.enlargerStationCount = 0,
    this.waterSupplyDetails = '',
    this.hasTempControlledWater = false,
    this.chemicalPolicy = '',
    this.safetyEquipment = '',
    this.lightingConditions = '',
    this.ventilationDetails = '',
    this.acousticDetails = '',
    this.amenities = '',
    this.amenitiesList = const [],
    this.operatingHours = '',
    this.operatingHoursSchedule = const {},
    this.usagePolicies = '',
  });

  static String _formatKeyLabel(String rawKey) {
    final cleaned = rawKey
        .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .trim();
    if (cleaned.isEmpty) return '';
    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }

  static String _stripBracesAndQuotes(String raw) {
    return raw
        .replaceAll(RegExp(r'^[\[\{\("\x27\s]+|[\]\}\)"\x27\s]+$'), '')
        .replaceAll(RegExp(r'[\[\]\{\}"]'), '')
        .trim();
  }

  static dynamic _tryDecodeJsonString(dynamic value) {
    if (value is! String) return value;
    final trimmed = value.trim();
    if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
        (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      try {
        return jsonDecode(trimmed);
      } catch (_) {
        return value;
      }
    }
    return value;
  }

  /// Trích xuất danh sách tiện ích sạch (không bao giờ còn `{ }`, `[ ]`, `"`).
  static List<String> parseStringList(dynamic raw) {
    if (raw == null) return [];
    final decoded = _tryDecodeJsonString(raw);
    final result = <String>[];

    void addClean(String text) {
      final cleaned = _stripBracesAndQuotes(text);
      if (cleaned.isNotEmpty && !result.contains(cleaned)) {
        result.add(cleaned);
      }
    }

    if (decoded is List) {
      for (final item in decoded) {
        if (item == null) continue;
        if (item is String || item is num || item is bool) {
          addClean(item.toString());
        } else {
          for (final sub in parseStringList(item)) {
            addClean(sub);
          }
        }
      }
      return result;
    }

    if (decoded is Map) {
      const genericContainerKeys = {
        'items',
        'list',
        'amenities',
        'features',
        'equipment',
        'values',
        'name',
        'label',
        'title',
        'value',
      };
      for (final entry in decoded.entries) {
        final keyStr = entry.key.toString().trim();
        final lowerKey = keyStr.toLowerCase();
        final val = entry.value;
        if (val == null || val == false) continue;

        if (val == true) {
          addClean(_formatKeyLabel(keyStr));
        } else if (val is List) {
          final subItems = parseStringList(val);
          if (subItems.isEmpty) continue;
          if (genericContainerKeys.contains(lowerKey)) {
            for (final s in subItems) {
              addClean(s);
            }
          } else {
            addClean('${_formatKeyLabel(keyStr)}: ${subItems.join(', ')}');
          }
        } else if (val is Map) {
          final subItems = parseStringList(val);
          for (final s in subItems) {
            addClean(s);
          }
        } else {
          final valStr = _stripBracesAndQuotes(val.toString());
          if (valStr.isEmpty) continue;
          if (genericContainerKeys.contains(lowerKey)) {
            addClean(valStr);
          } else {
            addClean('${_formatKeyLabel(keyStr)}: $valStr');
          }
        }
      }
      return result;
    }

    final str = decoded.toString().trim();
    if (str.isEmpty) return [];
    for (final part in str.split(RegExp(r'[,;\n]'))) {
      addClean(part);
    }
    return result;
  }

  static String parseToCleanString(dynamic value) {
    if (value == null) return '';
    final decoded = _tryDecodeJsonString(value);
    if (decoded is String) {
      return _stripBracesAndQuotes(decoded);
    }
    final items = parseStringList(decoded);
    return items.join(', ');
  }

  static const List<String> weekdayOrder = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

  static String? _normalizeWeekdayKey(String rawKey) {
    switch (rawKey.trim().toLowerCase()) {
      case 'monday':
      case 'mon':
      case 't2':
        return 'monday';
      case 'tuesday':
      case 'tue':
      case 'tues':
      case 't3':
        return 'tuesday';
      case 'wednesday':
      case 'wed':
      case 't4':
        return 'wednesday';
      case 'thursday':
      case 'thu':
      case 'thur':
      case 'thurs':
      case 't5':
        return 'thursday';
      case 'friday':
      case 'fri':
      case 't6':
        return 'friday';
      case 'saturday':
      case 'sat':
      case 't7':
        return 'saturday';
      case 'sunday':
      case 'sun':
      case 'cn':
        return 'sunday';
      default:
        return null;
    }
  }

  static String shortWeekdayLabel(String dayKey) {
    switch (dayKey) {
      case 'monday':
        return appTr('T2', 'Mon');
      case 'tuesday':
        return appTr('T3', 'Tue');
      case 'wednesday':
        return appTr('T4', 'Wed');
      case 'thursday':
        return appTr('T5', 'Thu');
      case 'friday':
        return appTr('T6', 'Fri');
      case 'saturday':
        return appTr('T7', 'Sat');
      case 'sunday':
        return appTr('CN', 'Sun');
      default:
        return dayKey;
    }
  }

  static String fullWeekdayLabel(String dayKey) {
    switch (dayKey) {
      case 'monday':
        return appTr('Thứ 2', 'Monday');
      case 'tuesday':
        return appTr('Thứ 3', 'Tuesday');
      case 'wednesday':
        return appTr('Thứ 4', 'Wednesday');
      case 'thursday':
        return appTr('Thứ 5', 'Thursday');
      case 'friday':
        return appTr('Thứ 6', 'Friday');
      case 'saturday':
        return appTr('Thứ 7', 'Saturday');
      case 'sunday':
        return appTr('Chủ nhật', 'Sunday');
      default:
        return dayKey;
    }
  }

  static String _normalizeTimeRange(Object? raw) {
    if (raw == null || raw == false) return '';
    if (raw is Map) {
      final open = raw['open']?.toString().trim() ?? '';
      final close = raw['close']?.toString().trim() ?? '';
      if (open.isNotEmpty && close.isNotEmpty) {
        return '$open - $close';
      }
      return '';
    }
    final str = raw.toString().trim();
    if (str.isEmpty) return '';
    final lower = str.toLowerCase();
    if (lower == 'closed' ||
        lower == 'off' ||
        lower == 'null' ||
        lower == 'none' ||
        lower == 'đóng cửa') {
      return '';
    }
    return str.replaceAll(RegExp(r'\s*[-–]\s*'), ' - ');
  }

  /// Parse JSON giờ hoạt động dạng theo tuần (VD: {"monday":"09:00-18:00",...})
  /// thành map chuẩn thứ tự monday -> sunday. Giá trị rỗng nghĩa là đóng cửa.
  static Map<String, String> parseOperatingHoursSchedule(Object? value) {
    if (value == null) return const {};
    final decoded = _tryDecodeJsonString(value);
    if (decoded is! Map) return const {};

    final normalized = <String, String>{};
    for (final entry in decoded.entries) {
      final canonical = _normalizeWeekdayKey(entry.key.toString());
      if (canonical != null) {
        normalized[canonical] = _normalizeTimeRange(entry.value);
      }
    }
    if (normalized.isEmpty) return const {};

    final ordered = <String, String>{};
    for (final day in weekdayOrder) {
      if (normalized.containsKey(day)) {
        ordered[day] = normalized[day]!;
      }
    }
    return ordered;
  }

  static String formatOperatingHours(Object? value) {
    if (value == null) return '';
    final schedule = parseOperatingHoursSchedule(value);
    if (schedule.isNotEmpty) {
      final days = schedule.keys.toList();
      final lines = <String>[];
      int i = 0;
      while (i < days.length) {
        final hours = schedule[days[i]]!;
        int j = i;
        while (j + 1 < days.length && schedule[days[j + 1]] == hours) {
          j++;
        }
        final dayLabel = i == j
            ? shortWeekdayLabel(days[i])
            : '${shortWeekdayLabel(days[i])} - ${shortWeekdayLabel(days[j])}';
        final hoursLabel =
            hours.isNotEmpty ? hours : appTr('Đóng cửa', 'Closed');
        lines.add('$dayLabel: $hoursLabel');
        i = j + 1;
      }
      return lines.join('\n');
    }

    final decoded = _tryDecodeJsonString(value);
    if (decoded is Map) {
      final open = decoded['open'];
      final close = decoded['close'];
      if (open is String &&
          open.trim().isNotEmpty &&
          close is String &&
          close.trim().isNotEmpty) {
        return '${open.trim()} - ${close.trim()}';
      }
    }
    return parseToCleanString(value);
  }

  factory ResourceDetailDTO.fromJson(Map<String, dynamic>? json) {
    if (json == null) return ResourceDetailDTO();

    final parsedAmenities = parseStringList(json['amenities']);

    return ResourceDetailDTO(
      lengthM: (json['lengthM'] as num?)?.toDouble() ?? 0.0,
      widthM: (json['widthM'] as num?)?.toDouble() ?? 0.0,
      heightM: (json['heightM'] as num?)?.toDouble() ?? 0.0,
      artisticStyle: parseToCleanString(json['artisticStyle']),
      supportedProcesses: parseToCleanString(json['supportedProcesses']),
      hasNaturalLight: json['hasNaturalLight'] == true,
      hasBlackoutCurtains: json['hasBlackoutCurtains'] == true,
      backdropTypes: parseToCleanString(json['backdropTypes']),
      powerCapacityAmps: (json['powerCapacityAmps'] as num?)?.toInt(),
      hasThreePhasePower: json['hasThreePhasePower'] == true,
      hasMakeupRoom: json['hasMakeupRoom'] == true,
      supportedFilmFormats: parseToCleanString(json['supportedFilmFormats']),
      isTotalLightTight: json['isTotalLightTight'] == true,
      safelightTypes: parseToCleanString(json['safelightTypes']),
      enlargerStationCount:
          (json['enlargerStationCount'] as num?)?.toInt() ?? 0,
      waterSupplyDetails: parseToCleanString(json['waterSupplyDetails']),
      hasTempControlledWater: json['hasTempControlledWater'] == true,
      chemicalPolicy: parseToCleanString(json['chemicalPolicy']),
      safetyEquipment: parseToCleanString(json['safetyEquipment']),
      lightingConditions: parseToCleanString(json['lightingConditions']),
      ventilationDetails: parseToCleanString(json['ventilationDetails']),
      acousticDetails: parseToCleanString(json['acousticDetails']),
      amenities: parsedAmenities.join(', '),
      amenitiesList: parsedAmenities,
      operatingHours: formatOperatingHours(json['operatingHours']),
      operatingHoursSchedule:
          parseOperatingHoursSchedule(json['operatingHours']),
      usagePolicies: parseToCleanString(json['usagePolicies']),
    );
  }
}

class ResourceImageDTO {
  final String imageUrl;
  final String imageType;

  ResourceImageDTO({required this.imageUrl, required this.imageType});

  factory ResourceImageDTO.fromJson(Map<String, dynamic> json) {
    return ResourceImageDTO(
      imageUrl: json['imageUrl']?.toString() ?? '',
      imageType: json['imageType']?.toString() ?? '',
    );
  }
}

class ResourceAvailableSlotDTO {
  final String availabilityId;
  final DateTime? startAt;
  final DateTime? endAt;
  final double price;

  ResourceAvailableSlotDTO({
    required this.availabilityId,
    this.startAt,
    this.endAt,
    required this.price,
  });

  factory ResourceAvailableSlotDTO.fromJson(Map<String, dynamic> json) {
    return ResourceAvailableSlotDTO(
      availabilityId: json['availabilityId']?.toString() ?? '',
      startAt: TimezoneUtils.parseUtcIsoDate(json['startAt']?.toString()),
      endAt: TimezoneUtils.parseUtcIsoDate(json['endAt']?.toString()),
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ResourceItemResponseDTO {
  final String resourceId;
  final String resourceType; // e.g. Studio, Darkroom
  final String name;
  final String description;
  final String address;
  final String? city;
  final String? district;
  final int? floorNumber;
  final bool hasElevator;
  final int capacity;
  final double hourlyRate;
  final int minBookingHours;
  final double securityDeposit;
  final double cleaningFee;
  final String providerName;
  final ResourceDetailDTO? details;
  final List<ResourceImageDTO> images;
  final List<ResourceAvailableSlotDTO> availableSlots;

  ResourceItemResponseDTO({
    required this.resourceId,
    required this.resourceType,
    required this.name,
    required this.description,
    required this.address,
    this.city,
    this.district,
    this.floorNumber,
    this.hasElevator = false,
    required this.capacity,
    required this.hourlyRate,
    this.minBookingHours = 1,
    this.securityDeposit = 0.0,
    this.cleaningFee = 0.0,
    required this.providerName,
    this.details,
    this.images = const [],
    this.availableSlots = const [],
  });

  factory ResourceItemResponseDTO.fromJson(Map<String, dynamic> json) {
    return ResourceItemResponseDTO(
      resourceId: json['resourceId']?.toString() ?? '',
      resourceType: json['resourceType']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      city: json['city']?.toString(),
      district: json['district']?.toString(),
      floorNumber: (json['floorNumber'] as num?)?.toInt(),
      hasElevator: json['hasElevator'] == true,
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      hourlyRate: (json['hourlyRate'] as num?)?.toDouble() ?? 0.0,
      minBookingHours: (json['minBookingHours'] as num?)?.toInt() ?? 1,
      securityDeposit: (json['securityDeposit'] as num?)?.toDouble() ?? 0.0,
      cleaningFee: (json['cleaningFee'] as num?)?.toDouble() ?? 0.0,
      providerName: json['providerName']?.toString() ?? '',
      details: json['details'] != null
          ? ResourceDetailDTO.fromJson(json['details'] as Map<String, dynamic>)
          : null,
      images:
          (json['images'] as List<dynamic>?)
              ?.map((e) => ResourceImageDTO.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      availableSlots:
          (json['availableSlots'] as List<dynamic>?)
              ?.map(
                (e) => ResourceAvailableSlotDTO.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          [],
    );
  }

  /// Chuyển đổi sang BookingItem model dùng cho toàn bộ UI / Detail screen
  BookingItem toBookingItem() {
    final isDarkroom = resourceType.toLowerCase().contains('darkroom');
    final defaultImg = isDarkroom
        ? 'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?w=800&auto=format&fit=crop&q=80'
        : 'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=800&auto=format&fit=crop&q=80';

    final mainImage = images.isNotEmpty ? images.first.imageUrl : defaultImg;
    final allPreviews = images.map((img) => img.imageUrl).toList();
    if (allPreviews.isEmpty) {
      allPreviews.add(defaultImg);
    }

    // Amenities parsing from details (đã làm sạch hoàn toàn dấu {}, [], ")
    List<String> parsedAmenities = [];
    if (details != null) {
      if (details!.amenitiesList.isNotEmpty) {
        parsedAmenities = List<String>.from(details!.amenitiesList);
      } else if (details!.amenities.isNotEmpty) {
        parsedAmenities = ResourceDetailDTO.parseStringList(details!.amenities);
      }
    }
    if (parsedAmenities.isEmpty) {
      parsedAmenities = isDarkroom
          ? [
              appTr('Máy rọi Enlarger', 'Enlarger'),
              appTr('Hóa chất chuẩn', 'Standard chemicals'),
              appTr('Đèn an toàn', 'Safelight'),
            ]
          : [
              appTr('Đèn Studio chuyên dụng', 'Professional studio lighting'),
              appTr('Điều hòa', 'Air conditioning'),
              appTr('Wifi tốc độ cao', 'High-speed Wi-Fi'),
            ];
    }

    // Giá thuê: nếu hourlyRate = 0, fallback lấy price từ availableSlots đầu tiên
    double resolvedPrice = hourlyRate;
    if (resolvedPrice <= 0 && availableSlots.isNotEmpty) {
      resolvedPrice = availableSlots.first.price;
    }
    if (resolvedPrice <= 0) {
      resolvedPrice = isDarkroom ? 180000 : 250000;
    }

    return BookingItem(
      id: resourceId,
      name: name.isNotEmpty
          ? name
          : (isDarkroom
                ? appTr('Phòng tối tiêu chuẩn', 'Standard Darkroom')
                : appTr('Studio tiêu chuẩn', 'Standard Studio')),
      category: isDarkroom ? BookingCategory.darkroom : BookingCategory.studio,
      location: address.isNotEmpty
          ? address
          : appTr('Hồ Chí Minh, Việt Nam', 'Ho Chi Minh City, Vietnam'),
      pricePerHour: resolvedPrice,
      rating: 0,
      imageUrl: mainImage,
      description: description.isNotEmpty
          ? description
          : (details?.artisticStyle.isNotEmpty == true
                ? appTr(
                    'Phong cách: ${details!.artisticStyle}. ${details!.usagePolicies}',
                    'Style: ${details!.artisticStyle}. ${details!.usagePolicies}',
                  )
                : appTr(
                    'Không gian chuyên nghiệp dành cho nghệ sĩ nhiếp ảnh film.',
                    'Professional space for film photography artists.',
                  )),
      amenities: parsedAmenities,
      previewImages: allPreviews,
      isFavorite: false,
      capacity: capacity,
      providerName: providerName,
      floorNumber: floorNumber,
      hasElevator: hasElevator,
      minBookingHours: minBookingHours,
      securityDeposit: securityDeposit,
      cleaningFee: cleaningFee,
      lengthM: details?.lengthM ?? 0,
      widthM: details?.widthM ?? 0,
      heightM: details?.heightM ?? 0,
      artisticStyle: details?.artisticStyle ?? '',
      supportedProcesses: details?.supportedProcesses ?? '',
      hasNaturalLight: details?.hasNaturalLight ?? false,
      hasBlackoutCurtains: details?.hasBlackoutCurtains ?? false,
      backdropTypes: details?.backdropTypes ?? '',
      powerCapacityAmps: details?.powerCapacityAmps,
      hasThreePhasePower: details?.hasThreePhasePower ?? false,
      hasMakeupRoom: details?.hasMakeupRoom ?? false,
      supportedFilmFormats: details?.supportedFilmFormats ?? '',
      isTotalLightTight: details?.isTotalLightTight ?? false,
      safelightTypes: details?.safelightTypes ?? '',
      enlargerStationCount: details?.enlargerStationCount ?? 0,
      waterSupplyDetails: details?.waterSupplyDetails ?? '',
      hasTempControlledWater: details?.hasTempControlledWater ?? false,
      chemicalPolicy: details?.chemicalPolicy ?? '',
      safetyEquipment: details?.safetyEquipment ?? '',
      lightingConditions: details?.lightingConditions ?? '',
      ventilationDetails: details?.ventilationDetails ?? '',
      acousticDetails: details?.acousticDetails ?? '',
      operatingHours: details?.operatingHours ?? '',
      operatingHoursSchedule: details?.operatingHoursSchedule ?? const {},
      usagePolicies: details?.usagePolicies ?? '',
      availableSlots: availableSlots
          .map(
            (s) => {
              'availabilityId': s.availabilityId,
              'startAt': s.startAt?.toIso8601String(),
              'endAt': s.endAt?.toIso8601String(),
              'price': s.price,
            },
          )
          .toList(),
    );
  }
}

class DepositPaymentResponseDTO {
  final String transactionId;
  final String bookingId;
  final num amount;
  final String? depositDueAt;
  final String currency;
  final String paymentMethod;
  final String status;
  final String? paymentUrl;

  DepositPaymentResponseDTO({
    required this.transactionId,
    required this.bookingId,
    required this.amount,
    this.depositDueAt,
    required this.currency,
    required this.paymentMethod,
    required this.status,
    this.paymentUrl,
  });

  factory DepositPaymentResponseDTO.fromJson(Map<String, dynamic> json) {
    return DepositPaymentResponseDTO(
      transactionId: json['transactionId']?.toString() ?? '',
      bookingId: json['bookingId']?.toString() ?? '',
      amount: json['amount'] as num? ?? 0,
      depositDueAt: json['depositDueAt']?.toString(),
      currency: json['currency']?.toString() ?? 'VND',
      paymentMethod: json['paymentMethod']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      paymentUrl: json['paymentUrl']?.toString(),
    );
  }
}

class DarkroomChemicalResponseDTO {
  final String chemicalId;
  final String darkroomId;
  final String name;
  final String chemicalType;
  final String brand;
  final double stockQuantity;
  final String stockUnit;
  final String? imageUrl;
  final double unitSellingPrice;
  final bool isIncludedInSpaceRate;
  final String? expiresOn;

  const DarkroomChemicalResponseDTO({
    required this.chemicalId,
    required this.darkroomId,
    required this.name,
    required this.chemicalType,
    required this.brand,
    required this.stockQuantity,
    required this.stockUnit,
    this.imageUrl,
    required this.unitSellingPrice,
    this.isIncludedInSpaceRate = false,
    this.expiresOn,
  });

  double get effectiveUnitPrice =>
      isIncludedInSpaceRate ? 0.0 : unitSellingPrice;

  factory DarkroomChemicalResponseDTO.fromJson(Map<String, dynamic> json) {
    return DarkroomChemicalResponseDTO(
      chemicalId: json['chemicalId']?.toString() ?? '',
      darkroomId: json['darkroomId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      chemicalType: json['chemicalType']?.toString() ?? '',
      brand: json['brand']?.toString() ?? '',
      stockQuantity: (json['stockQuantity'] as num?)?.toDouble() ?? 0,
      stockUnit: json['stockUnit']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString(),
      unitSellingPrice: (json['unitSellingPrice'] as num?)?.toDouble() ?? 0,
      isIncludedInSpaceRate: json['isIncludedInSpaceRate'] == true,
      expiresOn: json['expiresOn']?.toString(),
    );
  }
}

class FavoriteStudioImageResponseDTO {
  final String imageUrl;
  final String imageType;
  final String? caption;

  const FavoriteStudioImageResponseDTO({
    required this.imageUrl,
    this.imageType = '',
    this.caption,
  });

  factory FavoriteStudioImageResponseDTO.fromJson(Map<String, dynamic> json) {
    return FavoriteStudioImageResponseDTO(
      imageUrl: json['imageUrl']?.toString() ?? '',
      imageType: json['imageType']?.toString() ?? '',
      caption: json['caption']?.toString(),
    );
  }
}

/// DTO cho GET /api/photographer/favorites/studios
class FavoriteStudioResponseDTO {
  final String studioId;
  final String providerUserId;
  final String providerName;
  final String name;
  final String description;
  final String address;
  final int capacity;
  final double hourlyRate;
  final String status;
  final String conditionStatus;
  final DateTime? favoritedAt;
  final List<FavoriteStudioImageResponseDTO> images;

  const FavoriteStudioResponseDTO({
    required this.studioId,
    required this.providerUserId,
    required this.providerName,
    required this.name,
    required this.description,
    required this.address,
    required this.capacity,
    required this.hourlyRate,
    required this.status,
    required this.conditionStatus,
    this.favoritedAt,
    required this.images,
  });

  factory FavoriteStudioResponseDTO.fromJson(Map<String, dynamic> json) {
    return FavoriteStudioResponseDTO(
      studioId: json['studioId']?.toString() ?? '',
      providerUserId: json['providerUserId']?.toString() ?? '',
      providerName: json['providerName']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      capacity: (json['capacity'] as num?)?.toInt() ?? 1,
      hourlyRate: (json['hourlyRate'] as num?)?.toDouble() ?? 0.0,
      status: json['status']?.toString() ?? '',
      conditionStatus: json['conditionStatus']?.toString() ?? '',
      favoritedAt: TimezoneUtils.parseUtcIsoDate(
        json['favoritedAt']?.toString(),
      ),
      images: (json['images'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(FavoriteStudioImageResponseDTO.fromJson)
              .toList() ??
          const [],
    );
  }

  BookingItem toBookingItem() {
    const defaultImg =
        'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=800&auto=format&fit=crop&q=80';
    final previews = images
        .map((e) => e.imageUrl.trim())
        .where((url) => url.isNotEmpty)
        .toList();
    if (previews.isEmpty) {
      previews.add(defaultImg);
    }

    return BookingItem(
      id: studioId,
      name: name.trim().isNotEmpty
          ? name.trim()
          : appTr('Studio Chụp Ảnh', 'Photo Studio'),
      category: BookingCategory.studio,
      location: address.trim().isNotEmpty
          ? address.trim()
          : appTr('Hồ Chí Minh, Việt Nam', 'Ho Chi Minh City, Vietnam'),
      pricePerHour: hourlyRate > 0 ? hourlyRate : 250000,
      rating: 0,
      imageUrl: previews.first,
      description: description.trim().isNotEmpty
          ? description.trim()
          : appTr(
              'Không gian chuyên nghiệp dành cho nghệ sĩ nhiếp ảnh film.',
              'Professional space for film photography artists.',
            ),
      amenities: [
        appTr('Đèn Studio chuyên dụng', 'Professional studio lighting'),
        appTr('Điều hòa', 'Air conditioning'),
        appTr('Wifi tốc độ cao', 'High-speed Wi-Fi'),
      ],
      previewImages: previews,
      isFavorite: true,
      capacity: capacity > 0 ? capacity : 1,
      providerName: providerName,
    );
  }
}

class FavoriteDarkroomImageResponseDTO {
  final String imageUrl;
  final String imageType;
  final String? caption;

  const FavoriteDarkroomImageResponseDTO({
    required this.imageUrl,
    this.imageType = '',
    this.caption,
  });

  factory FavoriteDarkroomImageResponseDTO.fromJson(Map<String, dynamic> json) {
    return FavoriteDarkroomImageResponseDTO(
      imageUrl: json['imageUrl']?.toString() ?? '',
      imageType: json['imageType']?.toString() ?? '',
      caption: json['caption']?.toString(),
    );
  }
}

/// DTO cho GET /api/photographer/favorites/darkrooms
class FavoriteDarkroomResponseDTO {
  final String darkroomId;
  final String providerUserId;
  final String providerName;
  final String name;
  final String description;
  final String address;
  final int capacity;
  final double? lengthM;
  final double? widthM;
  final double? heightM;
  final String? supportedProcesses;
  final String? lightingConditions;
  final String? ventilationDetails;
  final String? acousticDetails;
  final double hourlyRate;
  final String status;
  final String conditionStatus;
  final DateTime? favoritedAt;
  final List<FavoriteDarkroomImageResponseDTO> images;

  const FavoriteDarkroomResponseDTO({
    required this.darkroomId,
    required this.providerUserId,
    required this.providerName,
    required this.name,
    required this.description,
    required this.address,
    required this.capacity,
    this.lengthM,
    this.widthM,
    this.heightM,
    this.supportedProcesses,
    this.lightingConditions,
    this.ventilationDetails,
    this.acousticDetails,
    required this.hourlyRate,
    required this.status,
    required this.conditionStatus,
    this.favoritedAt,
    required this.images,
  });

  factory FavoriteDarkroomResponseDTO.fromJson(Map<String, dynamic> json) {
    return FavoriteDarkroomResponseDTO(
      darkroomId: json['darkroomId']?.toString() ?? '',
      providerUserId: json['providerUserId']?.toString() ?? '',
      providerName: json['providerName']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      capacity: (json['capacity'] as num?)?.toInt() ?? 1,
      lengthM: (json['lengthM'] as num?)?.toDouble(),
      widthM: (json['widthM'] as num?)?.toDouble(),
      heightM: (json['heightM'] as num?)?.toDouble(),
      supportedProcesses: json['supportedProcesses']?.toString(),
      lightingConditions: json['lightingConditions']?.toString(),
      ventilationDetails: json['ventilationDetails']?.toString(),
      acousticDetails: json['acousticDetails']?.toString(),
      hourlyRate: (json['hourlyRate'] as num?)?.toDouble() ?? 0.0,
      status: json['status']?.toString() ?? '',
      conditionStatus: json['conditionStatus']?.toString() ?? '',
      favoritedAt: TimezoneUtils.parseUtcIsoDate(
        json['favoritedAt']?.toString(),
      ),
      images: (json['images'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(FavoriteDarkroomImageResponseDTO.fromJson)
              .toList() ??
          const [],
    );
  }

  BookingItem toBookingItem() {
    const defaultImg =
        'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?w=800&auto=format&fit=crop&q=80';
    final previews = images
        .map((e) => e.imageUrl.trim())
        .where((url) => url.isNotEmpty)
        .toList();
    if (previews.isEmpty) {
      previews.add(defaultImg);
    }

    final parsedProcesses = (supportedProcesses ?? '').trim().isNotEmpty
        ? ResourceDetailDTO.parseStringList(supportedProcesses!)
        : <String>[];

    return BookingItem(
      id: darkroomId,
      name: name.trim().isNotEmpty
          ? name.trim()
          : appTr('Phòng tối tiêu chuẩn', 'Standard Darkroom'),
      category: BookingCategory.darkroom,
      location: address.trim().isNotEmpty
          ? address.trim()
          : appTr('Hồ Chí Minh, Việt Nam', 'Ho Chi Minh City, Vietnam'),
      pricePerHour: hourlyRate > 0 ? hourlyRate : 180000,
      rating: 0,
      imageUrl: previews.first,
      description: description.trim().isNotEmpty
          ? description.trim()
          : appTr(
              'Không gian phòng tối chuyên nghiệp dành cho tráng rửa film.',
              'Professional darkroom space for film developing and printing.',
            ),
      amenities: parsedProcesses.isNotEmpty
          ? parsedProcesses
          : [
              appTr('Máy rọi Enlarger', 'Enlarger'),
              appTr('Hóa chất chuẩn', 'Standard chemicals'),
              appTr('Đèn an toàn', 'Safelight'),
            ],
      previewImages: previews,
      isFavorite: true,
      capacity: capacity > 0 ? capacity : 1,
      providerName: providerName,
      lengthM: lengthM ?? 0,
      widthM: widthM ?? 0,
      heightM: heightM ?? 0,
      supportedProcesses: supportedProcesses ?? '',
      lightingConditions: lightingConditions ?? '',
      ventilationDetails: ventilationDetails ?? '',
      acousticDetails: acousticDetails ?? '',
    );
  }
}

/// DTO cho GET /api/photographer/spaces/search,
/// GET /api/photographer/studios/{studioId},
/// GET /api/photographer/darkrooms/{darkroomId}
class PhotographerSpaceDetailResponseDTO {
  final String spaceId;
  final String spaceType; // STUDIO or DARKROOM
  final String name;
  final String? description;
  final String address;
  final String? city;
  final String? district;
  final double? latitude;
  final double? longitude;
  final int? floorNumber;
  final bool hasElevator;
  final int capacity;
  final double hourlyRate;
  final int minBookingHours;
  final double securityDeposit;
  final double cleaningFee;
  final String providerUserId;
  final String providerName;
  final String? providerPhone;
  final double averageRating;
  final int reviewCount;
  final bool isFavorited;
  final int activeEquipmentCount;
  final int activeChemicalCount;
  final ResourceDetailDTO? details;
  final List<ResourceImageDTO> images;
  final List<ResourceAvailableSlotDTO> upcomingSlots;

  const PhotographerSpaceDetailResponseDTO({
    required this.spaceId,
    required this.spaceType,
    required this.name,
    this.description,
    required this.address,
    this.city,
    this.district,
    this.latitude,
    this.longitude,
    this.floorNumber,
    this.hasElevator = false,
    required this.capacity,
    required this.hourlyRate,
    this.minBookingHours = 1,
    this.securityDeposit = 0.0,
    this.cleaningFee = 0.0,
    required this.providerUserId,
    required this.providerName,
    this.providerPhone,
    this.averageRating = 0.0,
    this.reviewCount = 0,
    this.isFavorited = false,
    this.activeEquipmentCount = 0,
    this.activeChemicalCount = 0,
    this.details,
    this.images = const [],
    this.upcomingSlots = const [],
  });

  factory PhotographerSpaceDetailResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return PhotographerSpaceDetailResponseDTO(
      spaceId: json['spaceId']?.toString() ?? '',
      spaceType: json['spaceType']?.toString() ?? 'STUDIO',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      address: json['address']?.toString() ?? '',
      city: json['city']?.toString(),
      district: json['district']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      floorNumber: (json['floorNumber'] as num?)?.toInt(),
      hasElevator: json['hasElevator'] == true,
      capacity: (json['capacity'] as num?)?.toInt() ?? 1,
      hourlyRate: (json['hourlyRate'] as num?)?.toDouble() ?? 0.0,
      minBookingHours: (json['minBookingHours'] as num?)?.toInt() ?? 1,
      securityDeposit: (json['securityDeposit'] as num?)?.toDouble() ?? 0.0,
      cleaningFee: (json['cleaningFee'] as num?)?.toDouble() ?? 0.0,
      providerUserId: json['providerUserId']?.toString() ?? '',
      providerName: json['providerName']?.toString() ?? '',
      providerPhone: json['providerPhone']?.toString(),
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      isFavorited: json['isFavorited'] == true,
      activeEquipmentCount:
          (json['activeEquipmentCount'] as num?)?.toInt() ?? 0,
      activeChemicalCount:
          (json['activeChemicalCount'] as num?)?.toInt() ?? 0,
      details: json['details'] is Map<String, dynamic>
          ? ResourceDetailDTO.fromJson(json['details'] as Map<String, dynamic>)
          : null,
      images: (json['images'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(ResourceImageDTO.fromJson)
              .toList() ??
          const [],
      upcomingSlots: (json['upcomingSlots'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(ResourceAvailableSlotDTO.fromJson)
              .toList() ??
          const [],
    );
  }

  BookingItem toBookingItem() {
    final isDarkroom = spaceType.trim().toUpperCase() == 'DARKROOM';
    final defaultImg = isDarkroom
        ? 'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?w=800&auto=format&fit=crop&q=80'
        : 'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=800&auto=format&fit=crop&q=80';

    final allPreviews = images
        .map((img) => img.imageUrl.trim())
        .where((url) => url.isNotEmpty)
        .toList();
    if (allPreviews.isEmpty) {
      allPreviews.add(defaultImg);
    }

    List<String> parsedAmenities = [];
    if (details != null) {
      if (details!.amenitiesList.isNotEmpty) {
        parsedAmenities = List<String>.from(details!.amenitiesList);
      } else if (details!.amenities.isNotEmpty) {
        parsedAmenities = ResourceDetailDTO.parseStringList(details!.amenities);
      }
    }
    if (parsedAmenities.isEmpty) {
      parsedAmenities = isDarkroom
          ? [
              appTr('Máy rọi Enlarger', 'Enlarger'),
              appTr('Hóa chất chuẩn', 'Standard chemicals'),
              appTr('Đèn an toàn', 'Safelight'),
            ]
          : [
              appTr('Đèn Studio chuyên dụng', 'Professional studio lighting'),
              appTr('Điều hòa', 'Air conditioning'),
              appTr('Wifi tốc độ cao', 'High-speed Wi-Fi'),
            ];
    }

    double resolvedPrice = hourlyRate;
    if (resolvedPrice <= 0 && upcomingSlots.isNotEmpty) {
      resolvedPrice = upcomingSlots.first.price;
    }
    if (resolvedPrice <= 0) {
      resolvedPrice = isDarkroom ? 180000 : 250000;
    }

    final cleanDesc = description?.trim() ?? '';
    final locationParts = <String>[
      if (address.trim().isNotEmpty) address.trim(),
      if (district != null &&
          district!.trim().isNotEmpty &&
          !address.toLowerCase().contains(district!.trim().toLowerCase()))
        district!.trim(),
      if (city != null &&
          city!.trim().isNotEmpty &&
          !address.toLowerCase().contains(city!.trim().toLowerCase()))
        city!.trim(),
    ];
    final fullLocation = locationParts.isNotEmpty
        ? locationParts.join(', ')
        : appTr('Hồ Chí Minh, Việt Nam', 'Ho Chi Minh City, Vietnam');

    return BookingItem(
      id: spaceId,
      name: name.trim().isNotEmpty
          ? name.trim()
          : (isDarkroom
              ? appTr('Phòng tối tiêu chuẩn', 'Standard Darkroom')
              : appTr('Studio tiêu chuẩn', 'Standard Studio')),
      category: isDarkroom ? BookingCategory.darkroom : BookingCategory.studio,
      location: fullLocation,
      pricePerHour: resolvedPrice,
      rating: averageRating,
      reviewCount: reviewCount,
      imageUrl: allPreviews.first,
      description: cleanDesc.isNotEmpty
          ? cleanDesc
          : (details?.artisticStyle.isNotEmpty == true
              ? appTr(
                  'Phong cách: ${details!.artisticStyle}. ${details!.usagePolicies}',
                  'Style: ${details!.artisticStyle}. ${details!.usagePolicies}',
                )
              : appTr(
                  'Không gian chuyên nghiệp dành cho nghệ sĩ nhiếp ảnh film.',
                  'Professional space for film photography artists.',
                )),
      amenities: parsedAmenities,
      previewImages: allPreviews,
      isFavorite: isFavorited,
      capacity: capacity > 0 ? capacity : 1,
      providerName: providerName,
      floorNumber: floorNumber,
      hasElevator: hasElevator,
      minBookingHours: minBookingHours,
      securityDeposit: securityDeposit,
      cleaningFee: cleaningFee,
      lengthM: details?.lengthM ?? 0,
      widthM: details?.widthM ?? 0,
      heightM: details?.heightM ?? 0,
      artisticStyle: details?.artisticStyle ?? '',
      supportedProcesses: details?.supportedProcesses ?? '',
      hasNaturalLight: details?.hasNaturalLight ?? false,
      hasBlackoutCurtains: details?.hasBlackoutCurtains ?? false,
      backdropTypes: details?.backdropTypes ?? '',
      powerCapacityAmps: details?.powerCapacityAmps,
      hasThreePhasePower: details?.hasThreePhasePower ?? false,
      hasMakeupRoom: details?.hasMakeupRoom ?? false,
      supportedFilmFormats: details?.supportedFilmFormats ?? '',
      isTotalLightTight: details?.isTotalLightTight ?? false,
      safelightTypes: details?.safelightTypes ?? '',
      enlargerStationCount: details?.enlargerStationCount ?? 0,
      waterSupplyDetails: details?.waterSupplyDetails ?? '',
      hasTempControlledWater: details?.hasTempControlledWater ?? false,
      chemicalPolicy: details?.chemicalPolicy ?? '',
      safetyEquipment: details?.safetyEquipment ?? '',
      lightingConditions: details?.lightingConditions ?? '',
      ventilationDetails: details?.ventilationDetails ?? '',
      acousticDetails: details?.acousticDetails ?? '',
      operatingHours: details?.operatingHours ?? '',
      operatingHoursSchedule: details?.operatingHoursSchedule ?? const {},
      usagePolicies: details?.usagePolicies ?? '',
      availableSlots: upcomingSlots
          .map(
            (s) => {
              'availabilityId': s.availabilityId,
              'startAt': s.startAt?.toIso8601String(),
              'endAt': s.endAt?.toIso8601String(),
              'price': s.price,
            },
          )
          .toList(),
    );
  }
}

/// DTO cho GET /api/photographer/spaces/compare
class PhotographerSpaceCompareResponseDTO {
  final String spaceType;
  final List<PhotographerSpaceDetailResponseDTO> spaces;

  const PhotographerSpaceCompareResponseDTO({
    required this.spaceType,
    this.spaces = const [],
  });

  factory PhotographerSpaceCompareResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return PhotographerSpaceCompareResponseDTO(
      spaceType: json['spaceType']?.toString() ?? 'STUDIO',
      spaces: (json['spaces'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(PhotographerSpaceDetailResponseDTO.fromJson)
              .toList() ??
          const [],
    );
  }
}

/// DTO cho GET /api/photographer/payments
class PhotographerPaymentHistoryResponseDTO {
  final String transactionId;
  final String orderId;
  final String orderType;
  final String orderStatus;
  final String transactionType;
  final double amount;
  final String? paymentMethod;
  final String? gatewayName;
  final String? transactionCode;
  final String status;
  final DateTime? paidAt;
  final DateTime createdAt;

  const PhotographerPaymentHistoryResponseDTO({
    required this.transactionId,
    required this.orderId,
    required this.orderType,
    required this.orderStatus,
    required this.transactionType,
    required this.amount,
    this.paymentMethod,
    this.gatewayName,
    this.transactionCode,
    required this.status,
    this.paidAt,
    required this.createdAt,
  });

  factory PhotographerPaymentHistoryResponseDTO.fromJson(
    Map<String, dynamic> json,
  ) {
    return PhotographerPaymentHistoryResponseDTO(
      transactionId: json['transactionId']?.toString() ?? '',
      orderId: json['orderId']?.toString() ?? '',
      orderType: json['orderType']?.toString() ?? '',
      orderStatus: json['orderStatus']?.toString() ?? '',
      transactionType: json['transactionType']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: json['paymentMethod']?.toString(),
      gatewayName: json['gatewayName']?.toString(),
      transactionCode: json['transactionCode']?.toString(),
      status: json['status']?.toString() ?? '',
      paidAt: TimezoneUtils.parseUtcIsoDate(json['paidAt']?.toString()),
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
              DateTime.now().toUtc(),
    );
  }
}
