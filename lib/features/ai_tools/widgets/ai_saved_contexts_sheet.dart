import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../services/ai_api_service.dart';
import '../services/ai_shoot_context_storage.dart';

enum SavedContextSheetActionType { use, edit }

class SavedContextSheetAction {
  final SavedContextSheetActionType type;
  final SavedShootContext item;

  const SavedContextSheetAction({
    required this.type,
    required this.item,
  });
}

Future<SavedContextSheetAction?> showAiSavedContextsSheet({
  required BuildContext context,
  required List<SavedShootContext> initialContexts,
  required Future<List<SavedShootContext>> Function(String id, String newName)
      onRenameContext,
  required Future<List<SavedShootContext>> Function(String id) onDeleteContext,
}) {
  return showModalBottomSheet<SavedContextSheetAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => _AiSavedContextsSheetBody(
      initialContexts: initialContexts,
      onRenameContext: onRenameContext,
      onDeleteContext: onDeleteContext,
    ),
  );
}

class _AiSavedContextsSheetBody extends StatefulWidget {
  final List<SavedShootContext> initialContexts;
  final Future<List<SavedShootContext>> Function(String id, String newName)
      onRenameContext;
  final Future<List<SavedShootContext>> Function(String id) onDeleteContext;

  const _AiSavedContextsSheetBody({
    required this.initialContexts,
    required this.onRenameContext,
    required this.onDeleteContext,
  });

  @override
  State<_AiSavedContextsSheetBody> createState() =>
      _AiSavedContextsSheetBodyState();
}

class _AiSavedContextsSheetBodyState extends State<_AiSavedContextsSheetBody> {
  late List<SavedShootContext> _contexts;

  @override
  void initState() {
    super.initState();
    _contexts = List<SavedShootContext>.from(widget.initialContexts);
  }

  String _formatUpdatedAt(BuildContext context, DateTime dt) {
    final now = DateTime.now();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final isToday =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    if (isToday) {
      return context.tr('Hôm nay • $hh:$mm', 'Today • $hh:$mm');
    }
    final dd = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    return '$dd/$mo/${dt.year} • $hh:$mm';
  }

