import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../../features/booking/services/nominatim_geocoding_service.dart';

enum DeviceLocationStatus {
  success,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  failed,
}

class DeviceLocationResult {
  final DeviceLocationStatus status;
  final String? locationLabel;

  const DeviceLocationResult({
    required this.status,
    this.locationLabel,
  });

  bool get isSuccess =>
      status == DeviceLocationStatus.success &&
      locationLabel != null &&
      locationLabel!.trim().isNotEmpty;
}

/// Service lấy vị trí GPS của thiết bị, reverse-geocode sang tên Tỉnh/Thành phố
/// theo danh sách 34 tỉnh/thành Việt Nam sau sáp nhập (Nghị quyết 202/2025/QH15),
/// và hỗ trợ so khớp địa chỉ item với vị trí hiện tại của người dùng.
class DeviceLocationService {
  static final DeviceLocationService _instance =
      DeviceLocationService._internal();
  factory DeviceLocationService() => _instance;
  DeviceLocationService._internal();

  /// Danh sách chính thức 34 tỉnh, thành phố trực thuộc Trung ương sau sáp nhập 2025
  /// (6 thành phố trực thuộc Trung ương + 28 tỉnh).
  static const List<String> vietnamMergedLocations = [
    // 6 Thành phố trực thuộc Trung ương
    'Hồ Chí Minh, Việt Nam',
    'Hà Nội, Việt Nam',
    'Đà Nẵng, Việt Nam',
    'Hải Phòng, Việt Nam',
    'Cần Thơ, Việt Nam',
    'Huế, Việt Nam',
    // 28 Tỉnh (sắp xếp theo bảng chữ cái)
    'An Giang, Việt Nam',
    'Bắc Ninh, Việt Nam',
    'Cà Mau, Việt Nam',
    'Cao Bằng, Việt Nam',
    'Đắk Lắk, Việt Nam',
    'Điện Biên, Việt Nam',
    'Đồng Nai, Việt Nam',
    'Đồng Tháp, Việt Nam',
    'Gia Lai, Việt Nam',
    'Hà Tĩnh, Việt Nam',
    'Hưng Yên, Việt Nam',
    'Khánh Hòa, Việt Nam',
    'Lai Châu, Việt Nam',
    'Lâm Đồng, Việt Nam',
    'Lạng Sơn, Việt Nam',
    'Lào Cai, Việt Nam',
    'Nghệ An, Việt Nam',
    'Ninh Bình, Việt Nam',
    'Phú Thọ, Việt Nam',
    'Quảng Ngãi, Việt Nam',
    'Quảng Ninh, Việt Nam',
    'Quảng Trị, Việt Nam',
    'Sơn La, Việt Nam',
    'Tây Ninh, Việt Nam',
    'Thái Nguyên, Việt Nam',
    'Thanh Hóa, Việt Nam',
    'Tuyên Quang, Việt Nam',
    'Vĩnh Long, Việt Nam',
  ];

