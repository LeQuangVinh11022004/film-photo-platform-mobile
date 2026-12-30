import 'dart:convert';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/foundation.dart';
import '../../../core/network/api_client.dart';

String _clampText(String value, int maxLength) {
  final trimmed = value.trim();
  if (trimmed.length <= maxLength) return trimmed;
  return trimmed.substring(0, maxLength);
}

String? _optionalClampedText(String? value, int maxLength) {
  if (value == null) return null;
  final clamped = _clampText(value, maxLength);
  return clamped.isEmpty ? null : clamped;
}

class PhotographyChatMessageDTO {
  final String role; // 'user' | 'assistant'
  final String content;

  const PhotographyChatMessageDTO({
    required this.role,
    required this.content,
  });

  Map<String, dynamic> toJson() => {
        'role': role == 'assistant' ? 'assistant' : 'user',
        'content': _clampText(content, 1200),
      };
}

class PhotographyChatContextDTO {
  final String? subject;
  final String? location;
  final String? availableLight;
  final String? filmStock;
  final String? camera;
  final String? lens;
  final String? experienceLevel;
  final Map<String, String> additionalEquipment;

  const PhotographyChatContextDTO({
    this.subject,
    this.location,
    this.availableLight,
    this.filmStock,
    this.camera,
    this.lens,
    this.experienceLevel,
    this.additionalEquipment = const {},
  });

  bool get isEmpty =>
      (subject == null || subject!.trim().isEmpty) &&
      (location == null || location!.trim().isEmpty) &&
      (availableLight == null || availableLight!.trim().isEmpty) &&
      (filmStock == null || filmStock!.trim().isEmpty) &&
      (camera == null || camera!.trim().isEmpty) &&
      (lens == null || lens!.trim().isEmpty) &&
      (experienceLevel == null || experienceLevel!.trim().isEmpty) &&
      additionalEquipment.values.every((v) => v.trim().isEmpty);

  List<String> get nonEmptyAdditionalEquipment => additionalEquipment.values
      .map((v) => v.trim())
      .where((v) => v.isNotEmpty)
      .toList();

  Map<String, dynamic>? toJsonOrNull() {
    final map = <String, dynamic>{};
    void put(String key, String? raw, int maxLen) {
      final val = _optionalClampedText(raw, maxLen);
      if (val != null) map[key] = val;
    }

    put('subject', subject, 200);
    put('location', location, 150);
    put('availableLight', availableLight, 200);
    put('filmStock', filmStock, 100);
    put('camera', camera, 150);
    put('lens', lens, 150);
    put('experienceLevel', experienceLevel, 50);
    return map.isEmpty ? null : map;
  }
}

/// Normalizes raw conversation turns so they strictly satisfy backend `ValidateHistory`:
/// - Complete `(user, assistant)` pairs only, starting with `'user'`
/// - Non-empty content clamped to 1200 chars
/// - At most 100 messages (last 50 pairs, matching backend `MaxHistoryMessages = 100`)
List<PhotographyChatMessageDTO> normalizePhotographyChatHistory(
  Iterable<PhotographyChatMessageDTO> rawTurns, {
  int maxMessages = 100,
}) {
  final pairs = <PhotographyChatMessageDTO>[];
  PhotographyChatMessageDTO? pendingUser;

  for (final turn in rawTurns) {
    final normalizedContent = _clampText(turn.content, 1200);
    if (normalizedContent.isEmpty) continue;
    final role = turn.role.trim().toLowerCase();
    if (role == 'user') {
      pendingUser = PhotographyChatMessageDTO(
        role: 'user',
        content: normalizedContent,
      );
    } else if (role == 'assistant' && pendingUser != null) {
      pairs.add(pendingUser);
      pairs.add(
        PhotographyChatMessageDTO(
          role: 'assistant',
          content: normalizedContent,
        ),
      );
      pendingUser = null;
    }
  }

  final safeEvenLimit = maxMessages >= 2 ? (maxMessages ~/ 2) * 2 : 2;
  if (pairs.length <= safeEvenLimit) return pairs;
  return pairs.sublist(pairs.length - safeEvenLimit);
}

