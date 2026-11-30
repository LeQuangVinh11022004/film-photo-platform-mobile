import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

enum SupportedUploadImageFormat {
  jpg(extension: '.jpg', mimeType: 'image/jpeg'),
  png(extension: '.png', mimeType: 'image/png'),
  webp(extension: '.webp', mimeType: 'image/webp');

  final String extension;
  final String mimeType;

  const SupportedUploadImageFormat({
    required this.extension,
    required this.mimeType,
  });
}

class PreparedUploadImage {
  final Uint8List bytes;
  final String filename;
  final String mimeType;
  final SupportedUploadImageFormat format;
  final bool wasConverted;

  const PreparedUploadImage({
    required this.bytes,
    required this.filename,
    required this.mimeType,
    required this.format,
    required this.wasConverted,
  });

  XFile toXFile() {
    return XFile.fromData(
      bytes,
      name: filename,
      path: filename,
      mimeType: mimeType,
    );
  }
}

/// Chuẩn hóa và chuyển đổi ảnh sang một trong 3 định dạng API hỗ trợ:
/// `jpg`, `webp`, `png`.
///
/// - Nếu dữ liệu ảnh đã là `jpg`, `png`, hoặc `webp` (kiểm tra theo magic bytes),
///   giữ nguyên bytes gốc và chuẩn hóa đuôi file (`.jpg`, `.png`, `.webp`) + MIME type.
/// - Nếu ảnh thuộc định dạng khác (vd: `.heic`, `.heif`, `.gif`, `.bmp`, `.avif`, ...),
///   tự động decode bằng codec native của Flutter (`dart:ui`) và encode sang `.png`.
class ImageUploadConverter {
  static const int defaultMaxDimension = 1920;

  /// Nhận diện định dạng ảnh thật từ magic bytes (header nhị phân).
  static SupportedUploadImageFormat? detectFormatFromBytes(Uint8List bytes) {
    // JPEG: FF D8 FF
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return SupportedUploadImageFormat.jpg;
    }

    // PNG: 89 50 4E 47 0D 0A 1A 0A
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return SupportedUploadImageFormat.png;
    }

    // WEBP: "RIFF" + 4 bytes size + "WEBP"
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 && // R
        bytes[1] == 0x49 && // I
        bytes[2] == 0x46 && // F
        bytes[3] == 0x46 && // F
        bytes[8] == 0x57 && // W
        bytes[9] == 0x45 && // E
        bytes[10] == 0x42 && // B
        bytes[11] == 0x50) {
      // P
      return SupportedUploadImageFormat.webp;
    }

    return null;
  }

  /// Kiểm tra phần mở rộng tên file có thuộc 3 định dạng API nhận (`jpg`, `webp`, `png`) không.
  static SupportedUploadImageFormat? detectFormatFromFilename(String filename) {
    final lower = filename.trim().toLowerCase();
    if (lower.endsWith('.jpg')) return SupportedUploadImageFormat.jpg;
    if (lower.endsWith('.png')) return SupportedUploadImageFormat.png;
    if (lower.endsWith('.webp')) return SupportedUploadImageFormat.webp;
    return null;
  }

  /// Chuẩn hóa tên file sang phần mở rộng mong muốn (`.jpg`, `.png`, `.webp`).
  static String normalizeFilename(String rawName, String targetExtension) {
    final ext = targetExtension.startsWith('.')
        ? targetExtension.toLowerCase()
        : '.${targetExtension.toLowerCase()}';
    final cleaned = rawName.trim().split(RegExp(r'[/\\]')).last.trim();
    if (cleaned.isEmpty) {
      return 'community-image$ext';
    }
    final dotIndex = cleaned.lastIndexOf('.');
    final baseName = dotIndex > 0 ? cleaned.substring(0, dotIndex) : cleaned;
    final safeBase =
        baseName.trim().isEmpty ? 'community-image' : baseName.trim();
    return '$safeBase$ext';
  }

  /// Đảm bảo [file] ở định dạng `jpg`, `webp`, hoặc `png` trước khi upload lên API.
  static Future<PreparedUploadImage> prepareForUpload(
    XFile file, {
    int maxDimension = defaultMaxDimension,
  }) async {
    final rawBytes = await file.readAsBytes();
    final rawName =
        file.name.trim().isNotEmpty ? file.name.trim() : file.path.trim();

    if (rawBytes.isEmpty) {
      throw const FormatException('Tệp hình ảnh rỗng, không thể tải lên.');
    }

    final detectedFormat = detectFormatFromBytes(rawBytes);
    if (detectedFormat != null) {
      final normalizedName = normalizeFilename(
        rawName,
        detectedFormat.extension,
      );
      return PreparedUploadImage(
        bytes: rawBytes,
        filename: normalizedName,
        mimeType: detectedFormat.mimeType,
        format: detectedFormat,
        wasConverted: false,
      );
    }

    // Định dạng không phải JPG/PNG/WEBP (vd: HEIC, HEIF, GIF, BMP, AVIF...) -> chuyển sang PNG
    final pngBytes = await _convertToPngBytes(
      rawBytes,
      maxDimension: maxDimension,
    );
    return PreparedUploadImage(
      bytes: pngBytes,
      filename: normalizeFilename(
        rawName,
        SupportedUploadImageFormat.png.extension,
      ),
      mimeType: SupportedUploadImageFormat.png.mimeType,
      format: SupportedUploadImageFormat.png,
      wasConverted: true,
    );
  }

  static Future<Uint8List> _convertToPngBytes(
    Uint8List sourceBytes, {
    required int maxDimension,
  }) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? image;

    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(sourceBytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);

      int? targetWidth;
      int? targetHeight;
      if (descriptor.width > maxDimension || descriptor.height > maxDimension) {
        if (descriptor.width >= descriptor.height) {
          targetWidth = maxDimension;
        } else {
          targetHeight = maxDimension;
        }
      }

      codec = await descriptor.instantiateCodec(
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
      final frame = await codec.getNextFrame();
      image = frame.image;

      final byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null || byteData.lengthInBytes == 0) {
        throw const FormatException(
          'Không thể chuyển đổi hình ảnh sang định dạng PNG.',
        );
      }

      return byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
    } on FormatException {
      rethrow;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('ImageUploadConverter error: $e');
      }
      throw const FormatException(
        'Định dạng ảnh không được hỗ trợ hoặc tệp bị lỗi. Vui lòng chọn ảnh JPG, PNG hoặc WEBP.',
      );
    } finally {
      image?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }
}
