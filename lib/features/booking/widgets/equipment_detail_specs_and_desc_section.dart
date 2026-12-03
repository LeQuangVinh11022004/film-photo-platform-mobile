import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';

class EquipmentSpecEntry {
  final String label;
  final String value;

  const EquipmentSpecEntry({
    required this.label,
    required this.value,
  });
}

class EquipmentDetailSpecsAndDescSection extends StatelessWidget {
  final String description;
  final String? specificationsJson;

  const EquipmentDetailSpecsAndDescSection({
    super.key,
    required this.description,
    this.specificationsJson,
  });

  /// Phân tích `specificationsJson` từ API thành danh sách cặp (Nhãn, Giá trị).
  static List<EquipmentSpecEntry> parseSpecifications(String? rawJson) {
    final trimmed = rawJson?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == '{}' || trimmed == '[]') {
      return const [];
    }

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) {
        final entries = <EquipmentSpecEntry>[];
        decoded.forEach((key, value) {
          final formattedVal = _formatSpecValue(value);
          if (formattedVal.isNotEmpty) {
            entries.add(
              EquipmentSpecEntry(
                label: _humanizeKey(key),
                value: formattedVal,
              ),
            );
          }
        });
        return entries;
      }
      if (decoded is List) {
        final entries = <EquipmentSpecEntry>[];
        for (var i = 0; i < decoded.length; i++) {
          final item = decoded[i];
          if (item is Map<String, dynamic>) {
            final k = (item['key'] ?? item['name'] ?? item['label'] ?? '')
                .toString()
                .trim();
            final v = _formatSpecValue(item['value'] ?? item['detail']);
            if (k.isNotEmpty && v.isNotEmpty) {
              entries.add(EquipmentSpecEntry(label: _humanizeKey(k), value: v));
            }
          } else {
            final v = _formatSpecValue(item);
            if (v.isNotEmpty) {
              entries.add(
                EquipmentSpecEntry(
                  label: appTr('Thông số ${i + 1}', 'Spec ${i + 1}'),
                  value: v,
                ),
              );
            }
          }
        }
        return entries;
      }
    } catch (_) {
      // Nếu không phải JSON chuẩn, hiển thị dạng văn bản thuần
      return [
        EquipmentSpecEntry(
          label: appTr('Chi tiết kỹ thuật', 'Technical details'),
          value: trimmed,
        ),
      ];
    }

    return const [];
  }

  static String _formatSpecValue(dynamic value) {
    if (value == null) return '';
    if (value is bool) {
      return value ? appTr('Có', 'Yes') : appTr('Không', 'No');
    }
    if (value is List) {
      return value
          .map(_formatSpecValue)
          .where((v) => v.isNotEmpty)
          .join(', ');
    }
    if (value is Map) {
      return value.entries
          .map((e) => '${_humanizeKey(e.key.toString())}: ${_formatSpecValue(e.value)}')
          .where((s) => !s.endsWith(': '))
          .join(' • ');
    }
    return value.toString().trim();
  }

  static String _humanizeKey(String rawKey) {
    final cleaned = rawKey.trim();
    if (cleaned.isEmpty) return '';
    final normalized = cleaned.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final knownLabels = <String, String>{
      'brand': appTr('Thương hiệu', 'Brand'),
      'model': appTr('Model', 'Model'),
      'format': appTr('Định dạng film', 'Film format'),
      'filmformat': appTr('Định dạng film', 'Film format'),
      'mount': appTr('Ngàm ống kính', 'Lens mount'),
      'lensmount': appTr('Ngàm ống kính', 'Lens mount'),
      'focallength': appTr('Tiêu cự', 'Focal length'),
      'aperture': appTr('Khẩu độ', 'Aperture'),
      'maxaperture': appTr('Khẩu độ tối đa', 'Max aperture'),
      'shutterspeed': appTr('Tốc độ màn trập', 'Shutter speed'),
      'weight': appTr('Trọng lượng', 'Weight'),
      'power': appTr('Công suất', 'Power'),
      'colortemperature': appTr('Nhiệt độ màu', 'Color temperature'),
      'cri': appTr('Chỉ số CRI', 'CRI'),
      'battery': appTr('Pin / Nguồn', 'Battery / Power'),
      'condition': appTr('Tình trạng', 'Condition'),
      'material': appTr('Chất liệu', 'Material'),
      'dimensions': appTr('Kích thước', 'Dimensions'),
      'iso': appTr('Dải ISO', 'ISO range'),
      'notes': appTr('Ghi chú', 'Notes'),
    };
    if (knownLabels.containsKey(normalized)) {
      return knownLabels[normalized]!;
    }

    final spaced = cleaned
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAllMapped(
          RegExp(r'([a-z])([A-Z])'),
          (m) => '${m[1]} ${m[2]}',
        )
        .trim();
    if (spaced.isEmpty) return cleaned;
    return spaced[0].toUpperCase() + spaced.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    context.isEnglish;
    final specs = parseSpecifications(specificationsJson);
    final trimmedDesc = description.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (trimmedDesc.isNotEmpty) ...[
          const SizedBox(height: 26),
          Text(
            context.tr('Mô tả thiết bị', 'Equipment Description'),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.borderColor),
            ),
            child: Text(
              trimmedDesc,
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: context.textSecColor,
              ),
            ),
          ),
        ],
        if (specs.isNotEmpty) ...[
          const SizedBox(height: 26),
          Text(
            context.tr('Thông số kỹ thuật', 'Specifications'),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.borderColor),
            ),
            child: Column(
              children: specs.asMap().entries.map((entry) {
                final index = entry.key;
                final spec = entry.value;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: index < specs.length - 1
                        ? Border(bottom: BorderSide(color: context.borderColor))
                        : null,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 4,
                        child: Text(
                          spec.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.textSecColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 6,
                        child: Text(
                          spec.value,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: context.textColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    ).animate().fadeIn(delay: 150.ms, duration: 350.ms);
  }
}
