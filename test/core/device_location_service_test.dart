import 'package:film_photography_platform/core/services/device_location_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DeviceLocationService.vietnamMergedLocations', () {
    test('contains exactly 34 merged provinces and cities', () {
      expect(DeviceLocationService.vietnamMergedLocations.length, 34);
      expect(
        DeviceLocationService.vietnamMergedLocations.toSet().length,
        34,
      );
    });
  });

  group('DeviceLocationService.formatCityProvinceLabel', () {
    test('normalizes major cities and maps pre-merger provinces', () {
      expect(
        DeviceLocationService.formatCityProvinceLabel('Thành phố Hồ Chí Minh'),
        'Hồ Chí Minh, Việt Nam',
      );
      expect(
        DeviceLocationService.formatCityProvinceLabel('Tỉnh Bình Dương'),
        'Hồ Chí Minh, Việt Nam',
      );
      expect(
        DeviceLocationService.formatCityProvinceLabel('Bà Rịa - Vũng Tàu'),
        'Hồ Chí Minh, Việt Nam',
      );
      expect(
        DeviceLocationService.formatCityProvinceLabel('Tỉnh Quảng Nam'),
        'Đà Nẵng, Việt Nam',
      );
      expect(
        DeviceLocationService.formatCityProvinceLabel('Thành phố Hà Nội'),
        'Hà Nội, Việt Nam',
      );
      expect(
        DeviceLocationService.formatCityProvinceLabel('Tỉnh Bình Định'),
        'Gia Lai, Việt Nam',
      );
    });
  });

  group('DeviceLocationService.matchesLocation', () {
    test('matches Ho Chi Minh including merged provinces', () {
      expect(
        DeviceLocationService.matchesLocation(
          '138 Lê Văn Việt, Thủ Đức, TP.HCM',
          'Hồ Chí Minh, Việt Nam',
        ),
        isTrue,
      );
      expect(
        DeviceLocationService.matchesLocation(
          '12 Đại lộ Bình Dương, Thủ Dầu Một, Bình Dương',
          'Hồ Chí Minh, Việt Nam',
        ),
        isTrue,
      );
      expect(
        DeviceLocationService.matchesLocation(
          '20 Lý Thường Kiệt, Hoàn Kiếm, Hà Nội',
          'Hồ Chí Minh, Việt Nam',
        ),
        isFalse,
      );
    });

    test('matches merged provinces like Da Nang + Quang Nam', () {
      expect(
        DeviceLocationService.matchesLocation(
          '15 Bach Dang, Hai Chau, Da Nang',
          'Đà Nẵng, Việt Nam',
        ),
        isTrue,
      );
      expect(
        DeviceLocationService.matchesLocation(
          '88 Trần Phú, Hội An, Quảng Nam',
          'Đà Nẵng, Việt Nam',
        ),
        isTrue,
      );
    });
  });
}