String formatPhotographyGuide(Map<String, dynamic> guide) {
  final sections = <String>[];
  void addText(String title, Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      sections.add('$title\n${value.trim()}');
    }
  }

  void addList(String title, Object? value) {
    if (value is List) {
      final items =
          value.whereType<String>().where((item) => item.trim().isNotEmpty);
      if (items.isNotEmpty) {
        sections.add('$title\n${items.map((item) => '• $item').join('\n')}');
      }
    }
  }

  addText(appTr('Ý tưởng', 'Concept'), guide['concept']);
  addList(appTr('Bố cục', 'Composition'), guide['compositionTips']);
  addList(appTr('Ánh sáng', 'Lighting'), guide['lightingSetup']);
  final settings = guide['cameraSettings'];
  if (settings is Map<String, dynamic>) {
    final values = <String>[];
    for (final entry in {
      appTr('Khẩu độ', 'Aperture'): settings['aperture'],
      appTr('Tốc độ màn trập', 'Shutter speed'): settings['shutterSpeed'],
      'ISO': settings['iso'],
    }.entries) {
      if (entry.value is String && (entry.value as String).trim().isNotEmpty) {
        values.add('${entry.key}: ${entry.value}');
      }
    }
    if (values.isNotEmpty) {
      sections.add(
        '${appTr('Thông số máy ảnh', 'Camera settings')}\n${values.join('\n')}',
      );
    }
  }
  addList(appTr('Danh sách ảnh', 'Shot list'), guide['shotList']);
  addText(appTr('Lưu ý an toàn', 'Safety note'), guide['safetyNote']);
  return sections.join('\n\n');
}

class AiApiService {
  static final AiApiService _instance = AiApiService._internal();
  factory AiApiService() => _instance;
  AiApiService._internal();

  /// Khớp trên mức trần `Gemini:TimeoutSeconds` tối đa 120s của Backend
  /// (cho phép Backend hoàn tất chuỗi model chính -> fallback `gemini-3.5-flash-lite` + retry 503).
  static const Duration defaultRequestTimeout = Duration(seconds: 125);

  final ApiClient _apiClient = ApiClient();

  String _extractAiErrorMessage(
    dynamic response, {
    required String fallback,
  }) {
    final extracted = ApiClient.extractErrorMessage(
      response,
      fallback: fallback,
    );
    if (isAppEnglish) return extracted;

    switch (extracted.trim()) {
      case 'The AI request limit was reached. Please try again later.':
        return 'Trợ lý AI đã chạm giới hạn lượt gọi tạm thời. Vui lòng thử lại sau ít phút.';
      case 'The photography assistant is temporarily busy. Please try again shortly.':
      case 'The photography guide is temporarily busy. Please try again shortly.':
        return 'Trợ lý nhiếp ảnh AI đang tạm bận. Vui lòng thử lại sau giây lát.';
      case 'Photography chat is not available right now.':
      case 'AI guidance is temporarily unavailable.':
        return 'Trợ lý nhiếp ảnh AI hiện tạm thời chưa khả dụng. Vui lòng thử lại sau.';
      case 'AI guidance is not configured yet.':
        return 'Dịch vụ AI trên máy chủ hiện chưa được cấu hình.';
      case 'The photography assistant took too long to respond.':
      case 'The photography guide took too long to respond.':
        return 'Trợ lý AI phản hồi quá thời gian chờ. Vui lòng thử lại.';
      case 'The photography assistant could not reach its AI service.':
      case 'The photography guide could not reach its AI service.':
        return 'Máy chủ tạm thời không thể kết nối tới dịch vụ AI.';
      case 'The photography assistant received an invalid response from its AI service.':
      case 'The photography guide received an invalid response from its AI service.':
        return 'Dịch vụ AI trả về dữ liệu chưa hợp lệ. Vui lòng thử lại.';
      default:
        return extracted;
    }
  }