  /// Bảng ánh xạ từ tên tỉnh/thành cũ (hoặc viết tắt) sang tên 34 tỉnh/thành sau sáp nhập.
  static const Map<String, String> _mergedProvinceMapping = {
    // 6 Thành phố
    'ho chi minh': 'Hồ Chí Minh, Việt Nam',
    'hcm': 'Hồ Chí Minh, Việt Nam',
    'tp hcm': 'Hồ Chí Minh, Việt Nam',
    'tphcm': 'Hồ Chí Minh, Việt Nam',
    'sai gon': 'Hồ Chí Minh, Việt Nam',
    'saigon': 'Hồ Chí Minh, Việt Nam',
    'binh duong': 'Hồ Chí Minh, Việt Nam',
    'ba ria - vung tau': 'Hồ Chí Minh, Việt Nam',
    'ba ria vung tau': 'Hồ Chí Minh, Việt Nam',
    'vung tau': 'Hồ Chí Minh, Việt Nam',
    'ha noi': 'Hà Nội, Việt Nam',
    'hanoi': 'Hà Nội, Việt Nam',
    'da nang': 'Đà Nẵng, Việt Nam',
    'danang': 'Đà Nẵng, Việt Nam',
    'quang nam': 'Đà Nẵng, Việt Nam',
    'hai phong': 'Hải Phòng, Việt Nam',
    'haiphong': 'Hải Phòng, Việt Nam',
    'hai duong': 'Hải Phòng, Việt Nam',
    'can tho': 'Cần Thơ, Việt Nam',
    'cantho': 'Cần Thơ, Việt Nam',
    'hau giang': 'Cần Thơ, Việt Nam',
    'soc trang': 'Cần Thơ, Việt Nam',
    'hue': 'Huế, Việt Nam',
    'thua thien hue': 'Huế, Việt Nam',
    'thua thien - hue': 'Huế, Việt Nam',

    // 28 Tỉnh (bao gồm các tỉnh cũ đã sáp nhập)
    'an giang': 'An Giang, Việt Nam',
    'kien giang': 'An Giang, Việt Nam',
    'bac ninh': 'Bắc Ninh, Việt Nam',
    'bac giang': 'Bắc Ninh, Việt Nam',
    'ca mau': 'Cà Mau, Việt Nam',
    'bac lieu': 'Cà Mau, Việt Nam',
    'cao bang': 'Cao Bằng, Việt Nam',
    'dak lak': 'Đắk Lắk, Việt Nam',
    'dac lac': 'Đắk Lắk, Việt Nam',
    'phu yen': 'Đắk Lắk, Việt Nam',
    'dien bien': 'Điện Biên, Việt Nam',
    'dong nai': 'Đồng Nai, Việt Nam',
    'binh phuoc': 'Đồng Nai, Việt Nam',
    'dong thap': 'Đồng Tháp, Việt Nam',
    'tien giang': 'Đồng Tháp, Việt Nam',
    'gia lai': 'Gia Lai, Việt Nam',
    'binh dinh': 'Gia Lai, Việt Nam',
    'ha tinh': 'Hà Tĩnh, Việt Nam',
    'hung yen': 'Hưng Yên, Việt Nam',
    'thai binh': 'Hưng Yên, Việt Nam',
    'khanh hoa': 'Khánh Hòa, Việt Nam',
    'ninh thuan': 'Khánh Hòa, Việt Nam',
    'lai chau': 'Lai Châu, Việt Nam',
    'lam dong': 'Lâm Đồng, Việt Nam',
    'dak nong': 'Lâm Đồng, Việt Nam',
    'binh thuan': 'Lâm Đồng, Việt Nam',
    'lang son': 'Lạng Sơn, Việt Nam',
    'lao cai': 'Lào Cai, Việt Nam',
    'yen bai': 'Lào Cai, Việt Nam',
    'nghe an': 'Nghệ An, Việt Nam',
    'ninh binh': 'Ninh Bình, Việt Nam',
    'ha nam': 'Ninh Bình, Việt Nam',
    'nam dinh': 'Ninh Bình, Việt Nam',
    'phu tho': 'Phú Thọ, Việt Nam',
    'vinh phuc': 'Phú Thọ, Việt Nam',
    'hoa binh': 'Phú Thọ, Việt Nam',
    'quang ngai': 'Quảng Ngãi, Việt Nam',
    'kon tum': 'Quảng Ngãi, Việt Nam',
    'quang ninh': 'Quảng Ninh, Việt Nam',
    'quang tri': 'Quảng Trị, Việt Nam',
    'quang binh': 'Quảng Trị, Việt Nam',
    'son la': 'Sơn La, Việt Nam',
    'tay ninh': 'Tây Ninh, Việt Nam',
    'long an': 'Tây Ninh, Việt Nam',
    'thai nguyen': 'Thái Nguyên, Việt Nam',
    'bac kan': 'Thái Nguyên, Việt Nam',
    'thanh hoa': 'Thanh Hóa, Việt Nam',
    'tuyen quang': 'Tuyên Quang, Việt Nam',
    'ha giang': 'Tuyên Quang, Việt Nam',
    'vinh long': 'Vĩnh Long, Việt Nam',
    'ben tre': 'Vĩnh Long, Việt Nam',
    'tra vinh': 'Vĩnh Long, Việt Nam',
  };

