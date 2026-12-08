import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class AiChatInputBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool isBusy;
  final bool isStreaming;
  final bool isEditing;
  final ValueChanged<String> onSend;
  final VoidCallback? onStopStreaming;
  final VoidCallback? onCancelEdit;

  const AiChatInputBar({
    super.key,
    required this.controller,
    required this.onSend,
    this.focusNode,
    this.isBusy = false,
    this.isStreaming = false,
    this.isEditing = false,
    this.onStopStreaming,
    this.onCancelEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: context.cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isEditing)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.edit_rounded,
                      size: 15,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr(
                          'Đang chỉnh sửa tin nhắn để gửi lại',
                          'Editing message to resend',
                        ),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: onCancelEdit,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: context.textSecColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    maxLength: 1200,
                    enabled: !isBusy,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: isEditing
                          ? context.tr(
                              'Chỉnh sửa câu hỏi của bạn...',
                              'Edit your message...',
                            )
                          : context.tr(
                              'Hỏi AI về kỹ thuật, tráng film...',
                              'Ask AI about film techniques, developing...',
                            ),
                      hintStyle: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textHint,
                      ),
                      filled: true,
                      fillColor: context.inputColor,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onSubmitted: onSend,
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: isStreaming
                      ? onStopStreaming
                      : (isBusy ? null : () => onSend(controller.text)),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: isStreaming ? null : AppColors.primaryGradient,
                      color: isStreaming ? Colors.redAccent : null,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isStreaming ? Icons.stop_rounded : Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
