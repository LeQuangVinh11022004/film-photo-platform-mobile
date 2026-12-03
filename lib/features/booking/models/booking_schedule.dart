import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'booking_item.dart';

enum BookingStatus { confirmed, pending, completed, cancelled }

class BookingSchedule {
  final String id;
  final BookingItem item;
  final DateTime bookingDate;
  final String timeSlot;
  final double totalPrice;
  final BookingStatus status;

  BookingSchedule({
    required this.id,
    required this.item,
    required this.bookingDate,
    required this.timeSlot,
    required this.totalPrice,
    required this.status,
  });

  String get statusText {
    switch (status) {
      case BookingStatus.confirmed:
        return appTr('Đã xác nhận', 'Confirmed');
      case BookingStatus.pending:
        return appTr('Chờ xác nhận', 'Pending');
      case BookingStatus.completed:
        return appTr('Đã hoàn thành', 'Completed');
      case BookingStatus.cancelled:
        return appTr('Đã hủy', 'Cancelled');
    }
  }
}
