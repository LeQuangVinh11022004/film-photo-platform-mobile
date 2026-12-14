import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'booking_api_models.dart';

enum BookingCategory { studio, darkroom, equipment }

class BookingItem {
  final String id;
  final String name;
  final BookingCategory category;
  final String location;
  final double pricePerHour;
  final double rating;
  final int reviewCount;
  final int bookingCount;
  final String imageUrl;
  final String description;
  final List<String> amenities;
  final List<String> previewImages;
  bool isFavorite;

  // Chi tiết kỹ thuật & tiện ích từ API
  final int capacity;
  final String providerName;
  final double lengthM;
  final double widthM;
  final double heightM;
  final String artisticStyle;
  final String supportedProcesses;
  final String lightingConditions;
  final String ventilationDetails;
  final String acousticDetails;
  final String operatingHours;
  final Map<String, String> operatingHoursSchedule;
  final String usagePolicies;
  final List<Map<String, dynamic>> availableSlots;

  // Khi item là Thiết bị (BookingCategory.equipment), lưu thông tin Space cha để đặt lịch cùng Space
  final String? parentSpaceId;
  final String? parentSpaceType;
  final String? parentSpaceName;

  BookingItem({
    required this.id,
    required this.name,
    required this.category,
    required this.location,
    required this.pricePerHour,
    required this.rating,
    this.reviewCount = 0,
    this.bookingCount = 0,
    required this.imageUrl,
    required this.description,
    required this.amenities,
    required this.previewImages,
    this.isFavorite = false,
    this.capacity = 1,
    this.providerName = '',
    this.lengthM = 0,
    this.widthM = 0,
    this.heightM = 0,
    this.artisticStyle = '',
    this.supportedProcesses = '',
    this.lightingConditions = '',
    this.ventilationDetails = '',
    this.acousticDetails = '',
    this.operatingHours = '',
    this.operatingHoursSchedule = const {},
    this.usagePolicies = '',
    this.availableSlots = const [],
    this.parentSpaceId,
    this.parentSpaceType,
    this.parentSpaceName,
  });

  String get ratingLabel =>
      rating > 0 ? rating.toStringAsFixed(1) : appTr('Chưa rõ', 'N/A');

  /// Điểm độ phổ biến dựa trên lượt đánh giá, điểm đánh giá và lượt đặt.
  double get popularityScore =>
      (reviewCount * 5.0) + (bookingCount * 3.0) + (rating * 2.0);

  BookingItem copyWith({
    double? rating,
    int? reviewCount,
    int? bookingCount,
  }) {
    return BookingItem(
      id: id,
      name: name,
      category: category,
      location: location,
      pricePerHour: pricePerHour,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      bookingCount: bookingCount ?? this.bookingCount,
      imageUrl: imageUrl,
      description: description,
      amenities: amenities,
      previewImages: previewImages,
      isFavorite: isFavorite,
      capacity: capacity,
      providerName: providerName,
      lengthM: lengthM,
      widthM: widthM,
      heightM: heightM,
      artisticStyle: artisticStyle,
      supportedProcesses: supportedProcesses,
      lightingConditions: lightingConditions,
      ventilationDetails: ventilationDetails,
      acousticDetails: acousticDetails,
      operatingHours: operatingHours,
      operatingHoursSchedule: operatingHoursSchedule,
      usagePolicies: usagePolicies,
      availableSlots: availableSlots,
      parentSpaceId: parentSpaceId,
      parentSpaceType: parentSpaceType,
      parentSpaceName: parentSpaceName,
    );
  }

  String get categoryName {
    switch (category) {
      case BookingCategory.studio:
        return appTr('Phòng chụp Studio', 'Photo Studio');
      case BookingCategory.darkroom:
        return appTr('Phòng tối (Darkroom)', 'Darkroom');
      case BookingCategory.equipment:
        return appTr('Trang thiết bị', 'Equipment');
    }
  }

  /// Route màn hình chi tiết tương ứng theo loại item:
  /// - Studio / Darkroom -> `/detail` (SpaceDetailScreen)
  /// - Equipment -> `/equipment-detail` (EquipmentDetailScreen)
  String get detailRoute =>
      category == BookingCategory.equipment ? '/equipment-detail' : '/detail';

