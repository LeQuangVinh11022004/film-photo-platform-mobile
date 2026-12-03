import 'package:film_photography_platform/features/booking/models/booking_api_models.dart';
import 'package:film_photography_platform/features/booking/widgets/booking_flow_addons_step.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('chemical choices respect stock and can be deselected', (
    tester,
  ) async {
    final chemicals = [
      PhotographerAvailableChemicalResponseDTO.fromJson({
        'chemicalId': 'one',
        'name': 'Developer',
        'stockQuantity': 0.03,
        'stockUnit': 'lít',
        'unitSellingPrice': 100,
      }),
      PhotographerAvailableChemicalResponseDTO.fromJson({
        'chemicalId': 'two',
        'name': 'Fixer',
        'stockQuantity': 5,
        'stockUnit': 'lít',
        'unitSellingPrice': 100000,
      }),
      PhotographerAvailableChemicalResponseDTO.fromJson({
        'chemicalId': 'three',
        'name': 'Unknown',
        'stockQuantity': 2,
        'stockUnit': 'chai',
        'unitSellingPrice': 100,
      }),
    ];
    final selected = <String, int>{};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => BookingFlowAddonsStep(
              itemId: 'room',
              isLoadingEquipment: false,
              hasLoadedLiveEquipment: true,
              liveEquipmentCount: 0,
              availableAddons: const [],
              selectedAddons: const [],
              equipmentAvailabilityCounts: const {},
              availableChemicals: chemicals,
              selectedChemicalQuantities: selected,
              onRefresh: () async {},
              onToggleAddon: (_) {},
              onChemicalQuantityChanged: (id, amount) =>
                  setState(() => selected[id] = amount),
            ),
          ),
        ),
      ),
    );

    await tester.ensureVisible(find.text('30 ml'));
    expect(find.text('30 ml'), findsOneWidget);
    expect(find.textContaining('Tồn: 0.03 lít'), findsOneWidget);
    await tester.tap(find.text('30 ml'));
    await tester.pump();
    expect(selected['one'], 30);
    await tester.tap(find.text('30 ml'));
    await tester.pump();
    expect(selected['one'], 0);

    await tester.ensureVisible(find.text('5000 ml'));
    expect(find.text('100 ml'), findsOneWidget);
    expect(find.text('250 ml'), findsOneWidget);
    expect(find.text('500 ml'), findsOneWidget);
    expect(find.text('1000 ml'), findsOneWidget);
    expect(find.text('2000 ml'), findsOneWidget);
    expect(find.text('5000 ml'), findsOneWidget);
    await tester.tap(find.text('5000 ml'));
    await tester.pump();
    expect(selected['two'], 5000);
    await tester.ensureVisible(find.text('Unknown'));
    expect(find.textContaining('đơn vị tồn kho không hỗ trợ'), findsOneWidget);
    await tester.pumpAndSettle();
  });
}
