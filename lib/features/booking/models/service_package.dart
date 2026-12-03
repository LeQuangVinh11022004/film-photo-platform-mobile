import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'booking_api_models.dart';

class ServicePackage {
  final String id;
  final String name;
  final String category;
  final double price;
  final String durationText;
  final String description;
  final List<String> includes;
  final String imageUrl;
  final bool isPopular;
  final String providerName;
  final int usesPerMonth;
  final int validityMonths;
  final List<PhotographerServicePackageItemResponseDTO> rawItems;

  ServicePackage({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.durationText,
    required this.description,
    required this.includes,
    required this.imageUrl,
    this.isPopular = false,
    this.providerName = '',
    this.usesPerMonth = 1,
    this.validityMonths = 1,
    this.rawItems = const [],
  });

  factory ServicePackage.fromDto(PhotographerServicePackageResponseDTO dto) {
    final hasDarkroom = dto.items.any(
      (i) => i.componentType.toUpperCase() == 'DARKROOM',
    );
    final defaultImage = hasDarkroom
        ? 'https://images.unsplash.com/photo-1516035069371-29a1b244cc32?w=800&auto=format&fit=crop&q=80'
        : 'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=800&auto=format&fit=crop&q=80';

    final includesList = dto.items.map((item) {
      final durationStr = item.includedDurationMinutes != null
          ? appTr(
              ' (${item.includedDurationMinutes} phút)',
              ' (${item.includedDurationMinutes} mins)',
            )
          : '';
      final chemStr = item.includedChemicalQuantity != null
          ? appTr(
              ' (${item.includedChemicalQuantity} đv)',
              ' (${item.includedChemicalQuantity} units)',
            )
          : '';
      final qtyStr = item.quantity > 1 ? ' x${item.quantity}' : '';
      final roomLabel = (item.availableResources != null &&
              item.availableResources!.length > 1)
          ? appTr(
              '${item.resourceName} (+${item.availableResources!.length - 1} phòng)',
              '${item.resourceName} (+${item.availableResources!.length - 1} rooms)',
            )
          : item.resourceName;
      return appTr(
        'Bước ${item.stepOrder}: [${item.componentType}] $roomLabel$qtyStr$durationStr$chemStr',
        'Step ${item.stepOrder}: [${item.componentType}] $roomLabel$qtyStr$durationStr$chemStr',
      );
    }).toList();

    return ServicePackage(
      id: dto.packageId,
      name: dto.name,
      category: dto.providerName.isNotEmpty
          ? dto.providerName
          : (hasDarkroom
                ? appTr('Gói Phòng Tối & Thiết Bị', 'Darkroom & Equipment Package')
                : appTr('Gói Studio & Thiết Bị', 'Studio & Equipment Package')),
      price: dto.price,
      durationText: appTr(
        '${dto.usesPerMonth} lượt/tháng • ${dto.validityMonths} tháng',
        '${dto.usesPerMonth} uses/mo • ${dto.validityMonths} mos',
      ),
      description: (dto.description != null && dto.description!.isNotEmpty)
          ? dto.description!
          : appTr(
              'Gói dịch vụ combo chính hãng từ ${dto.providerName}.',
              'Official combo service package from ${dto.providerName}.',
            ),
      includes: includesList.isNotEmpty
          ? includesList
          : [
              appTr(
                'Sử dụng dịch vụ theo cấu hình gói (${dto.usesPerMonth} lượt/tháng)',
                'Use services per package configuration (${dto.usesPerMonth} uses/mo)',
              ),
            ],
      imageUrl: defaultImage,
      isPopular: dto.usesPerMonth >= 2,
      providerName: dto.providerName,
      usesPerMonth: dto.usesPerMonth,
      validityMonths: dto.validityMonths,
      rawItems: dto.items,
    );
  }
}
