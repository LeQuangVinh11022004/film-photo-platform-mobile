import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/primary_button.dart';
import '../models/booking_api_models.dart';
import '../services/booking_api_service.dart';

Future<bool?> showServiceRedeemSubscriptionSheet({
  required BuildContext context,
  required PhotographerPackageSubscriptionResponseDTO subscription,
  required List<int> stepNumbers,
  required Map<int, Map<String, List<ProviderSpaceAvailabilityResponseDTO>>>
  stepSlots,
  required Map<int, List<PhotographerPackageResourceOptionDTO>> stepResources,
  required Map<int, String?> initialSelectedResourceByStep,
  required Map<int, String?> initialSelectedAvailabilityByStep,
  required Map<int, List<String>> equipmentIdsByStep,
  required BookingApiService apiService,
}) {
  final selectedAvailabilityByStep = Map<int, String?>.from(
    initialSelectedAvailabilityByStep,
  );
  final selectedResourceByStep = Map<int, String?>.from(
    initialSelectedResourceByStep,
  );
  bool isSubmitting = false;

  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 28,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.borderColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Đặt Lịch Từ Gói: ${subscription.packageName}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: context.textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Chọn khung giờ trống cho từng bước trong gói (Miễn phí đặt cọc - Trừ 1 lượt dùng).',
                  style: TextStyle(fontSize: 13, color: context.textSecColor),
                ),
                const SizedBox(height: 16),
                ...stepNumbers.map((step) {
                  final stepItems = subscription.items
                      .where((i) => i.stepOrder == step)
                      .toList();
                  final roomItem = stepItems.firstWhere(
                    (i) =>
                        i.componentType.toUpperCase() == 'STUDIO' ||
                        i.componentType.toUpperCase() == 'DARKROOM',
                    orElse: () => stepItems.first,
                  );
                  final resources = stepResources[step] ?? const [];
                  final selectedResource = selectedResourceByStep[step];
                  final slots = stepSlots[step]?[selectedResource] ?? const [];
                  final selectedId = selectedAvailabilityByStep[step];

                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.inputColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bước $step: ${roomItem.componentType}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: context.textColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (resources.isEmpty)
                          const Text(
                            'Hiện không có phòng phù hợp cho bước này.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.error,
                            ),
                          )
                        else ...[
                          DropdownButtonFormField<String>(
                            initialValue: selectedResource,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Chọn phòng',
                            ),
                            items: resources.map((resource) {
                              return DropdownMenuItem<String>(
                                value: resource.resourceId,
                                child: Text(resource.name),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setModalState(() {
                                selectedResourceByStep[step] = value;
                                selectedAvailabilityByStep[step] = null;
                              });
                            },
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (resources.isNotEmpty && slots.isEmpty)
                          Text(
                            equipmentIdsByStep[step]?.isNotEmpty ?? false
                                ? 'Không có khung giờ nào còn đủ phòng và thiết bị cho bước này.'
                                : 'Hiện chưa có khung giờ trống cho phòng này.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.error,
                            ),
                          )
                        else if (slots.isNotEmpty)
                          DropdownButtonFormField<String>(
                            key: ValueKey('$step-$selectedResource'),
                            initialValue: selectedId,
                            isExpanded: true,
                            dropdownColor: context.cardColor,
                            style: TextStyle(
                              fontSize: 13,
                              color: context.textColor,
                            ),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: context.cardColor,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: context.borderColor,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: context.borderColor,
                                ),
                              ),
                            ),
                            items: slots.map((s) {
                              final local = s.localTimeRange;
                              final label = local != null
                                  ? '${local.start.day.toString().padLeft(2, '0')}/${local.start.month.toString().padLeft(2, '0')}/${local.start.year} • '
                                        '${local.start.hour.toString().padLeft(2, '0')}:${local.start.minute.toString().padLeft(2, '0')} - '
                                        '${local.end.hour.toString().padLeft(2, '0')}:${local.end.minute.toString().padLeft(2, '0')}'
                                  : '${s.date} • ${s.startTime} - ${s.endTime}';
                              return DropdownMenuItem<String>(
                                value: s.availabilityId,
                                child: Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: context.textColor,
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setModalState(() {
                                selectedAvailabilityByStep[step] = val;
                              });
                            },
                          ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 12),
                PrimaryButton(
                  text: 'XÁC NHẬN ĐẶT LỊCH THEO GÓI',
                  isLoading: isSubmitting,
                  onPressed: () async {
                    final segments = <PackageBookingSegmentRequestDTO>[];
                    DateTime? prevEnd;
                    int? prevStep;
                    for (final step in stepNumbers) {
                      final availId = selectedAvailabilityByStep[step];
                      if (availId == null || availId.isEmpty) {
                        toastification.show(
                          context: ctx,
                          type: ToastificationType.warning,
                          style: ToastificationStyle.flatColored,
                          title: const Text('Thiếu khung giờ'),
                          description: Text(
                            'Vui lòng chọn khung giờ hợp lệ cho Bước $step.',
                          ),
                          alignment: Alignment.topCenter,
                          autoCloseDuration: const Duration(seconds: 3),
                          showProgressBar: false,
                        );
                        return;
                      }
                      final slotList =
                          stepSlots[step]?[selectedResourceByStep[step]] ??
                          const [];
                      final matchedSlot = slotList
                          .where((s) => s.availabilityId == availId)
                          .firstOrNull;
                      if (matchedSlot != null) {
                        final curRange = matchedSlot.utcTimeRange;
                        if (prevEnd != null &&
                            curRange != null &&
                            curRange.start.isBefore(prevEnd)) {
                          toastification.show(
                            context: ctx,
                            type: ToastificationType.warning,
                            style: ToastificationStyle.flatColored,
                            title: const Text('Thứ tự khung giờ chưa hợp lệ'),
                            description: Text(
                              'Bước $step phải bắt đầu sau khi Bước $prevStep kết thúc.',
                            ),
                            alignment: Alignment.topCenter,
                            autoCloseDuration: const Duration(seconds: 4),
                            showProgressBar: false,
                          );
                          return;
                        }
                        if (curRange != null) {
                          prevEnd = curRange.end;
                          prevStep = step;
                        }
                      }
                      segments.add(
                        PackageBookingSegmentRequestDTO(
                          stepOrder: step,
                          availabilityId: availId,
                          equipmentIds: equipmentIdsByStep[step] ?? const [],
                        ),
                      );
                    }

                    setModalState(() => isSubmitting = true);
                    final result = await apiService.createPackageBooking(
                      subscriptionId: subscription.subscriptionId,
                      segments: segments,
                    );
                    if (!ctx.mounted) return;
                    setModalState(() => isSubmitting = false);

                    if (result['success'] == true) {
                      Navigator.pop(ctx, true);
                    } else {
                      toastification.show(
                        context: ctx,
                        type: ToastificationType.error,
                        style: ToastificationStyle.flatColored,
                        title: const Text('Đặt lịch theo gói thất bại'),
                        description: Text(
                          result['message']?.toString() ??
                              'Không thể tạo đơn đặt lịch theo gói.',
                        ),
                        alignment: Alignment.topCenter,
                        autoCloseDuration: const Duration(seconds: 4),
                        showProgressBar: false,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
