import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';

import '../../../core/services/app_data_sync_service.dart';
import '../../../core/services/app_update_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../community/presentation/community_screen.dart';
import '../../community/presentation/expert_articles_screen.dart';
import '../../workshop/presentation/expert_schedule_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import 'expert_home_screen.dart';

class ExpertNavigationScreen extends StatefulWidget {
  static const int homeTabIndex = 0;
  static const int scheduleTabIndex = 1;
  static const int forumTabIndex = 2;
  static const int articlesTabIndex = 3;
  static const int profileTabIndex = 4;

  /// Chuyển tab nếu [context] đang nằm trong cây của [ExpertNavigationScreen].
  /// Trả về `true` nếu đã chuyển tab thành công, `false` nếu màn hình đang mở độc lập.
  static bool trySwitchTab(
    BuildContext context,
    int index, {
    DateTime? focusScheduleDate,
  }) {
    final state =
        context.findAncestorStateOfType<_ExpertNavigationScreenState>();
    if (state == null) return false;
    if (focusScheduleDate != null) {
      state._scheduleKey.currentState?.focusDate(focusScheduleDate);
    }
    state._switchTab(index);
    return true;
  }

  const ExpertNavigationScreen({super.key});

  @override
  State<ExpertNavigationScreen> createState() => _ExpertNavigationScreenState();
}

class _ExpertNavigationScreenState extends State<ExpertNavigationScreen>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  final GlobalKey<ExpertScheduleScreenState> _scheduleKey =
      GlobalKey<ExpertScheduleScreenState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService().requestPermission();
      NotificationService().connectRealtime();
      NotificationService().fetchUnreadCount();
      if (mounted) {
        AppUpdateService().checkAndPromptUpdate(context);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      AppDataSyncService().markAppPaused();
    } else if (state == AppLifecycleState.resumed && mounted) {
      NotificationService().connectRealtime();
      AppUpdateService().checkAndPromptUpdate(context);
      if (AppDataSyncService().shouldRefreshOnResume()) {
        NotificationService().fetchUnreadCount();
        if (_currentIndex == 0) {
          AppDataSyncService().notifyChanged(const {
            DataSyncTopic.community,
            DataSyncTopic.workshops,
            DataSyncTopic.articles,
          });
        } else if (_currentIndex == 1) {
          AppDataSyncService().notifyChanged(const {DataSyncTopic.workshops});
        } else if (_currentIndex == 2) {
          AppDataSyncService().notifyChanged(const {
            DataSyncTopic.community,
            DataSyncTopic.articles,
          });
        } else if (_currentIndex == 3) {
          AppDataSyncService().notifyChanged(const {DataSyncTopic.articles});
        } else if (_currentIndex == 4) {
          AppDataSyncService().notifyChanged(const {DataSyncTopic.profile});
        }
      }
    }
  }

  void _switchTab(int index) {
    if (index >= 0 && index <= 4 && _currentIndex != index) {
      setState(() => _currentIndex = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final expertTheme = context.isDark
        ? AppTheme.expertDarkTheme
        : AppTheme.expertLightTheme;

    final navItems = [
      (
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: context.tr('Trang chủ', 'Home'),
      ),
      (
        icon: Icons.calendar_today_outlined,
        activeIcon: Icons.calendar_month_rounded,
        label: l10n.navSchedule,
      ),
      (
        icon: Icons.forum_outlined,
        activeIcon: Icons.forum_rounded,
        label: l10n.navForum,
      ),
      (
        icon: Icons.article_outlined,
        activeIcon: Icons.article_rounded,
        label: context.tr('Bài viết', 'Articles'),
      ),
      (
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        label: l10n.navExpertProfile,
      ),
    ];

    return Theme(
      data: expertTheme,
      child: PopScope(
        canPop: _currentIndex == 0,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (_currentIndex != 0) {
            setState(() => _currentIndex = 0);
          }
        },
        child: Scaffold(
          extendBody: true,
          body: IndexedStack(
            index: _currentIndex,
            children: [
              ExpertHomeScreen(onSwitchTab: _switchTab),
              ExpertScheduleScreen(key: _scheduleKey),
              const CommunityScreen(),
              const ExpertArticlesScreen(isEmbeddedInTab: true),
              const ProfileScreen(),
            ],
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              margin: const EdgeInsets.only(left: 14, right: 14, bottom: 18),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: context.isDark
                      ? AppColors.expertPrimary.withValues(alpha: 0.22)
                      : context.borderColor,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(navItems.length, (index) {
                  final item = navItems[index];
                  return _buildNavSlot(
                    context: context,
                    index: index,
                    icon: item.icon,
                    activeIcon: item.activeIcon,
                    label: item.label,
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavSlot({
    required BuildContext context,
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;
    final item = _buildNavItem(
      context: context,
      index: index,
      icon: icon,
      activeIcon: activeIcon,
      label: label,
      isSelected: isSelected,
    );
    return isSelected ? Flexible(child: item) : item;
  }

  Widget _buildNavItem({
    required BuildContext context,
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool isSelected,
  }) {
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: () => _switchTab(index),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutQuint,
          padding: EdgeInsets.symmetric(
            horizontal: isSelected ? 11 : 8,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.expertPrimary.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isSelected ? activeIcon : icon,
                color:
                    isSelected ? AppColors.expertPrimary : context.textSecColor,
                size: 22,
              ),
              if (isSelected)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.expertPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