  /// Factory parse trực tiếp từ JSON API (GET /api/photographer/studios hoặc darkrooms)
  factory BookingItem.fromJson(Map<String, dynamic> json) {
    final typeStr = (json['resourceType'] ?? '').toString().toLowerCase();
    final isDarkroom = typeStr.contains('darkroom');

    final defaultImg = isDarkroom
        ? 'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?w=800&auto=format&fit=crop&q=80'
        : 'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=800&auto=format&fit=crop&q=80';

    final imagesList = (json['images'] as List<dynamic>?) ?? [];
    String mainImage = defaultImg;
    List<String> previews = [];

    if (imagesList.isNotEmpty) {
      for (var img in imagesList) {
        if (img is Map<String, dynamic> && img['imageUrl'] != null && img['imageUrl'].toString().isNotEmpty) {
          previews.add(img['imageUrl'].toString());
        }
      }
      if (previews.isNotEmpty) {
        mainImage = previews.first;
      }
    }

    if (previews.isEmpty) {
      previews.add(defaultImg);
    }

    // Amenities parsing từ details (dùng chung bộ làm sạch dấu {}, [], ")
    List<String> parsedAmenities = [];
    final details = json['details'] as Map<String, dynamic>?;
    if (details != null && details['amenities'] != null) {
      parsedAmenities = ResourceDetailDTO.parseStringList(details['amenities']);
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

    // Available slots parsing
    final slotsList = (json['availableSlots'] as List<dynamic>?) ?? [];
    double calculatedHourlyRate = (json['hourlyRate'] as num?)?.toDouble() ?? 0.0;
    if (calculatedHourlyRate == 0 && slotsList.isNotEmpty) {
      final firstSlot = slotsList.first;
      if (firstSlot is Map<String, dynamic> && firstSlot['price'] != null) {
        calculatedHourlyRate = (firstSlot['price'] as num).toDouble();
      }
    }

    final String address = json['address'] ?? '';
    final String name = json['name'] ?? '';
    final String description = json['description'] ?? '';

    return BookingItem(
      id: json['resourceId'] ?? '',
      name: name.isNotEmpty
          ? name
          : (isDarkroom
                ? appTr('Phòng tối Film', 'Film Darkroom')
                : appTr('Studio Chụp Ảnh', 'Photo Studio')),
      category: isDarkroom ? BookingCategory.darkroom : BookingCategory.studio,
      location: address.isNotEmpty
          ? address
          : appTr('Hồ Chí Minh, Việt Nam', 'Ho Chi Minh City, Vietnam'),
      pricePerHour: calculatedHourlyRate > 0 ? calculatedHourlyRate : (isDarkroom ? 180000 : 250000),
      rating: 0,
      imageUrl: mainImage,
      description: description.isNotEmpty
          ? description
          : (details != null && details['artisticStyle'] != null && details['artisticStyle'].toString().isNotEmpty
              ? appTr(
                  'Phong cách: ${details['artisticStyle']}. ${details['usagePolicies'] ?? ''}',
                  'Style: ${details['artisticStyle']}. ${details['usagePolicies'] ?? ''}',
                )
              : appTr(
                  'Không gian chuyên nghiệp dành cho nghệ sĩ nhiếp ảnh film.',
                  'Professional space for film photography artists.',
                )),
      amenities: parsedAmenities,
      previewImages: previews,
      isFavorite: false,
      capacity: (json['capacity'] as num?)?.toInt() ?? 1,
      providerName: json['providerName'] ?? '',
      lengthM: (details?['lengthM'] as num?)?.toDouble() ?? 0,
      widthM: (details?['widthM'] as num?)?.toDouble() ?? 0,
      heightM: (details?['heightM'] as num?)?.toDouble() ?? 0,
      artisticStyle: details?['artisticStyle']?.toString() ?? '',
      supportedProcesses: details?['supportedProcesses']?.toString() ?? '',
      lightingConditions: details?['lightingConditions']?.toString() ?? '',
      ventilationDetails: details?['ventilationDetails']?.toString() ?? '',
      acousticDetails: details?['acousticDetails']?.toString() ?? '',
      operatingHours: ResourceDetailDTO.formatOperatingHours(
        details?['operatingHours'],
      ),
      operatingHoursSchedule: ResourceDetailDTO.parseOperatingHoursSchedule(
        details?['operatingHours'],
      ),
      usagePolicies: details?['usagePolicies']?.toString() ?? '',
      availableSlots: slotsList.whereType<Map<String, dynamic>>().toList(),
    );
  }

  /// Chuyển thiết bị của một Studio/Darkroom (GET /api/photographer/spaces/{id}/equipment) thành BookingItem
  factory BookingItem.fromEquipmentDto(
    PhotographerEquipmentResponseDTO dto, {
    required String spaceName,
  }) {
    final price = dto.priceForSelectedSlot ?? dto.rentalPrice ?? 0;
    final description = dto.description?.trim() ?? '';
    final variant = dto.variant?.trim() ?? '';
    const fallbackImg =
        'https://images.unsplash.com/photo-1526170375885-4d8ecf77b99f?w=800&auto=format&fit=crop&q=80';
    final allImages = dto.allImageUrls;
    final resolvedImage = allImages.isNotEmpty ? allImages.first : fallbackImg;
    final resolvedPreviews =
        allImages.isNotEmpty ? allImages : <String>[resolvedImage];

    return BookingItem(
      id: dto.equipmentId,
      name: dto.name.isNotEmpty
          ? dto.name
          : appTr('Thiết bị film', 'Film Equipment'),
      category: BookingCategory.equipment,
      location: spaceName.isNotEmpty
          ? appTr('Thuộc: $spaceName', 'At: $spaceName')
          : appTr('Thiết bị cho thuê', 'Rental Equipment'),
      pricePerHour: price,
      rating: 0,
      imageUrl: resolvedImage,
      description: description.isNotEmpty
          ? description
          : appTr(
              'Thiết bị ${dto.category} cho thuê${variant.isNotEmpty ? ' - $variant' : ''}.',
              '${dto.category} equipment for rent${variant.isNotEmpty ? ' - $variant' : ''}.',
            ),
      amenities: [
        if (dto.category.isNotEmpty) dto.category,
        if (variant.isNotEmpty) variant,
        if (dto.quantityTotal != null)
          appTr('Số lượng: ${dto.quantityTotal}', 'Quantity: ${dto.quantityTotal}'),
      ],
      previewImages: resolvedPreviews,
      parentSpaceId: dto.spaceId.isNotEmpty ? dto.spaceId : null,
      parentSpaceType: dto.spaceType.isNotEmpty ? dto.spaceType : null,
      parentSpaceName: spaceName.isNotEmpty ? spaceName : null,
    );
  }
}
