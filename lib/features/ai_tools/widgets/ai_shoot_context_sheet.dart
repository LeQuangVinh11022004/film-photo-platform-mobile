import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';
import '../../../core/theme/app_colors.dart';
import '../services/ai_api_service.dart';
import '../services/ai_shoot_context_storage.dart';
import 'ai_saved_contexts_sheet.dart';

class AiShootContextResult {
  final PhotographyChatContextDTO context;
  final String? generateGuideTheme;

  const AiShootContextResult({
    required this.context,
    this.generateGuideTheme,
  });
}

class _EquipmentOption {
  final String id;
  final String labelVi;
  final String labelEn;
  final String hintVi;
  final String hintEn;
  final IconData icon;
  final int maxLength;

  const _EquipmentOption({
    required this.id,
    required this.labelVi,
    required this.labelEn,
    required this.hintVi,
    required this.hintEn,
    required this.icon,
    this.maxLength = 150,
  });
}

const List<_EquipmentOption> _kEquipmentOptions = [
  _EquipmentOption(
    id: 'camera',
    labelVi: 'Máy ảnh',
    labelEn: 'Camera',
    hintVi: 'VD: Canon AE-1, Pentax K1000',
    hintEn: 'e.g., Canon AE-1, Pentax K1000',
    icon: Icons.photo_camera_outlined,
    maxLength: 150,
  ),
  _EquipmentOption(
    id: 'lens',
    labelVi: 'Ống kính',
    labelEn: 'Lens',
    hintVi: 'VD: 50mm f/1.8, 35mm f/2',
    hintEn: 'e.g., 50mm f/1.8, 35mm f/2',
    icon: Icons.camera_outlined,
    maxLength: 150,
  ),
  _EquipmentOption(
    id: 'filmStock',
    labelVi: 'Cuộn film',
    labelEn: 'Film stock',
    hintVi: 'VD: Kodak Portra 400, Ilford HP5',
    hintEn: 'e.g., Kodak Portra 400, Ilford HP5',
    icon: Icons.movie_filter_outlined,
    maxLength: 100,
  ),
  _EquipmentOption(
    id: 'flash',
    labelVi: 'Đèn flash',
    labelEn: 'Flash',
    hintVi: 'VD: Godox Lux Junior, flash rời',
    hintEn: 'e.g., Godox Lux Junior, external flash',
    icon: Icons.flash_on_outlined,
    maxLength: 120,
  ),
  _EquipmentOption(
    id: 'tripod',
    labelVi: 'Chân máy',
    labelEn: 'Tripod',
    hintVi: 'VD: Tripod mini, chân máy carbon',
    hintEn: 'e.g., Mini tripod, carbon tripod',
    icon: Icons.straighten_outlined,
    maxLength: 120,
  ),
  _EquipmentOption(
    id: 'filter',
    labelVi: 'Kính lọc',
    labelEn: 'Filter',
    hintVi: 'VD: Black Pro-Mist 1/4, ND, CPL',
    hintEn: 'e.g., Black Pro-Mist 1/4, ND, CPL',
    icon: Icons.lens_blur_outlined,
    maxLength: 120,
  ),
  _EquipmentOption(
    id: 'lightMeter',
    labelVi: 'Đo sáng',
    labelEn: 'Light meter',
    hintVi: 'VD: Sekonic L-308, app đo sáng',
    hintEn: 'e.g., Sekonic L-308, light meter app',
    icon: Icons.wb_sunny_outlined,
    maxLength: 120,
  ),
  _EquipmentOption(
    id: 'other',
    labelVi: 'Phụ kiện khác',
    labelEn: 'Other gear',
    hintVi: 'VD: Dây bấm mềm, hắt sáng...',
    hintEn: 'e.g., Shutter cable, reflector...',
    icon: Icons.add_box_outlined,
    maxLength: 150,
  ),
];

Future<AiShootContextResult?> showAiShootContextSheet({
  required BuildContext context,
  required PhotographyChatContextDTO initialContext,
  AiShootContextStorage? storage,
  ValueChanged<PhotographyChatContextDTO>? onContextChanged,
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
      storage: storage,
      onContextChanged: onContextChanged,
    ),
  );
}

class _AiShootContextSheetBody extends StatefulWidget {
  final PhotographyChatContextDTO initialContext;
  final AiShootContextStorage? storage;
  final ValueChanged<PhotographyChatContextDTO>? onContextChanged;

