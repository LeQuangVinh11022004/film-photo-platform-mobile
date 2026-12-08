import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../services/ai_api_service.dart';

class AiShootContextResult {
  final PhotographyChatContextDTO context;
  final String? generateGuideTheme;

  const AiShootContextResult({
    required this.context,
    this.generateGuideTheme,
  });
}

Future<AiShootContextResult?> showAiShootContextSheet({
  required BuildContext context,
  required PhotographyChatContextDTO initialContext,
}) {
  return showModalBottomSheet<AiShootContextResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => _AiShootContextSheetBody(
      initialContext: initialContext,
    ),
  );
}

class _AiShootContextSheetBody extends StatefulWidget {
  final PhotographyChatContextDTO initialContext;

  const _AiShootContextSheetBody({required this.initialContext});

  @override
  State<_AiShootContextSheetBody> createState() =>
      _AiShootContextSheetBodyState();
}

class _AiShootContextSheetBodyState extends State<_AiShootContextSheetBody> {
  late final TextEditingController _subjectCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _lightCtrl;
  late final TextEditingController _filmCtrl;
  late final TextEditingController _cameraCtrl;
  late final TextEditingController _lensCtrl;
  late String _experience;

  @override
  void initState() {
    super.initState();
    final ctx = widget.initialContext;
    _subjectCtrl = TextEditingController(text: ctx.subject ?? '');
    _locationCtrl = TextEditingController(text: ctx.location ?? '');
    _lightCtrl = TextEditingController(text: ctx.availableLight ?? '');
    _filmCtrl = TextEditingController(text: ctx.filmStock ?? '');
    _cameraCtrl = TextEditingController(text: ctx.camera ?? '');
    _lensCtrl = TextEditingController(text: ctx.lens ?? '');
    _experience = (ctx.experienceLevel ?? '').trim().isNotEmpty
        ? ctx.experienceLevel!.trim()
        : 'Beginner';
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _locationCtrl.dispose();
    _lightCtrl.dispose();
    _filmCtrl.dispose();
    _cameraCtrl.dispose();
    _lensCtrl.dispose();
    super.dispose();
  }

  PhotographyChatContextDTO _buildContextDto() {
    return PhotographyChatContextDTO(
      subject: _subjectCtrl.text,
      location: _locationCtrl.text,
      availableLight: _lightCtrl.text,
      filmStock: _filmCtrl.text,
      camera: _cameraCtrl.text,
      lens: _lensCtrl.text,
      experienceLevel: _experience,
    );
  }

  Widget _buildField({
    required BuildContext context,
    required TextEditingController controller,
    required String label,
    required String hint,
    required int maxLength,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          counterText: '',
          filled: true,
          fillColor: context.inputColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + math.max(bottomInset, keyboardInset),
        ),
        child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    context.tr(
                      'Thông Số Buổi Chụp (Tùy Chọn)',
                      'Shoot Context (Optional)',
                    ),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _subjectCtrl.clear();
                    _locationCtrl.clear();
                    _lightCtrl.clear();
                    _filmCtrl.clear();
                    _cameraCtrl.clear();
                    _lensCtrl.clear();
                    setState(() => _experience = 'Beginner');
                  },
                  child: Text(context.tr('Xóa trắng', 'Clear')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildField(
              context: context,
              controller: _subjectCtrl,
              label: context.tr('Chủ đề / Chủ thể', 'Subject / Theme'),
              hint: context.tr(
                'VD: Chân dung áo dài cổ điển',
                'e.g., Vintage portrait',
              ),
              maxLength: 200,
            ),
            _buildField(
              context: context,
              controller: _locationCtrl,
              label: context.tr('Địa điểm', 'Location'),
              hint: context.tr(
                'VD: Quán cà phê tối / Studio',
                'e.g., Cozy cafe / Studio',
              ),
              maxLength: 150,
            ),
            _buildField(
              context: context,
              controller: _lightCtrl,
              label: context.tr('Ánh sáng', 'Available light'),
              hint: context.tr(
                'VD: Nắng chiều qua cửa sổ',
                'e.g., Afternoon window light',
              ),
              maxLength: 200,
            ),
            Row(
              children: [
                Expanded(
                  child: _buildField(
                    context: context,
                    controller: _filmCtrl,
                    label: context.tr('Cuộn film', 'Film stock'),
                    hint: 'Kodak Portra 400',
                    maxLength: 100,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildField(
                    context: context,
                    controller: _cameraCtrl,
                    label: context.tr('Máy ảnh', 'Camera'),
                    hint: 'Canon AE-1',
                    maxLength: 150,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _buildField(
                    context: context,
                    controller: _lensCtrl,
                    label: context.tr('Ống kính', 'Lens'),
                    hint: '50mm f/1.8',
                    maxLength: 150,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<String>(
                      initialValue: _experience,
                      decoration: InputDecoration(
                        labelText: context.tr('Kinh nghiệm', 'Experience'),
                        filled: true,
                        fillColor: context.inputColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'Beginner',
                          child: Text(context.tr('Mới bắt đầu', 'Beginner')),
                        ),
                        DropdownMenuItem(
                          value: 'Intermediate',
                          child:
                              Text(context.tr('Trung bình', 'Intermediate')),
                        ),
                        DropdownMenuItem(
                          value: 'Advanced',
                          child: Text(context.tr('Nâng cao', 'Advanced')),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _experience = val);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      final theme = _subjectCtrl.text.trim();
                      Navigator.pop(
                        context,
                        AiShootContextResult(
                          context: _buildContextDto(),
                          generateGuideTheme: theme.isNotEmpty ? theme : null,
                        ),
                      );
                    },
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: Text(
                      context.tr('Tạo Shot Guide', 'Generate Guide'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.pop(
                        context,
                        AiShootContextResult(context: _buildContextDto()),
                      );
                    },
                    child: Text(context.tr('Lưu ngữ cảnh', 'Save context')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    );
  }
}
