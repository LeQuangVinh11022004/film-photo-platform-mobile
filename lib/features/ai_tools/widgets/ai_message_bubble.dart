import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'ai_markdown_text.dart';

class AiMessageBubble extends StatelessWidget {
  final bool isUser;
  final String text;
  final String timeLabel;
  final bool isStreaming;
  final bool isEditing;
  final bool isSpeaking;
  final int variantIndex;
  final int variantCount;
  final VoidCallback? onPreviousVariant;
  final VoidCallback? onNextVariant;
  final VoidCallback? onSpeakToggle;
  final VoidCallback? onCopy;
  final VoidCallback? onEdit;
  final VoidCallback? onRedo;

  const AiMessageBubble({
    super.key,
    required this.isUser,
    required this.text,
    required this.timeLabel,
    this.isStreaming = false,
    this.isEditing = false,
    this.isSpeaking = false,
    this.variantIndex = 0,
    this.variantCount = 1,
    this.onPreviousVariant,
    this.onNextVariant,
    this.onSpeakToggle,
    this.onCopy,
    this.onEdit,
    this.onRedo,
  });

  Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
    Color? activeColor,
  }) {
    final isEnabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Icon(
              icon,
              size: 16,
              color: isEnabled
                  ? (activeColor ?? context.textSecColor)
                  : context.textSecColor.withValues(alpha: 0.3),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showVariantSwitcher = !isUser && variantCount > 1;
    final hasActions = !isStreaming &&
        (showVariantSwitcher ||
            onSpeakToggle != null ||
            onCopy != null ||
            onEdit != null ||
            onRedo != null);
    final messageTextStyle = TextStyle(
      color: isUser ? Colors.white : context.textColor,
      fontSize: 15,
      height: 1.5,
      fontWeight: FontWeight.w500,
    );

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.78,
              ),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: isUser ? AppColors.primaryGradient : null,
                color: isUser ? null : context.cardColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(isUser ? 20 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 20),
                ),
                border: isEditing
                    ? Border.all(color: AppColors.primary, width: 2)
                    : (isUser ? null : Border.all(color: context.borderColor)),
                boxShadow: [
                  BoxShadow(
                    color: isUser
                        ? AppColors.primary.withValues(alpha: 0.2)
                        : Colors.black.withValues(alpha: 0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isUser) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          context.tr('Trợ Lý AI Film', 'Film AI Assistant'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (isUser)
                    Text(text, style: messageTextStyle)
                  else
                    AiMarkdownText(
                      data: text,
                      baseStyle: messageTextStyle,
                      isStreaming: isStreaming,
                    ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Text(
                      timeLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isUser ? Colors.white70 : AppColors.textHint,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (hasActions)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showVariantSwitcher) ...[
                      _buildActionButton(
                        context: context,
                        icon: Icons.chevron_left_rounded,
                        tooltip: context.tr('Phản hồi trước', 'Previous reply'),
                        onTap: variantIndex > 0 ? onPreviousVariant : null,
                      ),
                      Text(
                        '${variantIndex + 1}/$variantCount',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.textSecColor,
                        ),
                      ),
                      _buildActionButton(
                        context: context,
                        icon: Icons.chevron_right_rounded,
                        tooltip: context.tr('Phản hồi tiếp theo', 'Next reply'),
                        onTap: variantIndex < variantCount - 1
                            ? onNextVariant
                            : null,
                      ),
                      const SizedBox(width: 4),
                    ],
                    if (onSpeakToggle != null)
                      _buildActionButton(
                        context: context,
                        icon: isSpeaking
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_rounded,
                        tooltip: isSpeaking
                            ? context.tr('Dừng đọc', 'Stop reading')
                            : context.tr('Đọc to', 'Read aloud'),
                        activeColor: isSpeaking ? AppColors.primary : null,
                        onTap: onSpeakToggle,
                      ),
                    if (onCopy != null)
                      _buildActionButton(
                        context: context,
                        icon: Icons.copy_rounded,
                        tooltip: context.tr('Sao chép', 'Copy'),
                        onTap: onCopy!,
                      ),
                    if (onEdit != null)
                      _buildActionButton(
                        context: context,
                        icon: Icons.edit_rounded,
                        tooltip: context.tr(
                          'Chỉnh sửa & gửi lại',
                          'Edit & resend',
                        ),
                        onTap: onEdit!,
                      ),
                    if (onRedo != null)
                      _buildActionButton(
                        context: context,
                        icon: Icons.refresh_rounded,
                        tooltip: context.tr('Tạo lại phản hồi', 'Regenerate'),
                        onTap: onRedo!,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