  const _AiShootContextSheetBody({
    required this.initialContext,
    this.storage,
    this.onContextChanged,
  });

  @override
  State<_AiShootContextSheetBody> createState() =>
      _AiShootContextSheetBodyState();
}

class _AiShootContextSheetBodyState extends State<_AiShootContextSheetBody> {
  late final AiShootContextStorage _storage;
  late final TextEditingController _subjectCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _lightCtrl;
  final Map<String, TextEditingController> _equipmentCtrls = {};
  final Map<String, FocusNode> _equipmentFocusNodes = {};
  final List<String> _activeEquipmentIds = [];
  final FocusNode _subjectFocusNode = FocusNode();
  late String _experience;

  List<SavedShootContext> _savedContexts = [];
  SavedShootContext? _editingSavedContext;
  bool _showLimitWarning = false;

  bool get _isAtSaveLimit =>
      _savedContexts.length >= AiShootContextStorage.maxSavedContexts;

  bool get _isEditingSaved => _editingSavedContext != null;

  bool get _isSaveButtonDisabled => !_isEditingSaved && _isAtSaveLimit;

  bool get _hasAnyTextInput =>
      _subjectCtrl.text.trim().isNotEmpty ||
      _locationCtrl.text.trim().isNotEmpty ||
      _lightCtrl.text.trim().isNotEmpty ||
      _equipmentCtrls.values.any((c) => c.text.trim().isNotEmpty);

  @override
  void initState() {
    super.initState();
    _storage = widget.storage ?? AiShootContextStorage();
    for (final opt in _kEquipmentOptions) {
      _equipmentCtrls[opt.id] = TextEditingController();
      _equipmentFocusNodes[opt.id] = FocusNode();
    }
    _subjectCtrl = TextEditingController();
    _locationCtrl = TextEditingController();
    _lightCtrl = TextEditingController();
    _experience = 'Beginner';
    _syncControllersFromDto(widget.initialContext);
    _loadSavedContexts();
  }

