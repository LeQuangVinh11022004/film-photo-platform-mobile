import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Dịch vụ đọc phản hồi AI bằng giọng nói thiết bị (`flutter_tts`),
/// tự động lọc ký tự Markdown và chọn ngôn ngữ vi-VN / en-US phù hợp.
class AiTtsService {
  static final AiTtsService _instance = AiTtsService._internal();
  factory AiTtsService() => _instance;

  final FlutterTts _tts = FlutterTts();
  final ValueNotifier<String?> speakingKey = ValueNotifier<String?>(null);
  bool _isInitialized = false;

  AiTtsService._internal() {
    _tts.setCompletionHandler(() {
      speakingKey.value = null;
    });
    _tts.setCancelHandler(() {
      speakingKey.value = null;
    });
    _tts.setErrorHandler((msg) {
      if (kDebugMode) debugPrint('AiTtsService error: $msg');
      speakingKey.value = null;
    });
  }

  Future<void> _ensureInitialized() async {
    if (_isInitialized) return;
    _isInitialized = true;
    try {
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.setSpeechRate(
        !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS ? 0.5 : 0.52,
      );
      await _tts.awaitSpeakCompletion(false);
    } catch (e) {
      if (kDebugMode) debugPrint('AiTtsService init warning: $e');
    }
  }

  /// Loại bỏ cú pháp Markdown để giọng đọc tự nhiên, không đọc nhầm dấu `*`, `#`, `` ` ``.
  static String stripMarkdownForSpeech(String markdown) {
    var text = markdown.replaceAll('\r\n', '\n');
    // Bỏ khối code fence ```...```
    text = text.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
    // Link [label](url) -> label
    text = text.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\([^\)]+\)'),
      (m) => m.group(1) ?? '',
    );
    // Heading #, blockquote >, horizontal rules ---
    text = text.replaceAll(RegExp(r'^\s*#{1,6}\s+', multiLine: true), '');
    text = text.replaceAll(RegExp(r'^\s*>\s?', multiLine: true), '');
    text = text.replaceAll(RegExp(r'^\s*([-*_]){3,}\s*$', multiLine: true), '');
    // Bullet lists
    text = text.replaceAll(RegExp(r'^\s*[-*•]\s+', multiLine: true), '');
    // Bold, italic, strikethrough, inline code
    text = text.replaceAll(RegExp(r'\*\*\*|\*\*|__|~~|`'), '');
    text = text.replaceAllMapped(
      RegExp(r'\*([^*\n]+)\*'),
      (m) => m.group(1) ?? '',
    );
    // Gộp xuống dòng thành dấu chấm/khoảng nghỉ nhẹ để TTS ngắt câu tự nhiên
    text = text.replaceAll(RegExp(r'\n{2,}'), '. ');
    text = text.replaceAll('\n', ', ');
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text;
  }

  static final RegExp _vietnameseDiacriticsRegex = RegExp(
    r'[àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđĐ]',
  );

  String _detectLanguage(String text) {
    if (_vietnameseDiacriticsRegex.hasMatch(text)) {
      return 'vi-VN';
    }
    return isAppEnglish ? 'en-US' : 'vi-VN';
  }

  /// Bật hoặc dừng đọc cho một tin nhắn theo [key].
  Future<bool> toggleSpeak({
    required String key,
    required String rawText,
  }) async {
    if (speakingKey.value == key) {
      await stop();
      return true;
    }

    final cleanText = stripMarkdownForSpeech(rawText);
    if (cleanText.isEmpty) return false;

    try {
      await _ensureInitialized();
      await _tts.stop();
      final lang = _detectLanguage(cleanText);
      await _tts.setLanguage(lang);
      speakingKey.value = key;
      final res = await _tts.speak(cleanText);
      if (res == 0) {
        speakingKey.value = null;
        return false;
      }
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('AiTtsService.toggleSpeak error: $e');
      speakingKey.value = null;
      return false;
    }
  }

  Future<void> stop() async {
    speakingKey.value = null;
    try {
      await _tts.stop();
    } catch (e) {
      if (kDebugMode) debugPrint('AiTtsService.stop error: $e');
    }
  }
}
