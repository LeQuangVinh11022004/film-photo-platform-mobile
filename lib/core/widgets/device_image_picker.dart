import 'dart:io';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/image_utils.dart';

class DeviceImagePicker {
  /// Mở thư viện ảnh trên thiết bị bằng image_picker.
  /// Trả về **đường dẫn file thật** (`/data/...`, `/private/...`, `C:\...`) để caller có thể
  /// dùng trực tiếp với `File(path)` / `XFile(path)`.
  ///
  /// Lưu ý: không trả về `file://` URI ở đây. `XFile('file://...')` sẽ gọi `readAsBytes()`
  /// với đúng chuỗi đó và ném `PathNotFoundException`.
  static Future<String?> pickImageFromDevice(
    BuildContext context, {
    required String title,
  }) async {
    final ImagePicker picker = ImagePicker();

    try {
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 1600,
      );

      if (image != null && image.path.trim().isNotEmpty) {
        final rawPath = image.path.trim();
        final localPath = SafeNetworkImage.extractLocalFilePath(rawPath) ?? rawPath;
        final file = File(localPath);
        if (file.existsSync()) return file.path;
        return localPath;
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Lỗi khi mở thư viện ảnh. Vui lòng cấp quyền truy cập.',
                'Failed to open photo library. Please grant access permission.',
              ),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    return null;
  }
}
