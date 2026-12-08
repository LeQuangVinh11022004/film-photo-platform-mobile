import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../auth/services/auth_service.dart';
import 'ai_api_service.dart';

class AiChatMessageModel {
  final bool isUser;
  final List<String> variants;
  int activeVariantIndex;
  String displayedText;
  final String time;
  final bool isWelcome;
  final bool isError;
  final String? guideTheme;
  bool isStreaming;

  AiChatMessageModel({
    required this.isUser,
    required String fullText,
    List<String>? variants,
    int? activeVariantIndex,
    String? displayedText,
    required this.time,
    this.isWelcome = false,
    this.isError = false,
    this.guideTheme,
    this.isStreaming = false,
  })  : variants = (variants != null && variants.isNotEmpty)
            ? List<String>.from(variants)
            : <String>[fullText],
        activeVariantIndex = (variants != null && variants.isNotEmpty)
            ? (activeVariantIndex ?? (variants.length - 1))
                .clamp(0, variants.length - 1)
            : 0,
        displayedText = displayedText ??
            ((variants != null && variants.isNotEmpty)
                ? variants[(activeVariantIndex ?? (variants.length - 1))
                    .clamp(0, variants.length - 1)]
                : fullText);

  String get fullText => variants[activeVariantIndex];
  int get variantCount => variants.length;
  bool get hasMultipleVariants => variants.length > 1;

  void selectVariant(int index) {
    final safeIndex = index.clamp(0, variants.length - 1);
    activeVariantIndex = safeIndex;
    displayedText = variants[safeIndex];
    isStreaming = false;
  }

  void appendVariant(String newReply, {bool startStreaming = true}) {
    variants.add(newReply);
    activeVariantIndex = variants.length - 1;
    displayedText = startStreaming ? '' : newReply;
    isStreaming = startStreaming;
  }

  Map<String, dynamic> toJson() => {
        'isUser': isUser,
        'fullText': fullText,
        if (variants.length > 1) 'variants': variants,
        if (variants.length > 1) 'activeVariantIndex': activeVariantIndex,
        'time': time,
        'isWelcome': isWelcome,
        'isError': isError,
        if (guideTheme != null) 'guideTheme': guideTheme,
      };

  factory AiChatMessageModel.fromJson(Map<String, dynamic> json) {
    final text = json['fullText']?.toString() ?? '';
    final rawVariants = (json['variants'] as List<dynamic>?)
        ?.map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final activeIdx = (json['activeVariantIndex'] as num?)?.toInt();

    return AiChatMessageModel(
      isUser: json['isUser'] == true,
      fullText: text,
      variants: (rawVariants != null && rawVariants.isNotEmpty)
          ? rawVariants
          : null,
      activeVariantIndex: activeIdx,
      time: json['time']?.toString() ?? '',
      isWelcome: json['isWelcome'] == true,
      isError: json['isError'] == true,
      guideTheme: json['guideTheme']?.toString(),
      isStreaming: false,
    );
  }
}

class AiChatSession {
  final String id;
  final String title;
  final bool isCustomTitle;
  final DateTime updatedAt;
  final List<AiChatMessageModel> messages;
  final PhotographyChatContextDTO chatContext;

  const AiChatSession({
    required this.id,
    required this.title,
    this.isCustomTitle = false,
    required this.updatedAt,
    required this.messages,
    this.chatContext = const PhotographyChatContextDTO(),
  });

  int get userMessageCount => messages.where((m) => m.isUser).length;

