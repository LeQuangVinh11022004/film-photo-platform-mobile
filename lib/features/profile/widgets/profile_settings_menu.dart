import 'package:flutter/material.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';

class ProfileSettingsMenu extends StatelessWidget {
  final bool isExpertRole;
  final VoidCallback onEditProfile;
  final VoidCallback onBookingHistory;
  final VoidCallback? onPaymentHistory;
  final VoidCallback? onBookingCases;
  final VoidCallback onServicePackages;
  final VoidCallback onSavedList;
  final VoidCallback? onDigitalCollections;
  final VoidCallback? onExpertArticles;
  final VoidCallback? onExpertEquipmentReviews;
  final VoidCallback onMyPosts;
  final VoidCallback onAccountSettings;
  final VoidCallback onLogout;

  const ProfileSettingsMenu({
    super.key,
    required this.isExpertRole,
    required this.onEditProfile,
    required this.onBookingHistory,
    this.onPaymentHistory,
    this.onBookingCases,
    required this.onServicePackages,
    required this.onSavedList,
    this.onDigitalCollections,
    this.onExpertArticles,
    this.onExpertEquipmentReviews,
    required this.onMyPosts,
    required this.onAccountSettings,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accentColor =
        isExpertRole ? AppColors.expertPrimary : AppColors.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8.0, bottom: 12.0),
          child: Text(
            l10n.profileOptions,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
              _ProfileTile(
                icon: Icons.person_outline_rounded,
                title: l10n.profilePersonalInfo,
                accentColor: accentColor,
                onTap: onEditProfile,
              ),
              if (!isExpertRole) ...[
                Divider(
                  height: 1,
                  indent: 60,
                  endIndent: 20,
                  color: context.inputColor,
                ),
                _ProfileTile(
                  icon: Icons.history_rounded,
                  title: l10n.profileBookingHistory,
                  accentColor: accentColor,
                  onTap: onBookingHistory,
                ),
                if (onPaymentHistory != null) ...[
                  Divider(
                    height: 1,
                    indent: 60,
                    endIndent: 20,
                    color: context.inputColor,
                  ),
                  _ProfileTile(
                    icon: Icons.receipt_long_outlined,
                    title: context.tr(
                      'Lịch sử giao dịch & thanh toán',
                      'Payment & transaction history',
                    ),
                    accentColor: accentColor,
                    onTap: onPaymentHistory!,
                  ),
                ],
                if (onBookingCases != null) ...[
                  Divider(
                    height: 1,
                    indent: 60,
                    endIndent: 20,
                    color: context.inputColor,
                  ),
                  _ProfileTile(
                    icon: Icons.gavel_rounded,
                    title: context.tr(
                      'Khiếu nại & Báo cáo hư hỏng',
                      'Disputes & damage reports',
                    ),
                    accentColor: accentColor,
                    onTap: onBookingCases!,
                  ),
                ],
                Divider(
                  height: 1,
                  indent: 60,
                  endIndent: 20,
                  color: context.inputColor,
                ),
                _ProfileTile(
                  icon: Icons.card_membership_rounded,
                  title: l10n.profilePackages,
                  accentColor: accentColor,
                  onTap: onServicePackages,
                ),
                Divider(
                  height: 1,
                  indent: 60,
                  endIndent: 20,
                  color: context.inputColor,
                ),
                _ProfileTile(
                  icon: Icons.favorite_border_rounded,
                  title: l10n.profileSavedStudios,
                  accentColor: accentColor,
                  onTap: onSavedList,
                ),
                if (onDigitalCollections != null) ...[
                  Divider(
                    height: 1,
                    indent: 60,
                    endIndent: 20,
                    color: context.inputColor,
                  ),
                  _ProfileTile(
                    icon: Icons.photo_library_outlined,
                    title: context.tr(
                      'Album ảnh film số hóa',
                      'Digitized film albums',
                    ),
                    accentColor: accentColor,
                    onTap: onDigitalCollections!,
                  ),
                ],
              ] else ...[
                if (onExpertArticles != null) ...[
                  Divider(
                    height: 1,
                    indent: 60,
                    endIndent: 20,
                    color: context.inputColor,
                  ),
                  _ProfileTile(
                    icon: Icons.article_outlined,
                    title: context.tr(
                      'Quản lý bài viết chuyên sâu',
                      'Manage technical articles',
                    ),
                    accentColor: accentColor,
                    onTap: onExpertArticles!,
                  ),
                ],
                if (onExpertEquipmentReviews != null) ...[
                  Divider(
                    height: 1,
                    indent: 60,
                    endIndent: 20,
                    color: context.inputColor,
                  ),
                  _ProfileTile(
                    icon: Icons.rate_review_outlined,
                    title: context.tr(
                      'Đánh giá thiết bị Film',
                      'Film equipment reviews',
                    ),
                    accentColor: accentColor,
                    onTap: onExpertEquipmentReviews!,
                  ),
                ],
              ],
              Divider(
                height: 1,
                indent: 60,
                endIndent: 20,
                color: context.inputColor,
              ),
              _ProfileTile(
                icon: Icons.history_rounded,
                title: l10n.profilePostHistory,
                accentColor: accentColor,
                onTap: onMyPosts,
              ),
              Divider(
                height: 1,
                indent: 60,
                endIndent: 20,
                color: context.inputColor,
              ),
              _ProfileTile(
                icon: Icons.settings_outlined,
                title: l10n.profileAppSettings,
                accentColor: accentColor,
                onTap: onAccountSettings,
              ),
              Divider(
                height: 1,
                indent: 60,
                endIndent: 20,
                color: context.inputColor,
              ),
              _ProfileTile(
                icon: Icons.logout_rounded,
                title: l10n.profileLogout,
                accentColor: accentColor,
                isDestructive: true,
                onTap: onLogout,
              ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color accentColor;
  final VoidCallback onTap;
  final bool isDestructive;

  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.accentColor,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDestructive
              ? Colors.red.shade50
              : accentColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          color: isDestructive ? Colors.red : accentColor,
          size: 22,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: isDestructive ? Colors.red : context.textColor,
        ),
      ),
      trailing: isDestructive
          ? null
          : const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textHint,
              size: 24,
            ),
      onTap: onTap,
    );
  }
}
