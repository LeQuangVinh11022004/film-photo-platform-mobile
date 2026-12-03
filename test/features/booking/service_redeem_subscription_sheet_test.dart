import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/services/booking_api_service.dart';
import 'package:film_photography_platform/features/booking/widgets/service_redeem_subscription_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('changing package room clears the old slot', (tester) async {
    final subscription = PhotographerPackageSubscriptionResponseDTO.fromJson({
      'subscriptionId': 'sub',
      'packageName': 'Combo',
      'items': [
        {'stepOrder': 1, 'componentType': 'STUDIO', 'resourceId': 'room-a'},
      ],
    });
    const roomA = PhotographerPackageResourceOptionDTO(
      resourceId: 'room-a',
      resourceType: 'STUDIO',
      name: 'Room A',
    );
    const roomB = PhotographerPackageResourceOptionDTO(
      resourceId: 'room-b',
      resourceType: 'STUDIO',
      name: 'Room B',
    );
    ProviderSpaceAvailabilityResponseDTO slot(String id) =>
        ProviderSpaceAvailabilityResponseDTO.fromJson({
          'availabilityId': id,
          'availableDate': '2027-01-15',
          'startTime': '09:00:00',
          'endTime': '11:00:00',
        });

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showServiceRedeemSubscriptionSheet(
              context: context,
              subscription: subscription,
              stepNumbers: [1],
              stepResources: {1: [roomA, roomB]},
              stepSlots: {
                1: {
                  'room-a': [slot('slot-a')],
                  'room-b': [slot('slot-b')],
                },
              },
              initialSelectedResourceByStep: {1: 'room-a'},
              initialSelectedAvailabilityByStep: {1: 'slot-a'},
              equipmentIdsByStep: {1: []},
              apiService: BookingApiService(),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<DropdownButtonFormField<String>>(
        find.byKey(const ValueKey('1-room-a')),
      ).initialValue,
      'slot-a',
    );

    await tester.tap(find.text('Room A').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Room B').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<DropdownButtonFormField<String>>(
        find.byKey(const ValueKey('1-room-b')),
      ).initialValue,
      isNull,
    );
    final dropdown = tester.widget<DropdownButton<String>>(find.descendant(
      of: find.byKey(const ValueKey('1-room-b')),
      matching: find.byType(DropdownButton<String>),
    ));
    expect(dropdown.items!.single.value, 'slot-b');
  });

  testWidgets('no available package rooms is shown explicitly', (tester) async {
    final subscription = PhotographerPackageSubscriptionResponseDTO.fromJson({
      'packageName': 'Combo',
      'items': [
        {'stepOrder': 1, 'componentType': 'STUDIO', 'resourceId': 'room-a'},
      ],
    });
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showServiceRedeemSubscriptionSheet(
              context: context,
              subscription: subscription,
              stepNumbers: [1],
              stepResources: {1: []},
              stepSlots: {1: {}},
              initialSelectedResourceByStep: {1: null},
              initialSelectedAvailabilityByStep: {1: null},
              equipmentIdsByStep: {1: []},
              apiService: BookingApiService(),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Hiện không có phòng phù hợp cho bước này.'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
  });
}
