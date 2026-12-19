import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../workshop/models/article_api_models.dart';
import '../../workshop/services/article_api_service.dart';

Future<void> showArticleDetailSheet({
  required BuildContext context,
  required ArticleResponseDTO initialArticle,
  bool isExpertOwner = false,
  ValueChanged<ArticleResponseDTO>? onEdit,
  ValueChanged<ArticleResponseDTO>? onDelete,
}) async {
  ArticleResponseDTO article = initialArticle;
  if (initialArticle.articleId.length >= 32) {
    final fresh = isExpertOwner
        ? await ArticleApiService()
            .getMyExpertArticleById(initialArticle.articleId)
        : await ArticleApiService()
            .getPublishedArticleById(initialArticle.articleId);
    if (fresh != null) {
      article = fresh;
    }
  }
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetCtx) {
      final safeBottom = math.max(
        MediaQuery.paddingOf(sheetCtx).bottom,
        MediaQuery.viewPaddingOf(sheetCtx).bottom,
      );
      final maxHeight = MediaQuery.sizeOf(sheetCtx).height * 0.88;
      final displayTime = TimezoneUtils.vietnamTime(
        article.publishedAt ?? article.createdAt,
      );
      final avatarProvider = SafeNetworkImage.resolveAvatarProvider(
        article.expertAvatarUrl,
      );

      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(22, 14, 22, 26 + safeBottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetCtx.borderColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (article.category != null &&
                      article.category!.trim().isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C5CFC).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        article.category!,
                        style: const TextStyle(
                          color: Color(0xFF7C5CFC),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  if (isExpertOwner)
                    _ArticleStatusChip(status: article.status),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                article.title,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: sheetCtx.textColor,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor:
                        const Color(0xFF7C5CFC).withValues(alpha: 0.14),
                    backgroundImage: avatarProvider,
                    child: avatarProvider == null
                        ? Text(
                            article.expertName.isNotEmpty
                                ? article.expertName[0].toUpperCase()
                                : 'E',
                            style: const TextStyle(
                              color: Color(0xFF7C5CFC),
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                article.expertName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: sheetCtx.textColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            const Icon(
                              Icons.verified_rounded,
                              size: 15,
                              color: Color(0xFF7C5CFC),
                            ),
                          ],
                        ),
                        Text(
                          (article.expertExpertise != null &&
                                  article.expertExpertise!.trim().isNotEmpty)
                              ? '${article.expertExpertise!} • ${DateFormat('dd/MM/yyyy HH:mm').format(displayTime)}'
                              : DateFormat('dd/MM/yyyy HH:mm')
                                  .format(displayTime),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: sheetCtx.textSecColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (article.coverImageUrl.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SafeNetworkImage(
                    url: article.coverImageUrl,
                    width: double.infinity,
                    height: 200,
                    fit: BoxFit.cover,
                  ),
                ),
              ],
              if (article.summary != null &&
                  article.summary!.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C5CFC).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFF7C5CFC).withValues(alpha: 0.22),
                    ),
                  ),
                  child: Text(
                    article.summary!.trim(),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      fontStyle: FontStyle.italic,
                      color: sheetCtx.textColor,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                article.content,
                style: TextStyle(
                  fontSize: 14.5,
                  color: sheetCtx.textColor,
                  height: 1.6,
                ),
              ),
              if (isExpertOwner && (onEdit != null || onDelete != null)) ...[
                const SizedBox(height: 22),
                Row(
                  children: [
                    if (onDelete != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            onDelete(article);
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(color: Colors.redAccent),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.delete_outline_rounded, size: 18),
                          label: Text(sheetCtx.tr('Xóa bài', 'Delete')),
                        ),
                      ),
                    if (onEdit != null && onDelete != null)
                      const SizedBox(width: 10),
                    if (onEdit != null)
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            onEdit(article);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF7C5CFC),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(sheetCtx.tr('Chỉnh sửa', 'Edit')),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _ArticleStatusChip extends StatelessWidget {
  final String status;

  const _ArticleStatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final upper = status.trim().toUpperCase();
    late final String label;
    late final Color color;
    if (upper == 'PUBLISHED') {
      label = context.tr('Đã xuất bản', 'Published');
      color = Colors.green;
    } else if (upper == 'HIDDEN') {
      label = context.tr('Đang ẩn', 'Hidden');
      color = Colors.orange;
    } else {
      label = context.tr('Bản nháp', 'Draft');
      color = Colors.blueGrey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