  String _experienceLabel(BuildContext context, String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'intermediate':
        return context.tr('Trung bình', 'Intermediate');
      case 'advanced':
        return context.tr('Nâng cao', 'Advanced');
      case 'beginner':
        return context.tr('Mới bắt đầu', 'Beginner');
      default:
        return '';
    }
  }

  List<String> _buildSummaryChips(
    BuildContext context,
    PhotographyChatContextDTO dto,
  ) {
    final parts = <String>[
      if ((dto.subject ?? '').trim().isNotEmpty) dto.subject!.trim(),
      if ((dto.location ?? '').trim().isNotEmpty) dto.location!.trim(),
      if ((dto.availableLight ?? '').trim().isNotEmpty)
        dto.availableLight!.trim(),
      if ((dto.filmStock ?? '').trim().isNotEmpty) dto.filmStock!.trim(),
      if ((dto.camera ?? '').trim().isNotEmpty) dto.camera!.trim(),
      if ((dto.lens ?? '').trim().isNotEmpty) dto.lens!.trim(),
      ...dto.nonEmptyAdditionalEquipment,
    ];
    final exp = _experienceLabel(context, dto.experienceLevel);
    if (exp.isNotEmpty) {
      parts.add(exp);
    }
    return parts;
  }

  Future<void> _handleRename(SavedShootContext item) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _RenameSavedContextDialog(initialName: item.name),
    );
    if (newName == null || !mounted) return;
    final updated = await widget.onRenameContext(item.id, newName);
    if (!mounted) return;
    setState(() => _contexts = updated);
  }

  Future<void> _handleDelete(SavedShootContext item) async {
    final updated = await widget.onDeleteContext(item.id);
    if (!mounted) return;
    setState(() => _contexts = updated);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.74,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomInset),
        child: Column(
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
              children: [
                Expanded(
                  child: Text(
                    context.tr(
                      'Ngữ Cảnh Đã Lưu (${_contexts.length}/${AiShootContextStorage.maxSavedContexts})',
                      'Saved Contexts (${_contexts.length}/${AiShootContextStorage.maxSavedContexts})',
                    ),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.tr('Đóng', 'Close'),
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: context.textSecColor),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _contexts.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.bookmarks_outlined,
                            size: 48,
                            color: context.textSecColor.withValues(alpha: 0.45),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            context.tr(
                              'Chưa có ngữ cảnh nào được lưu.',
                              'No saved shoot contexts yet.',
                            ),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.textSecColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            context.tr(
                              'Nhập thông số buổi chụp rồi bấm "Lưu ngữ cảnh" để dùng lại cho các cuộc trò chuyện khác.',
                              'Fill in shoot details and tap "Save context" to reuse them across chats.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.textSecColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      itemCount: _contexts.length,
                      itemBuilder: (context, index) {
                        final item = _contexts[index];
                        final summaryChips =
                            _buildSummaryChips(context, item.context);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: context.inputColor,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => Navigator.pop(
                                context,
                                SavedContextSheetAction(
                                  type: SavedContextSheetActionType.use,
                                  item: item,
                                ),
                              ),
                              child: Container(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 12, 10, 10),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: context.borderColor,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Padding(
                                          padding: EdgeInsets.only(top: 2),
                                          child: Icon(
                                            Icons.bookmark_rounded,
                                            size: 18,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: context.textColor,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _formatUpdatedAt(
                                                  context,
                                                  item.updatedAt,
                                                ),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: context.textSecColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (summaryChips.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: summaryChips
                                            .take(5)
                                            .map(
                                              (label) => Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: context.cardColor,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: context.borderColor,
                                                  ),
                                                ),
                                                child: Text(
                                                  label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: context.textSecColor,
                                                  ),
                                                ),
                                              ),
                                            )
                                            .toList(),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        TextButton.icon(
                                          onPressed: () => Navigator.pop(
                                            context,
                                            SavedContextSheetAction(
                                              type: SavedContextSheetActionType
                                                  .use,
                                              item: item,
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.check_circle_outline_rounded,
                                            size: 16,
                                          ),
                                          label: Text(
                                            context.tr('Sử dụng', 'Use'),
                                          ),
                                          style: TextButton.styleFrom(
                                            foregroundColor: AppColors.primary,
                                            visualDensity:
                                                VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        IconButton(
                                          tooltip: context.tr(
                                            'Điều chỉnh ngữ cảnh',
                                            'Edit context',
                                          ),
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(
                                            Icons.tune_rounded,
                                            size: 18,
                                            color: context.textSecColor,
                                          ),
                                          onPressed: () => Navigator.pop(
                                            context,
                                            SavedContextSheetAction(
                                              type: SavedContextSheetActionType
                                                  .edit,
                                              item: item,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: context.tr(
                                            'Đổi tên',
                                            'Rename',
                                          ),
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                            color: context.textSecColor,
                                          ),
                                          onPressed: () => _handleRename(item),
                                        ),
                                        IconButton(
                                          tooltip: context.tr('Xóa', 'Delete'),
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 19,
                                            color: context.textSecColor,
                                          ),
                                          onPressed: () => _handleDelete(item),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RenameSavedContextDialog extends StatefulWidget {
  final String initialName;

  const _RenameSavedContextDialog({required this.initialName});

  @override
  State<_RenameSavedContextDialog> createState() =>
      _RenameSavedContextDialogState();
}

class _RenameSavedContextDialogState extends State<_RenameSavedContextDialog> {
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
        context.tr('Đổi tên ngữ cảnh', 'Rename saved context'),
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
            'Nhập tên ngữ cảnh',
            'Enter context name',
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
