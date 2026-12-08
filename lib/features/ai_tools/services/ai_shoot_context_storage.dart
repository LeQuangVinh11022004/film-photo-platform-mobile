import 'dart:convert';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../auth/services/auth_service.dart';
import 'ai_api_service.dart';

class SavedShootContext {
  final String id;
  final String name;
  final PhotographyChatContextDTO context;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SavedShootContext({
    required this.id,
    required this.name,
    required this.context,
    required this.createdAt,
    required this.updatedAt,
  });

  SavedShootContext copyWith({
    String? id,
    String? name,
    PhotographyChatContextDTO? context,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SavedShootContext(
      id: id ?? this.id,
      name: name ?? this.name,
      context: context ?? this.context,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'context': {
          'subject': context.subject,
          'location': context.location,
          'availableLight': context.availableLight,
          'filmStock': context.filmStock,
          'camera': context.camera,
          'lens': context.lens,
          'experienceLevel': context.experienceLevel,
          if (context.additionalEquipment.isNotEmpty)
            'additionalEquipment': context.additionalEquipment,
        },
      };

  factory SavedShootContext.fromJson(Map<String, dynamic> json) {
    final rawCtx = json['context'];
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

    final createdAt = DateTime.tryParse(json['createdAt']?.toString() ?? '')
            ?.toLocal() ??
        DateTime.now();
    final updatedAt = DateTime.tryParse(json['updatedAt']?.toString() ?? '')
            ?.toLocal() ??
        createdAt;

    return SavedShootContext(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      context: ctx,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class SaveShootContextResult {
  final bool saved;
  final bool limitReached;
  final SavedShootContext? item;
  final List<SavedShootContext> contexts;

  const SaveShootContextResult({
    required this.saved,
    this.limitReached = false,
    this.item,
    required this.contexts,
  });
}

/// Lưu trữ cục bộ tối đa [maxSavedContexts] ngữ cảnh buổi chụp bằng SharedPreferences,
/// tách riêng theo từng userId để tái sử dụng cho các phiên chat khác.
class AiShootContextStorage {
  static const String _keyPrefix = 'ai_saved_shoot_contexts_v1_';
  static const int maxSavedContexts = 10;

  static String _storageKey(String? userId) {
    final resolved = (userId ?? AuthService().currentUser?.userId ?? '').trim();
    return '$_keyPrefix${resolved.isNotEmpty ? resolved.toLowerCase() : 'guest'}';
  }

  static String _generateId() =>
      DateTime.now().microsecondsSinceEpoch.toString();

  static String buildDefaultName(PhotographyChatContextDTO ctx) {
    final subject = (ctx.subject ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (subject.isNotEmpty) {
      return subject.length <= 50 ? subject : '${subject.substring(0, 47)}...';
    }

    final fallbackParts = <String>[
      if ((ctx.location ?? '').trim().isNotEmpty) ctx.location!.trim(),
      if ((ctx.filmStock ?? '').trim().isNotEmpty) ctx.filmStock!.trim(),
      if ((ctx.camera ?? '').trim().isNotEmpty) ctx.camera!.trim(),
      if ((ctx.availableLight ?? '').trim().isNotEmpty)
        ctx.availableLight!.trim(),
      if ((ctx.lens ?? '').trim().isNotEmpty) ctx.lens!.trim(),
      ...ctx.nonEmptyAdditionalEquipment,
    ];
    if (fallbackParts.isNotEmpty) {
      final joined = fallbackParts.take(2).join(' • ');
      return joined.length <= 50 ? joined : '${joined.substring(0, 47)}...';
    }
    return appTr('Ngữ cảnh buổi chụp', 'Shoot context');
  }

  Future<List<SavedShootContext>> loadContexts({String? userId}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey(userId));
      if (raw == null || raw.trim().isEmpty) return [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];

      final contexts = decoded
          .whereType<Map<String, dynamic>>()
          .map(SavedShootContext.fromJson)
          .where((c) => c.id.isNotEmpty)
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return contexts;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AiShootContextStorage.loadContexts error: $e');
      }
      return [];
    }
  }

  Future<SaveShootContextResult> saveNewContext({
    String? name,
    required PhotographyChatContextDTO context,
    String? userId,
  }) async {
    final existing = await loadContexts(userId: userId);
    if (existing.length >= maxSavedContexts) {
      return SaveShootContextResult(
        saved: false,
        limitReached: true,
        contexts: existing,
      );
    }

    final now = DateTime.now();
    final trimmedName = (name ?? '').trim();
    final item = SavedShootContext(
      id: _generateId(),
      name: trimmedName.isNotEmpty ? trimmedName : buildDefaultName(context),
      context: context,
      createdAt: now,
      updatedAt: now,
    );

    final updated = <SavedShootContext>[item, ...existing]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    await _writeContexts(updated, userId: userId);

    return SaveShootContextResult(
      saved: true,
      item: item,
      contexts: updated,
    );
  }

  Future<List<SavedShootContext>> updateContext({
    required String id,
    String? name,
    required PhotographyChatContextDTO context,
    String? userId,
  }) async {
    final existing = await loadContexts(userId: userId);
    final now = DateTime.now();
    final trimmedName = (name ?? '').trim();

    final updated = existing.map((item) {
      if (item.id != id) return item;
      return item.copyWith(
        name: trimmedName.isNotEmpty ? trimmedName : item.name,
        context: context,
        updatedAt: now,
      );
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    await _writeContexts(updated, userId: userId);
    return updated;
  }

  Future<List<SavedShootContext>> renameContext(
    String id,
    String newName, {
    String? userId,
  }) async {
    final existing = await loadContexts(userId: userId);
    final trimmed = newName.trim();
    final now = DateTime.now();

    final updated = existing.map((item) {
      if (item.id != id) return item;
      return item.copyWith(
        name: trimmed.isNotEmpty ? trimmed : buildDefaultName(item.context),
        updatedAt: now,
      );
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    await _writeContexts(updated, userId: userId);
    return updated;
  }

  Future<List<SavedShootContext>> deleteContext(
    String id, {
    String? userId,
  }) async {
    final existing = await loadContexts(userId: userId);
    final remaining = existing.where((item) => item.id != id).toList();
    await _writeContexts(remaining, userId: userId);
    return remaining;
  }

  Future<void> _writeContexts(
    List<SavedShootContext> contexts, {
    String? userId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(contexts.map((c) => c.toJson()).toList());
      await prefs.setString(_storageKey(userId), encoded);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AiShootContextStorage._writeContexts error: $e');
      }
    }
  }
}