  String _normalizeExperience(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed == 'Intermediate' || trimmed == 'Advanced') {
      return trimmed;
    }
    return 'Beginner';
  }

  void _syncControllersFromDto(PhotographyChatContextDTO dto) {
    _subjectCtrl.text = dto.subject ?? '';
    _locationCtrl.text = dto.location ?? '';
    _lightCtrl.text = dto.availableLight ?? '';
    _experience = _normalizeExperience(dto.experienceLevel);

    _activeEquipmentIds.clear();
    void applyEquip(String id, String? raw) {
      final val = (raw ?? '').trim();
      _equipmentCtrls[id]?.text = val;
      if (val.isNotEmpty) {
        _activeEquipmentIds.add(id);
      }
    }

    applyEquip('camera', dto.camera);
    applyEquip('lens', dto.lens);
    applyEquip('filmStock', dto.filmStock);
    for (final opt in _kEquipmentOptions) {
      if (opt.id == 'camera' || opt.id == 'lens' || opt.id == 'filmStock') {
        continue;
      }
      applyEquip(opt.id, dto.additionalEquipment[opt.id]);
    }
  }

  Future<void> _loadSavedContexts() async {
    final loaded = await _storage.loadContexts();
    if (!mounted) return;
    setState(() => _savedContexts = loaded);
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _locationCtrl.dispose();
    _lightCtrl.dispose();
    for (final ctrl in _equipmentCtrls.values) {
      ctrl.dispose();
    }
    for (final node in _equipmentFocusNodes.values) {
      node.dispose();
    }
    _subjectFocusNode.dispose();
    super.dispose();
  }

  PhotographyChatContextDTO _buildContextDto() {
    final additional = <String, String>{};
    for (final opt in _kEquipmentOptions) {
      if (opt.id == 'camera' || opt.id == 'lens' || opt.id == 'filmStock') {
        continue;
      }
      final val = _equipmentCtrls[opt.id]?.text.trim() ?? '';
      if (_activeEquipmentIds.contains(opt.id) && val.isNotEmpty) {
        additional[opt.id] = val;
      }
    }

    return PhotographyChatContextDTO(
      subject: _subjectCtrl.text,
      location: _locationCtrl.text,
      availableLight: _lightCtrl.text,
      filmStock: _activeEquipmentIds.contains('filmStock')
          ? _equipmentCtrls['filmStock']?.text
          : '',
      camera: _activeEquipmentIds.contains('camera')
          ? _equipmentCtrls['camera']?.text
          : '',
      lens: _activeEquipmentIds.contains('lens')
          ? _equipmentCtrls['lens']?.text
          : '',
      experienceLevel: _experience,
      additionalEquipment: additional,
    );
  }

  void _applyContextToForm(PhotographyChatContextDTO dto) {
    setState(() {
      _syncControllersFromDto(dto);
    });
  }

  void _toggleEquipmentPill(String id) {
    final isAlreadyActive = _activeEquipmentIds.contains(id);
    setState(() {
      if (isAlreadyActive) {
        _activeEquipmentIds.remove(id);
        _equipmentCtrls[id]?.clear();
      } else {
        _activeEquipmentIds.add(id);
      }
    });
    if (!isAlreadyActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _equipmentFocusNodes[id]?.requestFocus();
        }
      });
    }
  }

  void _removeEquipmentField(String id) {
    setState(() {
      _activeEquipmentIds.remove(id);
      _equipmentCtrls[id]?.clear();
    });
  }

  void _showToast({
    required ToastificationType type,
    required String title,
    String? description,
  }) {
    if (!mounted) return;
    toastification.show(
      context: context,
      type: type,
      style: ToastificationStyle.flatColored,
      title: Text(title),
      description: description != null ? Text(description) : null,
      alignment: Alignment.topCenter,
      autoCloseDuration: const Duration(seconds: 3),
      showProgressBar: false,
    );
  }

  Future<void> _openSavedContexts() async {
    final latest = await _storage.loadContexts();
    if (!mounted) return;
    setState(() => _savedContexts = latest);

    final action = await showAiSavedContextsSheet(
      context: context,
      initialContexts: latest,
      onRenameContext: (id, newName) async {
        final updated = await _storage.renameContext(id, newName);
        if (mounted) {
          setState(() {
            _savedContexts = updated;
            if (_editingSavedContext?.id == id) {
              _editingSavedContext = updated
                  .where((item) => item.id == id)
                  .firstOrNull;
            }
          });
        }
        return updated;
      },
      onDeleteContext: (id) async {
        final remaining = await _storage.deleteContext(id);
        if (mounted) {
          setState(() {
            _savedContexts = remaining;
            if (remaining.length < AiShootContextStorage.maxSavedContexts) {
              _showLimitWarning = false;
            }
            if (_editingSavedContext?.id == id) {
              _editingSavedContext = null;
            }
          });
        }
        return remaining;
      },
    );

    if (!mounted || action == null) return;

    switch (action.type) {
      case SavedContextSheetActionType.use:
        setState(() => _editingSavedContext = null);
        _applyContextToForm(action.item.context);
        widget.onContextChanged?.call(action.item.context);
        _showToast(
          type: ToastificationType.success,
          title: context.tr(
            'Đã áp dụng "${action.item.name}"',
            'Applied "${action.item.name}"',
          ),
        );
        break;
      case SavedContextSheetActionType.edit:
        setState(() {
          _editingSavedContext = action.item;
          _showLimitWarning = false;
        });
        _applyContextToForm(action.item.context);
        break;
    }
  }

  Future<void> _handleSaveOrUpdateContext() async {
    if (_isSaveButtonDisabled) {
      setState(() => _showLimitWarning = true);
      _showToast(
        type: ToastificationType.warning,
        title: context.tr(
          'Đã đạt giới hạn ${AiShootContextStorage.maxSavedContexts} ngữ cảnh',
          'Limit of ${AiShootContextStorage.maxSavedContexts} saved contexts reached',
        ),
        description: context.tr(
          'Vui lòng xóa bớt trong "Ngữ cảnh đã lưu" trước khi lưu thêm.',
          'Please delete one in "Saved contexts" before saving a new one.',
        ),
      );
      return;
    }

    if (!_hasAnyTextInput) {
      _showToast(
        type: ToastificationType.warning,
        title: context.tr(
          'Chưa có thông tin để lưu',
          'Nothing to save yet',
        ),
        description: context.tr(
          'Vui lòng nhập ít nhất một thông số buổi chụp.',
          'Please enter at least one shoot detail.',
        ),
      );
      return;
    }

    final dto = _buildContextDto();

    if (_isEditingSaved) {
      final editing = _editingSavedContext!;
      final updated = await _storage.updateContext(
        id: editing.id,
        context: dto,
      );
      if (!mounted) return;
      setState(() {
        _savedContexts = updated;
        _editingSavedContext = null;
      });
      widget.onContextChanged?.call(dto);
      _showToast(
        type: ToastificationType.success,
        title: context.tr(
          'Đã cập nhật "${editing.name}"',
          'Updated "${editing.name}"',
        ),
      );
      return;
    }

    final defaultName = AiShootContextStorage.buildDefaultName(dto);
    final chosenName = await showDialog<String>(
      context: context,
      builder: (_) => _SaveContextNameDialog(initialName: defaultName),
    );
    if (chosenName == null || !mounted) return;

    final result = await _storage.saveNewContext(
      name: chosenName,
      context: dto,
    );
    if (!mounted) return;

    setState(() => _savedContexts = result.contexts);

    if (result.limitReached) {
      _showToast(
        type: ToastificationType.warning,
        title: context.tr(
          'Đã đạt giới hạn ${AiShootContextStorage.maxSavedContexts} ngữ cảnh',
          'Limit of ${AiShootContextStorage.maxSavedContexts} saved contexts reached',
        ),
        description: context.tr(
          'Vui lòng xóa bớt trong "Ngữ cảnh đã lưu" trước khi lưu thêm.',
          'Please delete one in "Saved contexts" before saving a new one.',
        ),
      );
      return;
    }

    widget.onContextChanged?.call(dto);
    final savedName = result.item?.name ?? defaultName;
    _showToast(
      type: ToastificationType.success,
      title: context.tr(
        'Đã lưu ngữ cảnh "$savedName"',
        'Saved context "$savedName"',
      ),
    );
    Navigator.pop(
      context,
      AiShootContextResult(context: dto),
    );
  }

  void _handleGenerateShotGuide() {
    final theme = _subjectCtrl.text.trim();
    if (theme.isEmpty) {
      _showToast(
        type: ToastificationType.warning,
        title: context.tr(
          'Vui lòng nhập Chủ đề / Chủ thể',
          'Please enter a Subject / Theme',
        ),
        description: context.tr(
          'Chưa có ý tưởng? Bạn có thể nhập "Gợi ý chủ đề chụp" để AI đề xuất giúp nhé.',
          'Not sure yet? You can type "Suggest a shoot theme" and AI will propose ideas.',
        ),
      );
      _subjectFocusNode.requestFocus();
      return;
    }

    Navigator.pop(
      context,
      AiShootContextResult(
        context: _buildContextDto(),
        generateGuideTheme: theme,
      ),
    );
  }

  Widget _buildField({
    required BuildContext context,
    required TextEditingController controller,
    required String label,
    required String hint,
    required int maxLength,
    Key? fieldKey,
    FocusNode? focusNode,
    String? helperText,
    Widget? suffixIcon,
    int minLines = 1,
    int maxLines = 1,
    bool isProminent = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: fieldKey,
        controller: controller,
        focusNode: focusNode,
        maxLength: maxLength,
        minLines: minLines,
        maxLines: maxLines,
        style: isProminent
            ? TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w500,
                color: context.textColor,
              )
            : null,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          helperText: helperText,
          helperMaxLines: 3,
          helperStyle: TextStyle(
            fontSize: 11.5,
            color: context.textSecColor,
          ),
          suffixIcon: suffixIcon,
          alignLabelWithHint: minLines > 1,
          counterText: '',
          filled: true,
          fillColor: context.inputColor,
          contentPadding: isProminent
              ? const EdgeInsets.symmetric(horizontal: 14, vertical: 16)
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildEquipmentSection(BuildContext context) {
    final activeOptions = _activeEquipmentIds
        .map(
          (id) => _kEquipmentOptions.where((o) => o.id == id).firstOrNull,
        )
        .whereType<_EquipmentOption>()
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              context.tr('Thiết bị & Phụ kiện', 'Equipment & Gear'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: context.textColor,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                context.tr('(chạm để thêm)', '(tap to add)'),
                style: TextStyle(
                  fontSize: 12,
                  color: context.textSecColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            const double spacing = 8;
            final double pillWidth =
                ((constraints.maxWidth - spacing * 3) / 3.5).clamp(84.0, 140.0);

            return Stack(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(right: 18),
                  child: Row(
                    children: [
                      for (int i = 0; i < _kEquipmentOptions.length; i++) ...[
                        if (i > 0) const SizedBox(width: spacing),
                        Builder(
                          builder: (context) {
                            final opt = _kEquipmentOptions[i];
                            final isSelected =
                                _activeEquipmentIds.contains(opt.id);
                            final label = context.tr(opt.labelVi, opt.labelEn);
                            return SizedBox(
                              width: pillWidth,
                              child: InkWell(
                                key: Key('equipment_pill_${opt.id}'),
                                borderRadius: BorderRadius.circular(20),
                                onTap: () => _toggleEquipmentPill(opt.id),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary
                                            .withValues(alpha: 0.12)
                                        : context.inputColor,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.primary
                                          : context.borderColor,
                                    ),
                                  ),
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isSelected
                                                ? Icons.check_rounded
                                                : Icons.add_rounded,
                                            size: 14,
                                            color: isSelected
                                                ? AppColors.primary
                                                : context.textSecColor,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            label,
                                            maxLines: 1,
                                            softWrap: false,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: isSelected
                                                  ? AppColors.primary
                                                  : context.textColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: 24,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            context.cardColor.withValues(alpha: 0.0),
                            context.cardColor,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        if (activeOptions.isNotEmpty) ...[
          const SizedBox(height: 12),
          ...activeOptions.map(
            (opt) => _buildField(
              context: context,
              fieldKey: Key('equipment_field_${opt.id}'),
              controller: _equipmentCtrls[opt.id]!,
              focusNode: _equipmentFocusNodes[opt.id],
              label: context.tr(opt.labelVi, opt.labelEn),
              hint: context.tr(opt.hintVi, opt.hintEn),
              maxLength: opt.maxLength,
              suffixIcon: IconButton(
                tooltip: context.tr('Bỏ mục này', 'Remove'),
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: context.textSecColor,
                ),
                onPressed: () => _removeEquipmentField(opt.id),
              ),
            ),
          ),
          const SizedBox(height: 4),
        ] else
          const SizedBox(height: 16),
      ],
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
                        'Thông Số Buổi Chụp',
                        'Shoot Context',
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
                      for (final ctrl in _equipmentCtrls.values) {
                        ctrl.clear();
                      }
                      setState(() {
                        _activeEquipmentIds.clear();
                        _experience = 'Beginner';
                        _editingSavedContext = null;
                      });
                    },
                    child: Text(context.tr('Xóa', 'Clear')),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Material(
                color: context.inputColor,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  key: const Key('saved_contexts_button'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: _openSavedContexts,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.bookmarks_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.tr(
                              'Ngữ cảnh đã lưu (${_savedContexts.length}/${AiShootContextStorage.maxSavedContexts})',
                              'Saved contexts (${_savedContexts.length}/${AiShootContextStorage.maxSavedContexts})',
                            ),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: context.textColor,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: context.textSecColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_isEditingSaved) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.edit_note_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Đang chỉnh sửa: ${_editingSavedContext!.name}',
                            'Editing: ${_editingSavedContext!.name}',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => _editingSavedContext = null),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: Text(context.tr('Hủy', 'Cancel')),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              _buildField(
                context: context,
                fieldKey: const Key('subject_field'),
                controller: _subjectCtrl,
                focusNode: _subjectFocusNode,
                label: context.tr('Chủ đề / Chủ thể *', 'Subject / Theme *'),
                hint: context.tr(
                  'VD: Chân dung áo dài cổ điển',
                  'e.g., Vintage portrait',
                ),
                helperText: context.tr(
                  'Bắt buộc khi tạo Shot Guide\n(Chưa có ý tưởng? Nhập "Gợi ý chủ đề chụp")',
                  'Required for Shot Guide\n(Unsure? Try "Suggest a shoot theme")',
                ),
                maxLength: 200,
                minLines: 2,
                maxLines: 3,
                isProminent: true,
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
              _buildEquipmentSection(context),
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: DropdownButtonFormField<String>(
                  initialValue: _experience,
                  isExpanded: true,
                  dropdownColor: context.cardColor,
                  borderRadius: BorderRadius.circular(16),
                  elevation: 4,
                  menuMaxHeight: 260,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: context.textSecColor,
                    size: 22,
                  ),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: context.textColor,
                  ),
                  decoration: InputDecoration(
                    labelText: context.tr('Kinh nghiệm', 'Experience'),
                    prefixIcon: const Icon(
                      Icons.bar_chart_rounded,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    filled: true,
                    fillColor: context.inputColor,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: context.borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.4,
                      ),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: context.borderColor),
                    ),
                  ),
                  selectedItemBuilder: (context) => [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        context.tr('Mới bắt đầu', 'Beginner'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        context.tr('Trung bình', 'Intermediate'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        context.tr('Nâng cao', 'Advanced'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  items: [
                    DropdownMenuItem(
                      value: 'Beginner',
                      child: Row(
                        children: [
                          Icon(
                            Icons.eco_outlined,
                            size: 18,
                            color: _experience == 'Beginner'
                                ? AppColors.primary
                                : context.textSecColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  context.tr('Mới bắt đầu', 'Beginner'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: _experience == 'Beginner'
                                        ? AppColors.primary
                                        : context.textColor,
                                  ),
                                ),
                                Text(
                                  context.tr(
                                    'Hướng dẫn chi tiết, dễ hiểu',
                                    'Detailed, easy-to-follow tips',
                                  ),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w400,
                                    color: context.textSecColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'Intermediate',
                      child: Row(
                        children: [
                          Icon(
                            Icons.camera_enhance_outlined,
                            size: 18,
                            color: _experience == 'Intermediate'
                                ? AppColors.primary
                                : context.textSecColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  context.tr('Trung bình', 'Intermediate'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: _experience == 'Intermediate'
                                        ? AppColors.primary
                                        : context.textColor,
                                  ),
                                ),
                                Text(
                                  context.tr(
                                    'Cân bằng kỹ thuật và sáng tạo',
                                    'Balanced technique & creativity',
                                  ),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w400,
                                    color: context.textSecColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'Advanced',
                      child: Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_outlined,
                            size: 18,
                            color: _experience == 'Advanced'
                                ? AppColors.primary
                                : context.textSecColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  context.tr('Nâng cao', 'Advanced'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: _experience == 'Advanced'
                                        ? AppColors.primary
                                        : context.textColor,
                                  ),
                                ),
                                Text(
                                  context.tr(
                                    'Chuyên sâu về ánh sáng & kiểm soát film',
                                    'In-depth light & film control',
                                  ),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w400,
                                    color: context.textSecColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _experience = val);
                    }
                  },
                ),
              ),
              if (_showLimitWarning && _isSaveButtonDisabled) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.amber.shade700.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: Colors.amber.shade800,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Đã đạt giới hạn ${AiShootContextStorage.maxSavedContexts} ngữ cảnh. Vui lòng xóa bớt trong "Ngữ cảnh đã lưu" để lưu thêm.',
                            'Limit of ${AiShootContextStorage.maxSavedContexts} saved contexts reached. Please delete one in "Saved contexts" to save more.',
                          ),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.textColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('save_context_button'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        foregroundColor: _isSaveButtonDisabled
                            ? context.textSecColor.withValues(alpha: 0.45)
                            : null,
                        backgroundColor: _isSaveButtonDisabled
                            ? context.inputColor.withValues(alpha: 0.6)
                            : null,
                        side: _isSaveButtonDisabled
                            ? BorderSide(
                                color:
                                    context.borderColor.withValues(alpha: 0.6),
                              )
                            : null,
                      ),
                      onPressed: _handleSaveOrUpdateContext,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isEditingSaved
                                  ? Icons.save_as_outlined
                                  : Icons.bookmark_add_outlined,
                              size: 17,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _isEditingSaved
                                  ? context.tr('Cập nhật', 'Update')
                                  : context.tr('Lưu ngữ cảnh', 'Save context'),
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('generate_guide_button'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _handleGenerateShotGuide,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.menu_book_rounded, size: 17),
                            const SizedBox(width: 6),
                            Text(
                              context.tr('Tạo Shot Guide', 'Generate Guide'),
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ],
                        ),
                      ),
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

class _SaveContextNameDialog extends StatefulWidget {
  final String initialName;

  const _SaveContextNameDialog({required this.initialName});

  @override
  State<_SaveContextNameDialog> createState() => _SaveContextNameDialogState();
}

class _SaveContextNameDialogState extends State<_SaveContextNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        context.tr('Đặt tên ngữ cảnh', 'Name this context'),
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.bold,
          color: context.textColor,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 60,
        textInputAction: TextInputAction.done,
        onSubmitted: (value) => Navigator.pop(context, value),
        decoration: InputDecoration(
          hintText: context.tr(
            'VD: Chân dung áo dài chiều tà',
            'e.g., Sunset vintage portrait',
          ),
          filled: true,
          fillColor: context.inputColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Hủy', 'Cancel')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(context.tr('Lưu', 'Save')),
        ),
      ],
    );
  }
}