  AiChatSession copyWith({
    String? id,
    String? title,
    bool? isCustomTitle,
    DateTime? updatedAt,
    List<AiChatMessageModel>? messages,
    PhotographyChatContextDTO? chatContext,
  }) {
    return AiChatSession(
      id: id ?? this.id,
      title: title ?? this.title,
      isCustomTitle: isCustomTitle ?? this.isCustomTitle,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
      chatContext: chatContext ?? this.chatContext,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isCustomTitle': isCustomTitle,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'messages': messages.map((m) => m.toJson()).toList(),
        'chatContext': {
          'subject': chatContext.subject,
          'location': chatContext.location,
          'availableLight': chatContext.availableLight,
          'filmStock': chatContext.filmStock,
          'camera': chatContext.camera,
          'lens': chatContext.lens,
          'experienceLevel': chatContext.experienceLevel,
          if (chatContext.additionalEquipment.isNotEmpty)
            'additionalEquipment': chatContext.additionalEquipment,
        },
      };

  factory AiChatSession.fromJson(Map<String, dynamic> json) {
    final rawMessages = (json['messages'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .map(AiChatMessageModel.fromJson)
            .toList() ??
        <AiChatMessageModel>[];

    final rawCtx = json['chatContext'];
    final rawAdditional =
        rawCtx is Map<String, dynamic> ? rawCtx['additionalEquipment'] : null;
    final additionalEquipment = rawAdditional is Map
        ? rawAdditional.map(
            (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
          )
        : const <String, String>{};
    final ctx = rawCtx is Map<String, dynamic>
        ? PhotographyChatContextDTO(
            subject: rawCtx['subject']?.toString(),
            location: rawCtx['location']?.toString(),
            availableLight: rawCtx['availableLight']?.toString(),
            filmStock: rawCtx['filmStock']?.toString(),
            camera: rawCtx['camera']?.toString(),
            lens: rawCtx['lens']?.toString(),
            experienceLevel: rawCtx['experienceLevel']?.toString(),
            additionalEquipment: additionalEquipment,
          )
        : const PhotographyChatContextDTO();

    return AiChatSession(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      isCustomTitle: json['isCustomTitle'] == true,
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '')
              ?.toLocal() ??
          DateTime.now(),
      messages: rawMessages,
      chatContext: ctx,
    );
  }
}

/// Lưu trữ cục bộ các phiên chat AI bằng SharedPreferences, tách riêng theo từng userId.
class AiChatSessionStorage {
  static const String _keyPrefix = 'ai_chat_sessions_v1_';
  static const int maxSessions = 20;
  static const int maxMessagesPerSession = 100;

  static String _storageKey(String? userId) {
    final resolved = (userId ?? AuthService().currentUser?.userId ?? '').trim();
    return '$_keyPrefix${resolved.isNotEmpty ? resolved.toLowerCase() : 'guest'}';
  }

  /// Tạo tiêu đề ngắn gọn từ câu hỏi đầu tiên của người dùng.
  static String buildTitleFromMessages(List<AiChatMessageModel> messages) {
    final firstUser = messages.where((m) => m.isUser).firstOrNull;
    if (firstUser == null) return '';
    final raw = (firstUser.guideTheme ?? firstUser.fullText)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (raw.length <= 60) return raw;
    return '${raw.substring(0, 57)}...';
  }

  /// Đọc danh sách các phiên chat đã lưu (mới nhất lên đầu).
  Future<List<AiChatSession>> loadSessions({String? userId}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey(userId));
      if (raw == null || raw.trim().isEmpty) return [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];

      final sessions = decoded
          .whereType<Map<String, dynamic>>()
          .map(AiChatSession.fromJson)
          .where((s) => s.id.isNotEmpty && s.messages.isNotEmpty)
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return sessions;
    } catch (e) {
      if (kDebugMode) debugPrint('AiChatSessionStorage.loadSessions error: $e');
      return [];
    }
  }

  /// Lưu hoặc cập nhật một phiên chat, tự động giới hạn số phiên và số tin nhắn.
  Future<List<AiChatSession>> saveSession(
    AiChatSession session, {
    String? userId,
  }) async {
    final trimmedMessages = _trimMessages(session.messages);
    final sanitized = session.copyWith(
      title: session.title.trim().isNotEmpty
          ? session.title.trim()
          : buildTitleFromMessages(trimmedMessages),
      messages: trimmedMessages,
    );

    final existing = await loadSessions(userId: userId);
    final updated = <AiChatSession>[
      sanitized,
      ...existing.where((s) => s.id != sanitized.id),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    final capped = updated.length > maxSessions
        ? updated.sublist(0, maxSessions)
        : updated;

    await _writeSessions(capped, userId: userId);
    return capped;
  }

  /// Đổi tên một phiên chat theo [sessionId].
  /// Nếu [newTitle] rỗng, tự động đặt lại theo câu hỏi đầu tiên của người dùng.
  Future<List<AiChatSession>> renameSession(
    String sessionId,
    String newTitle, {
    String? userId,
  }) async {
    final existing = await loadSessions(userId: userId);
    final trimmed = newTitle.trim();
    final updated = existing.map((s) {
      if (s.id != sessionId) return s;
      if (trimmed.isEmpty) {
        return s.copyWith(
          title: buildTitleFromMessages(s.messages),
          isCustomTitle: false,
        );
      }
      return s.copyWith(
        title: trimmed,
        isCustomTitle: true,
      );
    }).toList();
    await _writeSessions(updated, userId: userId);
    return updated;
  }

  /// Xóa một phiên chat theo [sessionId].
  Future<List<AiChatSession>> deleteSession(
    String sessionId, {
    String? userId,
  }) async {
    final existing = await loadSessions(userId: userId);
    final remaining = existing.where((s) => s.id != sessionId).toList();
    await _writeSessions(remaining, userId: userId);
    return remaining;
  }

  /// Xóa toàn bộ phiên chat của user hiện tại.
  Future<void> clearAllSessions({String? userId}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey(userId));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AiChatSessionStorage.clearAllSessions error: $e');
      }
    }
  }

  List<AiChatMessageModel> _trimMessages(List<AiChatMessageModel> messages) {
    if (messages.length <= maxMessagesPerSession + 1) return messages;
    final hasWelcome = messages.isNotEmpty && messages.first.isWelcome;
    if (hasWelcome) {
      return [
        messages.first,
        ...messages.sublist(messages.length - maxMessagesPerSession),
      ];
    }
    return messages.sublist(messages.length - maxMessagesPerSession);
  }

  Future<void> _writeSessions(
    List<AiChatSession> sessions, {
    String? userId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(sessions.map((s) => s.toJson()).toList());
      await prefs.setString(_storageKey(userId), encoded);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AiChatSessionStorage._writeSessions error: $e');
      }
    }
  }
}
