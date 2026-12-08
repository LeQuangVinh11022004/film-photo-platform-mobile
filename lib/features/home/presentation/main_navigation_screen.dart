import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../../core/services/app_update_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../ai_tools/presentation/ai_tools_hub_screen.dart';
import '../../workshop/presentation/photographer_workshops_screen.dart';
import '../../booking/presentation/schedule_screen.dart';
import '../../community/presentation/community_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import 'home_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  static final ValueNotifier<int?> requestedTabNotifier =
      ValueNotifier<int?>(null);

  static void switchToTab(int index) {
    requestedTabNotifier.value = index;
  }

  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  final GlobalKey<ScheduleScreenState> _scheduleKey =
      GlobalKey<ScheduleScreenState>();
  final GlobalKey<PhotographerWorkshopsScreenState> _workshopsKey =
      GlobalKey<PhotographerWorkshopsScreenState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MainNavigationScreen.requestedTabNotifier.addListener(_onRequestedTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService().requestPermission();
      NotificationService().connectRealtime();
      if (mounted) {
        AppUpdateService().checkAndPromptUpdate(context);
      }
      _onRequestedTab();
    });
  }

  void _onRequestedTab() {
    final target = MainNavigationScreen.requestedTabNotifier.value;
    if (target == null || !mounted) return;
    MainNavigationScreen.requestedTabNotifier.value = null;
    if (target == 1) {
      _scheduleKey.currentState?.refreshBookings();
    } else if (target == 2) {
      _workshopsKey.currentState?.refreshWorkshops();
    }
    if (target >= 0 && target <= 5 && _currentIndex != target) {
      setState(() => _currentIndex = target);
    }
  }

  @override
  void dispose() {
    MainNavigationScreen.requestedTabNotifier.removeListener(_onRequestedTab);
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
        switch (_currentIndex) {
          case 0:
            AppDataSyncService().notifyChanged(const {DataSyncTopic.spaces});
            break;
          case 1:
            AppDataSyncService().notifyChanged(const {DataSyncTopic.bookings});
            break;
          case 2:
            AppDataSyncService().notifyChanged(const {DataSyncTopic.workshops});
            break;
          case 4:
            AppDataSyncService().notifyChanged(const {DataSyncTopic.community});
            break;
          case 5:
            AppDataSyncService().notifyChanged(const {DataSyncTopic.profile});
            break;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
          });
        }
      },
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: _currentIndex,
          children: [
            const HomeScreen(),
            ScheduleScreen(key: _scheduleKey),
            PhotographerWorkshopsScreen(key: _workshopsKey),
            const AIToolsHubScreen(),
            const CommunityScreen(),
            const ProfileScreen(),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            margin: const EdgeInsets.only(left: 14, right: 14, bottom: 18),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(32),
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
              children: [
                _buildNavSlot(
                  index: 0,
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: l10n.navExplore,
                ),
                _buildNavSlot(
                  index: 1,
                  icon: Icons.calendar_today_outlined,
                  activeIcon: Icons.calendar_month_rounded,
                  label: l10n.navBookings,
                ),
                _buildNavSlot(
                  index: 2,
                  icon: Icons.school_outlined,
                  activeIcon: Icons.school_rounded,
                  label: context.tr('Workshop', 'Workshops'),
                ),
                _buildNavSlot(
                  index: 3,
                  icon: Icons.auto_awesome_outlined,
                  activeIcon: Icons.auto_awesome_rounded,
                  label: 'AI Tools',
                ),
                _buildNavSlot(
                  index: 4,
                  icon: Icons.forum_outlined,
                  activeIcon: Icons.forum_rounded,
                  label: l10n.navForum,
                ),
                _buildNavSlot(
                  index: 5,
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: l10n.navProfile,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavSlot({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;
    final item = _buildNavItem(
      index: index,
      icon: icon,
      activeIcon: activeIcon,
      label: label,
      isSelected: isSelected,
    );
    return isSelected ? Flexible(child: item) : item;
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () {
        if (index == 1 && _currentIndex != 1) {
          _scheduleKey.currentState?.refreshBookings();
        } else if (index == 2 && _currentIndex != 2) {
          _workshopsKey.currentState?.refreshWorkshops();
        }
        if (_currentIndex != index) {
          setState(() {
            _currentIndex = index;
          });
        }
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutQuint,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 10 : 7,
          vertical: 9,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color: isSelected ? AppColors.primary : context.textSecColor,
              size: 22,
            ),
            if (isSelected)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(left: 5),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
