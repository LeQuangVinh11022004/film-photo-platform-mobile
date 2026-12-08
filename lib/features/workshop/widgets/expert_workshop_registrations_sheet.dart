import 'dart:math' as math;

import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../models/workshop_api_models.dart';

class WorkshopRegistrationsSheet extends StatelessWidget {
  final String workshopTitle;
  final List<WorkshopRegistrationResponseDTO>? registrations;

  const WorkshopRegistrationsSheet({
    super.key,
    required this.workshopTitle,
    required this.registrations,
  });

  static Future<void> show({
    required BuildContext context,
    required String workshopTitle,
    required List<WorkshopRegistrationResponseDTO>? registrations,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => WorkshopRegistrationsSheet(
        workshopTitle: workshopTitle,
        registrations: registrations,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final regs = registrations;
    final safeBottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.65,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + safeBottom),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  'Danh sách đăng ký (${regs?.length ?? 0})',
                  'Registrations (${regs?.length ?? 0})',
                ),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: context.textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                workshopTitle,
                style: TextStyle(fontSize: 13, color: context.textSecColor),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: regs == null
                    ? Center(
                        child: Text(
                          context.tr(
                            'Không thể tải danh sách đăng ký.',
                            'Could not load registrations.',
                          ),
                        ),
                      )
                    : regs.isEmpty
                        ? Center(
                            child: Text(
                              context.tr(
                                'Chưa có nhiếp ảnh gia nào đăng ký.',
                                'No photographers registered yet.',
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: regs.length,
                            separatorBuilder: (_, _) =>
                                Divider(color: context.borderColor),
                            itemBuilder: (_, i) {
                              final r = regs[i];
                              final avatarProvider =
                                  SafeNetworkImage.resolveAvatarProvider(
                                    r.photographerAvatarUrl,
                                  );
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.expertPrimary
                                      .withValues(alpha: 0.14),
                                  backgroundImage: avatarProvider,
                                  child: avatarProvider == null
                                      ? Text(
                                          r.photographerName.isNotEmpty
                                              ? r.photographerName[0]
                                                  .toUpperCase()
                                              : 'P',
                                          style: const TextStyle(
                                            color: AppColors.expertPrimary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        )
                                      : null,
                                ),
                                title: Text(
                                  r.photographerName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: context.textColor,
                                  ),
                                ),
                                subtitle: Text(
                                  '@${r.photographerUsername} • ${r.status}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.textSecColor,
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
    );
  }
}