  /// POST /api/ai/photography-chat (Role: PHOTOGRAPHER)
  /// Trò chuyện nhiều lượt với trợ lý nhiếp ảnh film AI.
  Future<Map<String, dynamic>> sendPhotographyChat({
    required String message,
    List<PhotographyChatMessageDTO> history = const [],
    PhotographyChatContextDTO? context,
  }) async {
    final safeMessage = _clampText(message, 1200);
    if (safeMessage.isEmpty) {
      return {
        'success': false,
        'message': appTr(
          'Vui lòng nhập nội dung câu hỏi.',
          'Please enter a chat message.',
        ),
      };
    }

    final safeHistory = normalizePhotographyChatHistory(history);
    final payload = <String, dynamic>{
      'message': safeMessage,
      'history': safeHistory.map((m) => m.toJson()).toList(),
    };
    final contextJson = context?.toJsonOrNull();
    if (contextJson != null) {
      payload['context'] = contextJson;
    }

    try {
      final response = await _apiClient.post(
        '/api/ai/photography-chat',
        body: payload,
        timeout: defaultRequestTimeout,
      );

      if (response.statusCode == 200) {
        final data = ApiClient.tryDecodeMap(response);
        final reply = data?['reply']?.toString().trim() ?? '';
        if (reply.isEmpty) {
          return {
            'success': false,
            'message': appTr(
              'Máy chủ không trả về nội dung phản hồi.',
              'Server returned an empty chat reply.',
            ),
          };
        }
        return {
          'success': true,
          'reply': reply,
        };
      }

      return {
        'success': false,
        'statusCode': response.statusCode,
        'message': _extractAiErrorMessage(
          response,
          fallback: appTr(
            'Không thể nhận phản hồi từ AI (Mã lỗi: ${response.statusCode}).',
            'Unable to get AI chat reply (Status: ${response.statusCode}).',
          ),
        ),
      };
    } catch (e) {
      if (kDebugMode) print('AiApiService sendPhotographyChat error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối máy chủ hoặc yêu cầu AI quá thời gian chờ.',
          'Server connection error or AI request timed out.',
        ),
      };
    }
  }

  /// POST /api/ai/photography-guide (Role: PHOTOGRAPHER)
  /// Sinh bản hướng dẫn chụp ảnh film có cấu trúc theo chủ đề.
  Future<Map<String, dynamic>> getPhotographyGuide({
    required String theme,
    required String location,
    required String availableLight,
    required String equipment,
    required String experienceLevel,
  }) async {
    final safeTheme = _clampText(theme, 200);
    if (safeTheme.isEmpty) {
      return {
        'success': false,
        'message': appTr(
          'Vui lòng nhập chủ đề chụp ảnh.',
          'Please enter a photography theme.',
        ),
      };
    }

    try {
      final response = await _apiClient.post(
        '/api/ai/photography-guide',
        body: {
          'theme': safeTheme,
          'location': _clampText(location, 200),
          'availableLight': _clampText(availableLight, 500),
          'equipment': _clampText(equipment, 1000),
          'experienceLevel': _clampText(experienceLevel, 50),
        },
        timeout: defaultRequestTimeout,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is! Map<String, dynamic>) {
          return {
            'success': false,
            'message': appTr(
              'Máy chủ trả về hướng dẫn không hợp lệ.',
              'Server returned an invalid photography guide.',
            ),
          };
        }
        final guide = formatPhotographyGuide(data);
        if (guide.isEmpty) {
          return {
            'success': false,
            'message': appTr(
              'Máy chủ không trả về nội dung hướng dẫn.',
              'Server returned an empty photography guide.',
            ),
          };
        }
        return {
          'success': true,
          'guide': guide,
        };
      } else {
        return {
          'success': false,
          'statusCode': response.statusCode,
          'message': _extractAiErrorMessage(
            response,
            fallback: appTr(
              'Không thể lấy hướng dẫn từ AI (Mã lỗi: ${response.statusCode}).',
              'Unable to get AI photography guide (Status: ${response.statusCode}).',
            ),
          ),
        };
      }
    } catch (e) {
      if (kDebugMode) print('AiApiService getPhotographyGuide error: $e');
      return {
        'success': false,
        'message': appTr(
          'Lỗi kết nối máy chủ hoặc yêu cầu AI quá thời gian chờ.',
          'Server connection error or AI request timed out.',
        ),
      };
    }
  }
}
