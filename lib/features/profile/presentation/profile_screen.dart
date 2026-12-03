import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../services/account_api_service.dart';
import '../../../core/services/app_update_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/widgets/device_image_picker.dart';
import '../../auth/services/auth_service.dart';
import '../../booking/models/booking_api_models.dart';
import '../../booking/models/booking_item.dart';
import '../../booking/models/review_api_models.dart';
import '../../booking/presentation/schedule_screen.dart';
import '../../booking/services/booking_api_service.dart';
import '../../booking/services/review_api_service.dart';
import '../../community/models/community_post_api_models.dart';
import '../../community/presentation/community_screen.dart';
import '../../community/services/community_post_api_service.dart';
import '../widgets/profile_account_settings_sheet.dart';
import '../widgets/profile_booking_history_sheet.dart';
import '../widgets/profile_edit_sheet.dart';
import '../widgets/profile_expert_cta_card.dart';
import '../widgets/profile_header_card.dart';
import '../widgets/profile_my_posts_sheet.dart';
import '../widgets/profile_my_reviews_sheet.dart';
import '../widgets/profile_saved_list_sheet.dart';
import '../widgets/profile_settings_menu.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const String _defaultNameVi = 'Người dùng';
  static const String _defaultPhotographerRoleVi =
      'Nhiếp ảnh gia (Photographer)';
  static const String _defaultExpertRoleVi = 'Chuyên gia (Film Expert)';
  static const String _defaultPhotographerBioVi =
      'Nhiếp ảnh gia chuyên nghiệp đam mê chất phim Analog 35mm & Medium Format.';
  static const String _defaultExpertBioVi =
      'Chuyên gia Nhiếp ảnh Film & Phòng tối — hướng dẫn kỹ thuật tráng rọi và đo sáng.';

  String _name = _defaultNameVi;
  String _phone = '';
  String _email = '';
  String _roleLabel = _defaultPhotographerRoleVi;
  bool _isExpertRole = false;
  int _totalBookingsCount = 0;
  int _totalSubscriptionsCount = 0;
  List<BookingResponseDTO> _loadedBookings = [];
  List<CommunityPostResponseDTO> _loadedMyCommunityPosts = [];
  List<SpaceReviewResponseDTO> _loadedSpaceReviews = [];
  Map<String, BookingItem> _loadedSpacesById = {};
  String _bio = _defaultPhotographerBioVi;
  String _avatarUrl = '';

  String _localizedName(BuildContext context) =>
      _name == _defaultNameVi ? context.tr(_defaultNameVi, 'User') : _name;

  String _localizedRoleLabel(BuildContext context) {
    if (_roleLabel == _defaultExpertRoleVi) {
      return context.tr(_defaultExpertRoleVi, 'Expert (Film Expert)');
    }
    if (_roleLabel == _defaultPhotographerRoleVi) {
      return context.tr(_defaultPhotographerRoleVi, 'Photographer');
    }
    return _roleLabel;
  }

  String _localizedBio(BuildContext context) {
    if (_bio == _defaultExpertBioVi) {
      return context.tr(
        _defaultExpertBioVi,
        'Film Photography & Darkroom Expert — mentoring film developing, printing, and metering.',
      );
    }
    if (_bio == _defaultPhotographerBioVi) {
      return context.tr(
        _defaultPhotographerBioVi,
        'Professional photographer passionate about 35mm & Medium Format analog film.',
      );
    }
    return _bio;
  }

  final AppDataSyncService _syncService = AppDataSyncService();
  final Map<DataSyncTopic, int> _seenSyncRevisions = {};
  static const _syncTopics = [
    DataSyncTopic.profile,
    DataSyncTopic.bookings,
    DataSyncTopic.packages,
    DataSyncTopic.community,
    DataSyncTopic.reviews,
  ];

  @override
  void initState() {
    super.initState();
    final user = AuthService().currentUser;
    if (user != null) {
      if (user.fullName.trim().isNotEmpty) {
        _name = user.fullName.trim();
      }
      if (user.email.trim().isNotEmpty) {
        _email = user.email.trim();
      }
      if (user.avatarUrl.trim().isNotEmpty) {
        _avatarUrl = user.avatarUrl.trim();
      }
      final rawRole = user.role.trim().toUpperCase();
      if (rawRole.contains('EXPERT')) {
        _isExpertRole = true;
        _roleLabel = _defaultExpertRoleVi;
        _bio = _defaultExpertBioVi;
      } else {
        _roleLabel = _defaultPhotographerRoleVi;
      }
    }
    _syncService.markSynced(_syncTopics, _seenSyncRevisions);
    _syncService.addListener(_onDataSyncChanged);
    _loadProfileApiStats();
  }

  @override
  void dispose() {
    _syncService.removeListener(_onDataSyncChanged);
    super.dispose();
  }

  void _onDataSyncChanged() {
    if (!mounted) return;
    if (_syncService.hasPendingChanges(_syncTopics, _seenSyncRevisions)) {
      _syncService.markSynced(_syncTopics, _seenSyncRevisions);
      _loadProfileApiStats();
    }
  }

  static const String _defaultAvatarUrl = '';

  Future<void> _loadProfileApiStats() async {
    try {
      final profileFuture = AccountApiService().getMyProfile();

      if (_isExpertRole) {
        final results = await Future.wait([
          profileFuture,
          CommunityPostApiService().getMyPosts(page: 1, pageSize: 50),
        ]);
        if (!mounted) return;
        final accountProfile = results[0] as AccountProfileResponseDTO?;
        final myPostsPage =
            results[1] as PagedResponseDTO<CommunityPostResponseDTO>?;
        setState(() {
          if (accountProfile != null) {
            if (accountProfile.fullName.trim().isNotEmpty) {
              _name = accountProfile.fullName.trim();
            }
            if (accountProfile.email.trim().isNotEmpty) {
              _email = accountProfile.email.trim();
            }
            _avatarUrl = accountProfile.avatarUrl.trim().isNotEmpty
                ? accountProfile.avatarUrl.trim()
                : _defaultAvatarUrl;
          }
          if (myPostsPage != null) {
            _loadedMyCommunityPosts = myPostsPage.items;
          }
        });
        return;
      }

      final results = await Future.wait([
        BookingApiService().getMyBookings(page: 1, pageSize: 50),
        BookingApiService().getPackageSubscriptions().catchError((Object e) {
          debugPrint('Không thể tải gói đã đăng ký trên hồ sơ: $e');
          return <PhotographerPackageSubscriptionResponseDTO>[];
        }),
        CommunityPostApiService().getMyPosts(page: 1, pageSize: 50),
        BookingApiService().getStudios(),
        BookingApiService().getDarkrooms(),
        profileFuture,
      ]);
      if (!mounted) return;
      final page = results[0] as PagedResponseDTO<BookingResponseDTO>?;
      final subs =
          results[1] as List<PhotographerPackageSubscriptionResponseDTO>;
      final myPostsPage =
          results[2] as PagedResponseDTO<CommunityPostResponseDTO>?;
      final studios = results[3] as List<ResourceItemResponseDTO>;
      final darkrooms = results[4] as List<ResourceItemResponseDTO>;
      final accountProfile = results[5] as AccountProfileResponseDTO?;

      final List<SpaceReviewResponseDTO> collectedReviews = [];
      final reviewFutures = <Future<SpaceReviewPageResponseDTO?>>[
        ...studios.take(5).map((s) => ReviewApiService().getStudioReviews(
              studioId: s.resourceId,
              page: 1,
              pageSize: 20,
            )),
        ...darkrooms.take(5).map((d) => ReviewApiService().getDarkroomReviews(
              darkroomId: d.resourceId,
              page: 1,
              pageSize: 20,
            )),
      ];
      final reviewPages = await Future.wait(reviewFutures);
      for (final revPage in reviewPages) {
        if (revPage != null) {
          collectedReviews.addAll(revPage.items);
        }
      }

      final Map<String, BookingItem> spacesMap = {
        for (final s in studios) s.resourceId.toLowerCase(): s.toBookingItem(),
        for (final d in darkrooms) d.resourceId.toLowerCase(): d.toBookingItem(),
      };

      if (!mounted) return;
      setState(() {
        if (accountProfile != null) {
          if (accountProfile.fullName.trim().isNotEmpty) {
            _name = accountProfile.fullName.trim();
          }
          if (accountProfile.email.trim().isNotEmpty) {
            _email = accountProfile.email.trim();
          }
          _avatarUrl = accountProfile.avatarUrl.trim().isNotEmpty
              ? accountProfile.avatarUrl.trim()
              : _defaultAvatarUrl;
        }
        _loadedSpacesById = spacesMap;
        if (page != null) {
          _loadedBookings = page.items;
          _totalBookingsCount =
              page.totalCount > 0 ? page.totalCount : page.items.length;
        }
        _totalSubscriptionsCount = subs.length;
        if (myPostsPage != null) {
          _loadedMyCommunityPosts = myPostsPage.items;
        }
        final userId = AuthService().currentUser?.userId.toLowerCase();
        _loadedSpaceReviews = userId == null || userId.isEmpty
            ? []
            : collectedReviews
                .where((review) => review.customerUserId.toLowerCase() == userId)
                .toList();
      });
    } catch (e) {
      debugPrint('Không thể tải thông tin hồ sơ: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Không thể tải đầy đủ thông tin hồ sơ.',
              'Unable to load complete profile information.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _showChangeAvatarModal() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined,
                    color: AppColors.primary),
                title: Text(
                  sheetCtx.tr(
                    'Tải ảnh đại diện mới từ thiết bị',
                    'Upload a new avatar from device',
                  ),
                ),
                onTap: () => Navigator.pop(sheetCtx, 'upload'),
              ),
              if (_avatarUrl != _defaultAvatarUrl && _avatarUrl.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded,
                      color: Colors.redAccent),
                  title: Text(
                    sheetCtx.tr(
                      'Xóa ảnh đại diện hiện tại',
                      'Remove current avatar',
                    ),
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                  onTap: () => Navigator.pop(sheetCtx, 'delete'),
                ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || action == null) return;

    if (action == 'delete') {
      final res = await AccountApiService().deleteAvatar();
      if (!mounted) return;
      if (res['success'] == true) {
        setState(() => _avatarUrl = _defaultAvatarUrl);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('Đã xóa ảnh đại diện!', 'Avatar removed!'),
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ??
                  context.tr(
                    'Không thể xóa ảnh đại diện.',
                    'Unable to remove avatar.',
                  ),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }

    final pickedPath = await DeviceImagePicker.pickImageFromDevice(
      context,
      title: context.tr(
        'Chọn Ảnh Đại Diện Từ Thiết Bị',
        'Select Avatar From Device',
      ),
    );
    if (!mounted || pickedPath == null || pickedPath.isEmpty) return;

    // image_picker có thể trả về file:// URI (hoặc dữ liệu cũ được lưu dưới dạng URI).
    // XFile chỉ nhận đường dẫn file thật, nếu không convert sẽ ném PathNotFoundException.
    final localPath =
        SafeNetworkImage.extractLocalFilePath(pickedPath) ?? pickedPath;
    if (localPath.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Không tìm thấy ảnh đã chọn. Vui lòng chọn lại.',
              'Selected image not found. Please pick again.',
            ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final uploadRes = await AccountApiService().uploadAvatar(XFile(localPath));
    if (!mounted) return;

    if (uploadRes['success'] == true) {
      final profile = uploadRes['profile'] as AccountProfileResponseDTO?;
      setState(() {
        if (profile != null && profile.avatarUrl.trim().isNotEmpty) {
          _avatarUrl = profile.avatarUrl.trim();
        } else {
          _avatarUrl = localPath;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Đã tải lên và cập nhật ảnh đại diện thành công!',
              'Avatar uploaded and updated successfully!',
            ),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uploadRes['message']?.toString() ??
                context.tr(
                  'Không thể tải ảnh đại diện.',
                  'Unable to upload avatar.',
                ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _showEditProfileModal() {
    showProfileEditSheet(
      context: context,
      initialName: _localizedName(context),
      initialPhone: _phone,
      initialBio: _localizedBio(context),
      onSave: (name, phone, bio) {
        setState(() {
          _name = name;
          _phone = phone;
          _bio = bio;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Đã cập nhật thông tin thành công!',
                'Profile updated successfully!',
              ),
            ),
            backgroundColor: Colors.green,
          ),
        );
      },
    );
  }

  Future<void> _showBookingHistoryModal() async {
    List<BookingResponseDTO> apiBookings = List.from(_loadedBookings);
    final role = (AuthService().currentUser?.role ?? '').toUpperCase();
    if (!role.contains('EXPERT') && !role.contains('PROVIDER')) {
      final page = await BookingApiService().getMyBookings(page: 1, pageSize: 50);
      if (!mounted) return;
      if (page == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Không thể tải lịch sử đặt chỗ.',
                'Unable to load booking history.',
              ),
            ),
          ),
        );
        return;
      }
      if (page.items.isNotEmpty || apiBookings.isNotEmpty) {
        apiBookings = page.items;
        setState(() {
          _loadedBookings = page.items;
          _totalBookingsCount =
              page.totalCount > 0 ? page.totalCount : page.items.length;
        });
      }
    }

    if (!mounted) return;
    showProfileBookingHistorySheet(
      context: context,
      bookings: apiBookings,
      onOpenSchedule: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ScheduleScreen()),
        ).then((_) {
          if (mounted) _loadProfileApiStats();
        });
      },
    );
  }

  Future<void> _showMyPostsModal() async {
    final myPostsPage =
        await CommunityPostApiService().getMyPosts(page: 1, pageSize: 50);
    if (!mounted) return;
    if (myPostsPage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Không thể tải bài đăng của bạn.',
              'Unable to load your posts.',
            ),
          ),
        ),
      );
      return;
    }
    setState(() => _loadedMyCommunityPosts = myPostsPage.items);

    showProfileMyPostsSheet(
      context: context,
      posts: _loadedMyCommunityPosts,
      onOpenCommunity: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const CommunityScreen(initialViewMode: 1),
          ),
        ).then((_) {
          if (mounted) _loadProfileApiStats();
        });
      },
    );
  }

  void _showMyReviewsModal() {
    showProfileMyReviewsSheet(
      context: context,
      reviews: _loadedSpaceReviews,
      spacesById: _loadedSpacesById,
      onOpenSpaceDetail: (spaceItem) {
        Navigator.pushNamed(
          context,
          '/detail',
          arguments: spaceItem,
        ).then((_) {
          if (mounted) _loadProfileApiStats();
        });
      },
    );
  }

  void _showSavedListModal() {
    showProfileSavedListSheet(
      context: context,
      onOpenItemDetail: (item) {
        Navigator.pushNamed(
          context,
          item.detailRoute,
          arguments: item,
        );
      },
    );
  }

  void _showAccountSettingsModal() {
    showProfileAccountSettingsSheet(
      context: context,
      onOpenForgotPassword: () =>
          Navigator.pushNamed(context, '/forgot-password'),
      onCheckUpdate: () =>
          AppUpdateService().checkAndPromptUpdate(context, force: true),
    );
  }

  void _openServicePackages() {
    Navigator.pushNamed(context, '/service-packages').then((_) {
      if (mounted) _loadProfileApiStats();
    });
  }

  String get _averageReviewLabel => _loadedSpaceReviews.isEmpty
      ? '0'
      : (_loadedSpaceReviews.map((r) => r.rating).reduce((a, b) => a + b) /
              _loadedSpaceReviews.length)
          .toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(title: Text(context.tr('Trang Cá Nhân', 'Profile'))),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 125),
          child: Column(
            children: [
              ProfileHeaderCard(
                avatarUrl: _avatarUrl,
                name: _localizedName(context),
                email: _email,
                roleLabel: _localizedRoleLabel(context),
                bio: _localizedBio(context),
                isExpertRole: _isExpertRole,
                totalBookingsCount: _totalBookingsCount,
                totalSubscriptionsCount: _totalSubscriptionsCount,
                totalPostsCount: _loadedMyCommunityPosts.length,
                averageReviewLabel: _averageReviewLabel,
                onChangeAvatarTap: _showChangeAvatarModal,
                onBookingsTap: _showBookingHistoryModal,
                onSubscriptionsTap: _openServicePackages,
                onPostsTap: _showMyPostsModal,
                onReviewsTap: _showMyReviewsModal,
              ),
              const SizedBox(height: 24),
              if (!_isExpertRole)
                ProfileExpertCtaCard(
                  isExpertRole: _isExpertRole,
                  onOpenWorkspace: () =>
                      Navigator.pushNamed(context, '/expert-workspace'),
                  onOpenApplication: () =>
                      Navigator.pushNamed(context, '/expert-application'),
                ),
              ProfileSettingsMenu(
                isExpertRole: _isExpertRole,
                onEditProfile: _showEditProfileModal,
                onBookingHistory: _showBookingHistoryModal,
                onServicePackages: _openServicePackages,
                onSavedList: _showSavedListModal,
                onMyPosts: _showMyPostsModal,
                onAccountSettings: _showAccountSettingsModal,
                onLogout: () async {
                  await AuthService().logout();
                  if (!context.mounted) return;
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    '/login',
                    (route) => false,
                  );
                },
              ),
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
  }
}
