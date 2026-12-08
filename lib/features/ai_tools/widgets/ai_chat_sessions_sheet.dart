import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../services/ai_chat_session_storage.dart';

Future<void> showAiChatSessionsSheet({
  required BuildContext context,
  required List<AiChatSession> initialSessions,
  required String? activeSessionId,
  required ValueChanged<AiChatSession> onSelectSession,
  required VoidCallback onNewSession,
  required Future<List<AiChatSession>> Function(
    String sessionId,
    String newTitle,
  ) onRenameSession,
  required Future<List<AiChatSession>> Function(String sessionId)
      onDeleteSession,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => _AiChatSessionsSheetBody(
      initialSessions: initialSessions,
      activeSessionId: activeSessionId,
      onSelectSession: (session) {
        Navigator.pop(sheetCtx);
        onSelectSession(session);
      },
      onNewSession: () {
        Navigator.pop(sheetCtx);
        onNewSession();
      },
      onRenameSession: onRenameSession,
      onDeleteSession: onDeleteSession,
    ),
  );
}

class _AiChatSessionsSheetBody extends StatefulWidget {
  final List<AiChatSession> initialSessions;
  final String? activeSessionId;
  final ValueChanged<AiChatSession> onSelectSession;
  final VoidCallback onNewSession;
  final Future<List<AiChatSession>> Function(String sessionId, String newTitle)
      onRenameSession;
  final Future<List<AiChatSession>> Function(String sessionId) onDeleteSession;

  const _AiChatSessionsSheetBody({
    required this.initialSessions,
    required this.activeSessionId,
    required this.onSelectSession,
    required this.onNewSession,
    required this.onRenameSession,
    required this.onDeleteSession,
  });

  @override
  State<_AiChatSessionsSheetBody> createState() =>
      _AiChatSessionsSheetBodyState();
}

class _AiChatSessionsSheetBodyState extends State<_AiChatSessionsSheetBody> {
  late List<AiChatSession> _sessions;

  @override
  void initState() {
    super.initState();
    _sessions = List<AiChatSession>.from(widget.initialSessions);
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

  Future<void> _handleDelete(String sessionId) async {
    final updated = await widget.onDeleteSession(sessionId);
    if (!mounted) return;
    setState(() => _sessions = updated);
  }

  Future<void> _handleRename(AiChatSession session) async {
    final newTitle = await showDialog<String>(
      context: context,
      builder: (_) => _RenameSessionDialog(initialTitle: session.title),
    );

    if (newTitle == null || !mounted) return;
    final updated = await widget.onRenameSession(session.id, newTitle);
    if (!mounted) return;
    setState(() => _sessions = updated);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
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
                      'Lịch Sử Trò Chuyện (${_sessions.length})',
                      'Chat History (${_sessions.length})',
                    ),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: context.textColor,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: widget.onNewSession,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(context.tr('Chat mới', 'New chat')),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _sessions.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.forum_outlined,
                            size: 48,
                            color: context.textSecColor.withValues(alpha: 0.45),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            context.tr(
                              'Chưa có phiên trò chuyện nào được lưu.',
                              'No saved chat sessions yet.',
                            ),
                            style: TextStyle(
                              fontSize: 14,
                              color: context.textSecColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      itemCount: _sessions.length,
                      itemBuilder: (context, index) {
                        final session = _sessions[index];
                        final isActive = session.id == widget.activeSessionId;
                        final count = session.userMessageCount;
                        final title = session.title.trim().isNotEmpty
                            ? session.title.trim()
                            : context.tr(
                                'Cuộc trò chuyện mới',
                                'New conversation',
                              );

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: isActive
                                ? AppColors.primary.withValues(alpha: 0.08)
                                : context.inputColor,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => widget.onSelectSession(session),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  12,
                                  8,
                                  12,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isActive
                                        ? AppColors.primary
                                        : context.borderColor,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      isActive
                                          ? Icons.chat_bubble_rounded
                                          : Icons.chat_bubble_outline_rounded,
                                      size: 18,
                                      color: isActive
                                          ? AppColors.primary
                                          : context.textSecColor,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: isActive
                                                  ? AppColors.primary
                                                  : context.textColor,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${_formatUpdatedAt(context, session.updatedAt)} • ${context.tr('$count câu hỏi', count == 1 ? '1 prompt' : '$count prompts')}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: context.textSecColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: context.tr('Đổi tên', 'Rename'),
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: context.textSecColor,
                                      ),
                                      onPressed: () => _handleRename(session),
                                    ),
                                    IconButton(
                                      tooltip: context.tr('Xóa phiên', 'Delete'),
                                      visualDensity: VisualDensity.compact,
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 19,
                                        color: context.textSecColor,
                                      ),
                                      onPressed: () =>
                                          _handleDelete(session.id),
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

class _RenameSessionDialog extends StatefulWidget {
  final String initialTitle;

  const _RenameSessionDialog({required this.initialTitle});

  @override
  State<_RenameSessionDialog> createState() => _RenameSessionDialogState();
}

class _RenameSessionDialogState extends State<_RenameSessionDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialTitle);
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
        context.tr('Đổi tên phiên trò chuyện', 'Rename chat session'),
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
            'Nhập tên mới (để trống để dùng mặc định)',
            'Enter new name (leave blank for default)',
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
