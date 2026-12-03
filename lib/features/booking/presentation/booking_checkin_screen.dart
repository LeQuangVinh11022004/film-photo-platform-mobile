import 'package:flutter/material.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';

class BookingCheckinScreen extends StatelessWidget {
  const BookingCheckinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Check-in / Check-out', 'Check-in / Check-out')),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.tr(
              'Vui lòng liên hệ nhà cung cấp để check-in hoặc check-out. '
              'Ứng dụng chưa hỗ trợ thao tác này.',
              'Please contact the provider to check in or check out. '
              'This action is not yet supported in the app.',
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