  /// Xin quyền (nếu cần), lấy tọa độ thiết bị và trả về tên Tỉnh / Thành phố.
  Future<DeviceLocationResult> detectCurrentCity() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const DeviceLocationResult(
          status: DeviceLocationStatus.serviceDisabled,
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const DeviceLocationResult(
          status: DeviceLocationStatus.permissionDenied,
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const DeviceLocationResult(
          status: DeviceLocationStatus.permissionDeniedForever,
        );
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 10),
          ),
        );
      } catch (e) {
        debugPrint('getCurrentPosition fallback to lastKnown: $e');
        position = await Geolocator.getLastKnownPosition();
      }

      if (position == null) {
        return const DeviceLocationResult(status: DeviceLocationStatus.failed);
      }

      final reversed = await NominatimGeocodingService.reverseGeocodeCity(
        position.latitude,
        position.longitude,
      );
      if (reversed == null) {
        return const DeviceLocationResult(status: DeviceLocationStatus.failed);
      }

      final formatted = formatCityProvinceLabel(
        reversed.cityOrProvince,
        country: reversed.country,
      );
      return DeviceLocationResult(
        status: DeviceLocationStatus.success,
        locationLabel: formatted,
      );
    } catch (e) {
      debugPrint('DeviceLocationService.detectCurrentCity error: $e');
      return const DeviceLocationResult(status: DeviceLocationStatus.failed);
    }
  }

  /// Chuẩn hóa tên tỉnh/thành phố trả về từ reverse-geocoding sang định dạng
  /// 34 tỉnh/thành sau sáp nhập (VD: "Bình Dương" -> "Hồ Chí Minh, Việt Nam").
  static String formatCityProvinceLabel(
    String rawCityOrProvince, {
    String country = 'Việt Nam',
  }) {
    var cleaned = rawCityOrProvince.trim();
    cleaned = cleaned.replaceFirst(
      RegExp(
        r'^(thành phố|thanh pho|tp\.?\s*|tỉnh|tinh|city of)\s+',
        caseSensitive: false,
      ),
      '',
    );
    cleaned = cleaned.replaceFirst(
      RegExp(r'\s+(city|province)$', caseSensitive: false),
      '',
    );
    cleaned = cleaned.trim();

    final normalized = stripVietnameseDiacritics(cleaned);
    final mapped = _mergedProvinceMapping[normalized];
    if (mapped != null) {
      return mapped;
    }

    final countryNorm = stripVietnameseDiacritics(country);
    final resolvedCountry = (countryNorm == 'viet nam' ||
            countryNorm == 'vietnam' ||
            country.trim().isEmpty)
        ? 'Việt Nam'
        : country.trim();

    if (cleaned.isEmpty) return 'Hồ Chí Minh, Việt Nam';
    return '$cleaned, $resolvedCountry';
  }

  /// Kiểm tra địa chỉ [itemAddress] có thuộc tỉnh/thành phố [selectedLocation] không
  /// (hỗ trợ cả tên mới sau sáp nhập lẫn tên tỉnh cũ trước sáp nhập).
  static bool matchesLocation(String itemAddress, String selectedLocation) {
    final addrNorm = stripVietnameseDiacritics(itemAddress);
    final locNorm = stripVietnameseDiacritics(selectedLocation);
    if (addrNorm.isEmpty || locNorm.isEmpty) return false;

    final cityPart = _extractPrimaryCityName(locNorm);
    if (cityPart.isEmpty) return false;

    final aliases = _aliasesForCity(cityPart);
    for (final alias in aliases) {
      if (_containsLocationToken(addrNorm, alias)) {
        return true;
      }
    }
    return false;
  }

  static String _extractPrimaryCityName(String normalizedLocation) {
    var firstSegment = normalizedLocation.split(',').first.trim();
    firstSegment = firstSegment.replaceFirst(
      RegExp(r'^(thanh pho|tp\.?\s*|tinh|city of)\s+'),
      '',
    );
    firstSegment = firstSegment.replaceFirst(RegExp(r'\s+(city|province)$'), '');
    return firstSegment.trim();
  }

  static List<String> _aliasesForCity(String normalizedCity) {
    switch (normalizedCity) {
      case 'ho chi minh':
      case 'hcm':
      case 'tphcm':
      case 'tp hcm':
      case 'sai gon':
      case 'saigon':
        return const [
          'ho chi minh',
          'tphcm',
          'tp hcm',
          'tp.hcm',
          'hcm',
          'sai gon',
          'saigon',
          'thu duc',
          'binh duong',
          'thu dau mot',
          'ba ria',
          'vung tau',
        ];
      case 'ha noi':
      case 'hanoi':
        return const ['ha noi', 'hanoi'];
      case 'da nang':
      case 'danang':
        return const ['da nang', 'danang', 'quang nam', 'hoi an', 'tam ky'];
      case 'hai phong':
      case 'haiphong':
        return const ['hai phong', 'haiphong', 'hai duong'];
      case 'can tho':
      case 'cantho':
        return const ['can tho', 'cantho', 'hau giang', 'soc trang'];
      case 'hue':
      case 'thua thien hue':
        return const ['thua thien hue', 'hue'];
      case 'an giang':
        return const ['an giang', 'kien giang', 'phu quoc', 'rach gia'];
      case 'bac ninh':
        return const ['bac ninh', 'bac giang'];
      case 'ca mau':
        return const ['ca mau', 'bac lieu'];
      case 'dak lak':
        return const ['dak lak', 'dac lac', 'buon ma thuot', 'phu yen', 'tuy hoa'];
      case 'dong nai':
        return const ['dong nai', 'bien hoa', 'binh phuoc'];
      case 'dong thap':
        return const ['dong thap', 'tien giang', 'my tho'];
      case 'gia lai':
        return const ['gia lai', 'pleiku', 'binh dinh', 'quy nhon'];
      case 'hung yen':
        return const ['hung yen', 'thai binh'];
      case 'khanh hoa':
        return const ['khanh hoa', 'nha trang', 'ninh thuan', 'phan rang'];
      case 'lam dong':
        return const [
          'lam dong',
          'da lat',
          'dalat',
          'dak nong',
          'binh thuan',
          'phan thiet',
        ];
      case 'lao cai':
        return const ['lao cai', 'sa pa', 'sapa', 'yen bai'];
      case 'ninh binh':
        return const ['ninh binh', 'ha nam', 'nam dinh'];
      case 'phu tho':
        return const ['phu tho', 'vinh phuc', 'hoa binh'];
      case 'quang ngai':
        return const ['quang ngai', 'kon tum'];
      case 'quang tri':
        return const ['quang tri', 'quang binh', 'dong hoi'];
      case 'tay ninh':
        return const ['tay ninh', 'long an'];
      case 'thai nguyen':
        return const ['thai nguyen', 'bac kan'];
      case 'tuyen quang':
        return const ['tuyen quang', 'ha giang'];
      case 'vinh long':
        return const ['vinh long', 'ben tre', 'tra vinh'];
      default:
        final compact = normalizedCity.replaceAll(' ', '');
        return compact != normalizedCity
            ? [normalizedCity, compact]
            : [normalizedCity];
    }
  }

  static bool _containsLocationToken(String haystack, String needle) {
    if (needle.isEmpty) return false;
    final escaped = RegExp.escape(needle);
    final pattern = RegExp('(^|[^a-z0-9])$escaped(\$|[^a-z0-9])');
    return pattern.hasMatch(haystack);
  }

  /// Loại bỏ dấu tiếng Việt và chuyển về chữ thường để so khớp địa chỉ chính xác.
  static String stripVietnameseDiacritics(String input) {
    var s = input.toLowerCase();
    const replacements = <String, String>{
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
    };
    final buffer = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      buffer.write(replacements[ch] ?? ch);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
