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
import '../../booking/presentation/booking_cases_screen.dart';
import '../../booking/presentation/expert_equipment_reviews_screen.dart';
import '../../booking/presentation/schedule_screen.dart';
import '../../booking/services/booking_api_service.dart';
import '../../booking/services/review_api_service.dart';
import '../../community/models/community_post_api_models.dart';
import '../../community/presentation/community_screen.dart';
import '../../community/presentation/expert_articles_screen.dart';
import '../../community/services/community_post_api_service.dart';
import '../../home/presentation/expert_navigation_screen.dart';
import '../../workshop/models/article_api_models.dart';
import '../../workshop/models/workshop_api_models.dart';
import '../../workshop/presentation/expert_schedule_screen.dart';
import '../../workshop/services/article_api_service.dart';
import '../../workshop/services/workshop_api_service.dart';
import '../widgets/profile_account_settings_sheet.dart';
import '../widgets/profile_booking_history_sheet.dart';
import '../widgets/profile_edit_sheet.dart';
import '../widgets/profile_header_card.dart';
import '../widgets/profile_my_posts_sheet.dart';
import '../widgets/profile_my_reviews_sheet.dart';
import '../widgets/profile_payment_history_sheet.dart';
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
  String _username = '';
  String _phone = '';
  String _location = '';
  String _expertise = '';
  String _email = '';
  dynamic _preferences;
  String _roleLabel = _defaultPhotographerRoleVi;
  bool _isExpertRole = false;
  int _totalBookingsCount = 0;
  int _totalSubscriptionsCount = 0;
  int _totalExpertWorkshopsCount = 0;
  int _totalExpertArticlesCount = 0;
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
    DataSyncTopic.workshops,
    DataSyncTopic.articles,
  ];

  @override
  void initState() {
    super.initState();
    final user = AuthService().currentUser;
    if (user != null) {
      if (user.fullName.trim().isNotEmpty) {
        _name = user.fullName.trim();
      }
      if (user.username.trim().isNotEmpty) {
        _username = user.username.trim();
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
      if (_isExpertRole) {
        final results = await Future.wait([
          AccountApiService().getExpertProfile(),
          CommunityPostApiService().getMyPosts(page: 1, pageSize: 50),
          WorkshopApiService().getExpertWorkshops(page: 1, pageSize: 50),
          ArticleApiService().getMyExpertArticles(page: 1, pageSize: 50),
        ]);
        if (!mounted) return;
        final expertProfile = results[0] as ExpertProfileResponseDTO?;
        final myPostsPage =
            results[1] as PagedResponseDTO<CommunityPostResponseDTO>?;
        final workshopsPage =
            results[2] as PagedResponseDTO<WorkshopResponseDTO>?;
        final articlesPage =
            results[3] as PagedResponseDTO<ArticleResponseDTO>?;
        AccountProfileResponseDTO? fallbackProfile;
        if (expertProfile == null) {
          fallbackProfile = await AccountApiService().getMyProfile();
          if (!mounted) return;
        }

        setState(() {
          if (expertProfile != null) {
            if (expertProfile.fullName.trim().isNotEmpty) {
              _name = expertProfile.fullName.trim();
            }
            if (expertProfile.username.trim().isNotEmpty) {
              _username = expertProfile.username.trim();
            }
            if (expertProfile.email.trim().isNotEmpty) {
              _email = expertProfile.email.trim();
            }
            _phone = expertProfile.phone?.trim() ?? '';
            _location = expertProfile.location?.trim() ?? '';
            _expertise = expertProfile.expertise?.trim() ?? '';
            if (expertProfile.bio != null &&
                expertProfile.bio!.trim().isNotEmpty) {
              _bio = expertProfile.bio!.trim();
            }
            _avatarUrl = expertProfile.avatarUrl.trim().isNotEmpty
                ? expertProfile.avatarUrl.trim()
                : _defaultAvatarUrl;
          } else if (fallbackProfile != null) {
            if (fallbackProfile.fullName.trim().isNotEmpty) {
              _name = fallbackProfile.fullName.trim();
            }
            if (fallbackProfile.username.trim().isNotEmpty) {
              _username = fallbackProfile.username.trim();
            }
            if (fallbackProfile.email.trim().isNotEmpty) {
              _email = fallbackProfile.email.trim();
            }
            _avatarUrl = fallbackProfile.avatarUrl.trim().isNotEmpty
                ? fallbackProfile.avatarUrl.trim()
                : _defaultAvatarUrl;
          }
          if (myPostsPage != null) {
            _loadedMyCommunityPosts = myPostsPage.items;
          }
          if (workshopsPage != null) {
            _totalExpertWorkshopsCount = workshopsPage.totalCount > 0
                ? workshopsPage.totalCount
                : workshopsPage.items.length;
          }
          if (articlesPage != null) {
            _totalExpertArticlesCount = articlesPage.totalCount > 0
                ? articlesPage.totalCount
                : articlesPage.items.length;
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
        BookingApiService().searchAllSpaces(),
        ReviewApiService().getMyReviews(page: 1, pageSize: 50),
        AccountApiService().getPhotographerProfile(),
      ]);
      if (!mounted) return;
      final page = results[0] as PagedResponseDTO<BookingResponseDTO>?;
      final subs =
          results[1] as List<PhotographerPackageSubscriptionResponseDTO>;
      final myPostsPage =
          results[2] as PagedResponseDTO<CommunityPostResponseDTO>?;
      final searchedSpaces =
          results[3] as List<PhotographerSpaceDetailResponseDTO>;
      final myReviewsPage =
          results[4] as PagedResponseDTO<SpaceReviewResponseDTO>?;
      final photographerProfile =
          results[5] as PhotographerProfileResponseDTO?;

      AccountProfileResponseDTO? fallbackProfile;
      if (photographerProfile == null) {
        fallbackProfile = await AccountApiService().getMyProfile();
      }

      final Map<String, BookingItem> spacesMap = {};
      for (final s in searchedSpaces) {
        spacesMap[s.spaceId.toLowerCase()] = s.toBookingItem();
      }

      if (!mounted) return;
      setState(() {
        if (photographerProfile != null) {
          if (photographerProfile.fullName.trim().isNotEmpty) {
            _name = photographerProfile.fullName.trim();
          }
          if (photographerProfile.username.trim().isNotEmpty) {
            _username = photographerProfile.username.trim();
          }
          if (photographerProfile.email.trim().isNotEmpty) {
            _email = photographerProfile.email.trim();
          }
          _phone = photographerProfile.phone?.trim() ?? '';
          _location = photographerProfile.location?.trim() ?? '';
          _preferences = photographerProfile.preferences;
          if (photographerProfile.bio != null &&
              photographerProfile.bio!.trim().isNotEmpty) {
            _bio = photographerProfile.bio!.trim();
          }
          _avatarUrl = photographerProfile.avatarUrl.trim().isNotEmpty
              ? photographerProfile.avatarUrl.trim()
              : _defaultAvatarUrl;
        } else if (fallbackProfile != null) {
          if (fallbackProfile.fullName.trim().isNotEmpty) {
            _name = fallbackProfile.fullName.trim();
          }
          if (fallbackProfile.username.trim().isNotEmpty) {
            _username = fallbackProfile.username.trim();
          }
          if (fallbackProfile.email.trim().isNotEmpty) {
            _email = fallbackProfile.email.trim();
          }
          _avatarUrl = fallbackProfile.avatarUrl.trim().isNotEmpty
              ? fallbackProfile.avatarUrl.trim()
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
        if (myReviewsPage != null) {
          _loadedSpaceReviews = myReviewsPage.items;
        }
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
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: _isExpertRole
                      ? AppColors.expertPrimary
                      : AppColors.primary,
                ),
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
      initialUsername: _username.isNotEmpty
          ? _username
          : (AuthService().currentUser?.username ?? ''),
      initialPhone: _phone,
      initialLocation: _location,
      initialBio: _localizedBio(context),
      initialExpertise: _expertise,
      isExpertRole: _isExpertRole,
      onSave: (name, username, phone, location, bio, expertise) async {
        if (!_isExpertRole) {
          final res = await AccountApiService().updatePhotographerProfile(
            PhotographerProfileUpdateRequestDTO(
              fullName: name,
              username: username,
              phone: phone,
              location: location,
              bio: bio,
              preferences: _preferences,
            ),
          );
          if (!mounted) return null;
          if (res['success'] != true) {
            return res['message']?.toString() ??
                context.tr(
                  'Không thể cập nhật thông tin hồ sơ.',
                  'Unable to update profile.',
                );
          }
          final updated = res['profile'] as PhotographerProfileResponseDTO?;
          setState(() {
            _name = updated?.fullName ?? name;
            _username = updated?.username ?? username;
            _phone = updated?.phone ?? phone;
            _location = updated?.location ?? location;
            _bio = (updated?.bio != null && updated!.bio!.trim().isNotEmpty)
                ? updated.bio!.trim()
                : bio;
          });
        } else {
          final res = await AccountApiService().updateExpertProfile(
            ExpertProfileUpdateRequestDTO(
              fullName: name,
              username: username,
              phone: phone,
              location: location,
              bio: bio,
              expertise: expertise,
            ),
          );
          if (!mounted) return null;
          if (res['success'] != true) {
            return res['message']?.toString() ??
                context.tr(
                  'Không thể cập nhật hồ sơ Chuyên gia.',
                  'Unable to update Expert profile.',
                );
          }
          final updated = res['profile'] as ExpertProfileResponseDTO?;
          setState(() {
            _name = updated?.fullName ?? name;
            _username = updated?.username ?? username;
            _phone = updated?.phone ?? phone;
            _location = updated?.location ?? location;
            _expertise = updated?.expertise ?? expertise;
            _bio = (updated?.bio != null && updated!.bio!.trim().isNotEmpty)
                ? updated.bio!.trim()
                : bio;
          });
        }
        if (mounted) {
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
        }
        return null;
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

  Future<void> _showMyReviewsModal() async {
    if (!_isExpertRole) {
      final refreshed = await ReviewApiService().getMyReviews(
        page: 1,
        pageSize: 50,
      );
      if (!mounted) return;
      if (refreshed != null) {
        setState(() => _loadedSpaceReviews = refreshed.items);
      }
    }
    showProfileMyReviewsSheet(
      context: context,
      reviews: _loadedSpaceReviews,
      spacesById: _loadedSpacesById,
      onReviewsUpdated: (updated) {
        if (mounted) {
          setState(() => _loadedSpaceReviews = updated);
        }
      },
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

  void _showPaymentHistoryModal() {
    showProfilePaymentHistorySheet(context: context);
  }

  void _openBookingCases() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BookingCasesScreen()),
    );
  }

  void _openDigitalCollections() {
    Navigator.pushNamed(context, '/digital-collections').then((_) {
      if (mounted) _loadProfileApiStats();
    });
  }

  Future<void> _showChangePasswordDialog() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? errorMsg;
    bool isSubmitting = false;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: dialogCtx.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            dialogCtx.tr('Đổi Mật Khẩu Bảo Mật', 'Change Password'),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: dialogCtx.textColor,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (errorMsg != null) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      errorMsg!,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                TextField(
                  controller: currentCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: dialogCtx.tr(
                      'Mật khẩu hiện tại',
                      'Current password',
                    ),
                    filled: true,
                    fillColor: dialogCtx.inputColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: dialogCtx.tr('Mật khẩu mới', 'New password'),
                    filled: true,
                    fillColor: dialogCtx.inputColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: dialogCtx.tr(
                      'Xác nhận mật khẩu mới',
                      'Confirm new password',
                    ),
                    filled: true,
                    fillColor: dialogCtx.inputColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      Navigator.pop(dialogCtx);
                      Navigator.pushNamed(context, '/forgot-password');
                    },
                    child: Text(
                      dialogCtx.tr(
                        'Quên mật khẩu? Nhận OTP qua Email',
                        'Forgot password? Get OTP via Email',
                      ),
                      style: TextStyle(
                        color: dialogCtx.accentColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(dialogCtx),
              child: Text(dialogCtx.tr('Hủy', 'Cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: dialogCtx.accentColor,
                foregroundColor: Colors.white,
              ),
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final cur = currentCtrl.text;
                      final nw = newCtrl.text;
                      final cf = confirmCtrl.text;
                      if (cur.isEmpty || nw.length < 6) {
                        setDialogState(() {
                          errorMsg = dialogCtx.tr(
                            'Vui lòng nhập mật khẩu hiện tại và mật khẩu mới tối thiểu 6 ký tự.',
                            'Please enter current password and a new password of at least 6 characters.',
                          );
                        });
                        return;
                      }
                      if (nw != cf) {
                        setDialogState(() {
                          errorMsg = dialogCtx.tr(
                            'Mật khẩu xác nhận không khớp.',
                            'Passwords do not match.',
                          );
                        });
                        return;
                      }
                      setDialogState(() {
                        isSubmitting = true;
                        errorMsg = null;
                      });
                      final res = _isExpertRole
                          ? await AccountApiService().changeExpertPassword(
                              currentPassword: cur,
                              newPassword: nw,
                            )
                          : await AccountApiService()
                              .changePhotographerPassword(
                              currentPassword: cur,
                              newPassword: nw,
                            );
                      if (!dialogCtx.mounted) return;
                      if (res['success'] == true) {
                        Navigator.pop(dialogCtx);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              context.tr(
                                'Đã đổi mật khẩu thành công!',
                                'Password changed successfully!',
                              ),
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                      } else {
                        setDialogState(() {
                          isSubmitting = false;
                          errorMsg = res['message']?.toString() ??
                              dialogCtx.tr(
                                'Không thể đổi mật khẩu.',
                                'Unable to change password.',
                              );
                        });
                      }
                    },
              child: Text(dialogCtx.tr('Cập nhật', 'Update')),
            ),
          ],
        ),
      ),
    );
    currentCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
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
      onOpenChangePassword: _showChangePasswordDialog,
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

  void _openExpertWorkshops() {
    if (ExpertNavigationScreen.trySwitchTab(
      context,
      ExpertNavigationScreen.scheduleTabIndex,
    )) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ExpertScheduleScreen()),
    ).then((_) {
      if (mounted) _loadProfileApiStats();
    });
  }

  void _openExpertArticles() {
    if (ExpertNavigationScreen.trySwitchTab(
      context,
      ExpertNavigationScreen.articlesTabIndex,
    )) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ExpertArticlesScreen()),
    ).then((_) {
      if (mounted) _loadProfileApiStats();
    });
  }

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
                location: _location,
                expertise: _expertise,
                isExpertRole: _isExpertRole,
                totalBookingsCount: _totalBookingsCount,
                totalSubscriptionsCount: _totalSubscriptionsCount,
                totalPostsCount: _loadedMyCommunityPosts.length,
                totalWorkshopsCount: _totalExpertWorkshopsCount,
                totalArticlesCount: _totalExpertArticlesCount,
                averageReviewLabel: _averageReviewLabel,
                onChangeAvatarTap: _showChangeAvatarModal,
                onBookingsTap: _showBookingHistoryModal,
                onSubscriptionsTap: _openServicePackages,
                onPostsTap: _showMyPostsModal,
                onReviewsTap: _showMyReviewsModal,
                onWorkshopsTap: _isExpertRole ? _openExpertWorkshops : null,
                onArticlesTap: _isExpertRole ? _openExpertArticles : null,
              ),
              const SizedBox(height: 24),
              ProfileSettingsMenu(
                isExpertRole: _isExpertRole,
                onEditProfile: _showEditProfileModal,
                onBookingHistory: _showBookingHistoryModal,
                onPaymentHistory:
                    !_isExpertRole ? _showPaymentHistoryModal : null,
                onBookingCases: !_isExpertRole ? _openBookingCases : null,
                onServicePackages: _openServicePackages,
                onSavedList: _showSavedListModal,
                onDigitalCollections:
                    !_isExpertRole ? _openDigitalCollections : null,
                onExpertArticles: _isExpertRole ? _openExpertArticles : null,
                onExpertEquipmentReviews: _isExpertRole
                    ? () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const ExpertEquipmentReviewsScreen(),
                          ),
                        );
                      }
                    : null,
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
