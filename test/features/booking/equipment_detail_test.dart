import 'dart:convert';
import 'dart:io';

import 'package:film_photography_platform/core/network/api_client.dart';
import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/models/booking_item.dart';
import 'package:film_photography_platform/features/booking/presentation/equipment_detail_screen.dart';
import 'package:film_photography_platform/features/booking/services/booking_api_service.dart';
import 'package:film_photography_platform/features/booking/widgets/equipment_detail_specs_and_desc_section.dart';
import 'package:film_photography_platform/features/booking/widgets/space_detail_rentals_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BookingItem _makeItem(BookingCategory category, {String? parentSpaceId}) {
  return BookingItem(
    id: '40000000-0000-0000-0000-000000000001',
    name: 'Leica M6 Classic',
    category: category,
    location: 'Thuộc: Studio Film A',
    pricePerHour: 150000,
    rating: 0,
    imageUrl: '',
    description: 'Mô tả ban đầu',
    amenities: const ['Camera'],
    previewImages: const [''],
    parentSpaceId: parentSpaceId,
    parentSpaceType: category == BookingCategory.equipment ? 'STUDIO' : null,
    parentSpaceName: category == BookingCategory.equipment ? 'Studio Film A' : null,
  );
}

void main() {
  group('BookingItem.detailRoute routing', () {
    test('routes studio and darkroom to /detail and equipment to /equipment-detail', () {
      expect(_makeItem(BookingCategory.studio).detailRoute, '/detail');
      expect(_makeItem(BookingCategory.darkroom).detailRoute, '/detail');
      expect(_makeItem(BookingCategory.equipment).detailRoute, '/equipment-detail');
    });
  });

  group('EquipmentDetailSpecsAndDescSection.parseSpecifications', () {
    test('parses JSON object with known and custom keys', () {
      final specs = EquipmentDetailSpecsAndDescSection.parseSpecifications(
        jsonEncode({
          'brand': 'Leica',
          'filmFormat': '35mm',
          'mount': 'M-Mount',
          'customSpec': 'Brass body',
        }),
      );

      expect(specs.length, 4);
      expect(specs[0].label, 'Thương hiệu');
      expect(specs[0].value, 'Leica');
      expect(specs[1].label, 'Định dạng film');
      expect(specs[1].value, '35mm');
      expect(specs[2].label, 'Ngàm ống kính');
      expect(specs[2].value, 'M-Mount');
      expect(specs[3].label, 'Custom Spec');
      expect(specs[3].value, 'Brass body');
    });

    test('handles plain text and empty json gracefully', () {
      expect(EquipmentDetailSpecsAndDescSection.parseSpecifications(null), isEmpty);
      expect(EquipmentDetailSpecsAndDescSection.parseSpecifications('{}'), isEmpty);

      final plain = EquipmentDetailSpecsAndDescSection.parseSpecifications(
        'Ngàm FD, tốc độ 1/1000s',
      );
      expect(plain.length, 1);
      expect(plain.first.value, 'Ngàm FD, tốc độ 1/1000s');
    });
  });

  testWidgets('SpaceDetailRentalsSection triggers onEquipmentTap when equipment card is tapped',
      (tester) async {
    PhotographerEquipmentResponseDTO? tappedEquipment;
    final sampleEq = PhotographerEquipmentResponseDTO(
      equipmentId: '40000000-0000-0000-0000-000000000001',
      equipmentUnitId: '41000000-0000-0000-0000-000000000001',
      spaceId: '20000000-0000-0000-0000-000000000001',
      spaceType: 'STUDIO',
      equipmentType: 'CAMERA',
      name: 'Hasselblad 500C/M',
      category: 'Medium Format',
      rentalPrice: 350000,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SpaceDetailRentalsSection(
              resolvedSpaceType: 'STUDIO',
              spaceEquipment: [sampleEq],
              darkroomChemicals: const [],
              onEquipmentTap: (eq) => tappedEquipment = eq,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Hasselblad 500C/M'), findsOneWidget);
    await tester.tap(find.text('Hasselblad 500C/M'));
    await tester.pump();

    expect(tappedEquipment?.equipmentId, sampleEq.equipmentId);
  });

  group('EquipmentDetailScreen & API integration', () {
    late HttpServer server;
    late String originalBaseUrl;
    HttpOverrides? originalHttpOverrides;
    final requestedPaths = <String>[];

    setUpAll(() async {
      originalHttpOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      originalBaseUrl = ApiClient().baseUrl;
      ApiClient().baseUrl = 'http://127.0.0.1:${server.port}';

      server.listen((request) async {
        final path = request.uri.path;
        requestedPaths.add(path);
        await request.drain<void>();
        request.response.headers.contentType = ContentType.json;

        if (path ==
            '/api/photographer/spaces/20000000-0000-0000-0000-000000000001/equipment') {
          request.response.statusCode = 200;
          request.response.write(jsonEncode({
            'page': 1,
            'pageSize': 50,
            'totalCount': 2,
            'totalPages': 1,
            'items': [
              {
                'equipmentId': '40000000-0000-0000-0000-000000000001',
                'equipmentUnitId': '41000000-0000-0000-0000-000000000001',
                'spaceId': '20000000-0000-0000-0000-000000000001',
                'spaceType': 'STUDIO',
                'equipmentType': 'CAMERA',
                'name': 'Leica M6 TTL API',
                'category': 'Máy ảnh Rangefinder',
                'variant': '0.72x Black Chrome',
                'description': 'Máy ảnh film 35mm đo sáng TTL chính xác.',
                'specificationsJson': jsonEncode({
                  'brand': 'Leica',
                  'filmFormat': '35mm',
                  'mount': 'Leica M',
                }),
                'imageUrl': '',
                'rentalPrice': 220000,
              },
              {
                'equipmentId': '40000000-0000-0000-0000-000000000002',
                'equipmentUnitId': '41000000-0000-0000-0000-000000000002',
                'spaceId': '20000000-0000-0000-0000-000000000001',
                'spaceType': 'STUDIO',
                'equipmentType': 'LENS',
                'name': 'Summicron 50mm f/2',
                'category': 'Ống kính',
                'rentalPrice': 120000,
              },
            ],
          }));
        } else if (path ==
            '/api/photographer/studios/20000000-0000-0000-0000-000000000001') {
          request.response.statusCode = 200;
          request.response.write(jsonEncode({
            'spaceId': '20000000-0000-0000-0000-000000000001',
            'spaceType': 'STUDIO',
            'name': 'Studio Film Saigon',
            'providerUserId': '10000000-0000-0000-0000-000000000001',
            'providerName': 'Saigon Analog Lab',
            'address': '123 Nguyễn Huệ, Q1, TP.HCM',
            'hourlyRate': 300000,
            'dailyRate': 2400000,
            'capacity': 5,
          }));
        } else {
          request.response.statusCode = 404;
          request.response.write(jsonEncode({'message': 'Not found'}));
        }

        await request.response.close();
      });
    });

    setUp(() {
      HttpOverrides.global = null;
      requestedPaths.clear();
    });

    tearDownAll(() async {
      ApiClient().baseUrl = originalBaseUrl;
      HttpOverrides.global = originalHttpOverrides;
      await server.close(force: true);
    });

    test('getEquipmentDetailForSpace returns matched item and sibling list',
        () async {
      final res = await BookingApiService().getEquipmentDetailForSpace(
        spaceId: '20000000-0000-0000-0000-000000000001',
        equipmentId: '40000000-0000-0000-0000-000000000001',
      );

      expect(res.detail, isNotNull);
      expect(res.detail!.name, 'Leica M6 TTL API');
      expect(res.detail!.variant, '0.72x Black Chrome');
      expect(
        res.detail!.equipmentUnitId,
        '41000000-0000-0000-0000-000000000001',
      );
      expect(res.siblings.length, 1);
      expect(res.siblings.first.name, 'Summicron 50mm f/2');
    });

    testWidgets(
      'EquipmentDetailScreen displays API details without availability or rent button',
      (tester) async {
        final equipmentItem = _makeItem(
          BookingCategory.equipment,
          parentSpaceId: '20000000-0000-0000-0000-000000000001',
        );

        await tester.runAsync(() async {
          HttpOverrides.global = null;
          await tester.pumpWidget(
            MaterialApp(
              home: EquipmentDetailScreen(item: equipmentItem),
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));

        expect(
          requestedPaths,
          contains(
            '/api/photographer/spaces/20000000-0000-0000-0000-000000000001/equipment',
          ),
        );
        expect(
          requestedPaths,
          contains(
            '/api/photographer/studios/20000000-0000-0000-0000-000000000001',
          ),
        );
        expect(
          requestedPaths,
          isNot(contains(
            '/api/photographer/equipment/40000000-0000-0000-0000-000000000001/availability',
          )),
        );

        expect(find.text('Leica M6 TTL API'), findsOneWidget);
        expect(find.text('Phiên bản: 0.72x Black Chrome'), findsOneWidget);
        expect(find.text('Sẵn sàng cho thuê'), findsOneWidget);
        expect(find.textContaining('SL: null'), findsNothing);
        expect(find.text('Thông số kỹ thuật'), findsOneWidget);
        expect(find.text('Leica M'), findsOneWidget);
        expect(find.text('Studio Film Saigon'), findsOneWidget);
        expect(find.text('Summicron 50mm f/2'), findsOneWidget);
        expect(find.textContaining('Lịch trống khả dụng'), findsNothing);
        expect(find.text('Đặt thuê ngay'), findsNothing);
      },
    );
  });
}
