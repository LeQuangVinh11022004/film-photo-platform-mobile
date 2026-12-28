import 'package:flutter/foundation.dart';

/// Các nhóm dữ liệu cần đồng bộ khi có thay đổi (event-driven, không polling liên tục).
enum DataSyncTopic {
  spaces,
  bookings,
  bookingCases,
  reviews,
  community,
  packages,
  profile,
  workshops,
  articles,
}

/// Event bus nhẹ giúp các màn hình chỉ tải lại dữ liệu trong nền (silent refresh)
/// khi thực sự có dữ liệu mới phát sinh, không làm giật/nháy loading hay ảnh hưởng UX.
class AppDataSyncService extends ChangeNotifier {
  static final AppDataSyncService _instance = AppDataSyncService._internal();
  factory AppDataSyncService() => _instance;
  AppDataSyncService._internal();

  final Map<DataSyncTopic, int> _revisions = {
    for (final topic in DataSyncTopic.values) topic: 0,
  };

  DateTime? _lastBackgroundedAt;
  String? _latestCreatedBookingId;
  int _latestCreatedBookingRevision = 0;

  String? get latestCreatedBookingId => _latestCreatedBookingId;
  int get latestCreatedBookingRevision => _latestCreatedBookingRevision;

  void notifyBookingCreated(String bookingId) {
    _latestCreatedBookingId = bookingId;
    _latestCreatedBookingRevision = revisionOf(DataSyncTopic.bookings) + 1;
    notifyChanged(const {
      DataSyncTopic.bookings,
      DataSyncTopic.spaces,
      DataSyncTopic.profile,
    });
  }

  /// Lấy revision hiện tại của một topic.
  int revisionOf(DataSyncTopic topic) => _revisions[topic] ?? 0;

  /// Kiểm tra xem một trong các [topics] đã có dữ liệu mới so với [seenRevisions] chưa.
  bool hasPendingChanges(
    Iterable<DataSyncTopic> topics,
    Map<DataSyncTopic, int> seenRevisions,
  ) {
    for (final topic in topics) {
      if (revisionOf(topic) > (seenRevisions[topic] ?? 0)) {
        return true;
      }
    }
    return false;
  }

  /// Đánh dấu màn hình đã đồng bộ tới revision mới nhất của các [topics].
  void markSynced(
    Iterable<DataSyncTopic> topics,
    Map<DataSyncTopic, int> seenRevisions,
  ) {
    for (final topic in topics) {
      seenRevisions[topic] = revisionOf(topic);
    }
  }

  /// Phát tín hiệu chỉ cho các topic thực sự có dữ liệu mới.
  void notifyChanged(Iterable<DataSyncTopic> topics) {
    var changed = false;
    for (final topic in topics) {
      _revisions[topic] = (_revisions[topic] ?? 0) + 1;
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  /// Ghi nhận thời điểm app chuyển sang nền để tránh fetch lặp lại khi chỉ chuyển app thoáng qua.
  void markAppPaused() {
    _lastBackgroundedAt = DateTime.now();
  }

  /// Trả về true nếu người dùng vừa quay lại app sau ít nhất [minAwayDuration] (mặc định 15 giây).
  bool shouldRefreshOnResume({
    Duration minAwayDuration = const Duration(seconds: 15),
  }) {
    final pausedAt = _lastBackgroundedAt;
    _lastBackgroundedAt = null;
    if (pausedAt == null) return false;
    return DateTime.now().difference(pausedAt) >= minAwayDuration;
  }

  /// Đặt lại trạng thái đồng bộ khi đăng xuất phiên.
  void reset() {
    for (final topic in DataSyncTopic.values) {
      _revisions[topic] = 0;
    }
    _lastBackgroundedAt = null;
    _latestCreatedBookingId = null;
    _latestCreatedBookingRevision = 0;
  }

  @visibleForTesting
  void resetForTesting() => reset();
}
