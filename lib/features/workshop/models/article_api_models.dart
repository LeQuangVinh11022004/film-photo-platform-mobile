import 'package:film_photography_platform/core/localization/app_locale.dart';
import '../../../core/utils/timezone_utils.dart';

class ArticleResponseDTO {
  final String articleId;
  final String expertUserId;
  final String expertName;
  final String expertAvatarUrl;
  final String? expertExpertise;
  final String title;
  final String? summary;
  final String content;
  final String coverImageUrl;
  final String? category;
  final String status; // DRAFT, PUBLISHED, HIDDEN
  final DateTime? publishedAt;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const ArticleResponseDTO({
    required this.articleId,
    required this.expertUserId,
    required this.expertName,
    this.expertAvatarUrl = '',
    this.expertExpertise,
    required this.title,
    this.summary,
    required this.content,
    this.coverImageUrl = '',
    this.category,
    this.status = 'PUBLISHED',
    this.publishedAt,
    required this.createdAt,
    this.updatedAt,
  });

  bool get isPublished => status.trim().toUpperCase() == 'PUBLISHED';

  factory ArticleResponseDTO.fromJson(Map<String, dynamic> json) {
    return ArticleResponseDTO(
      articleId: json['articleId']?.toString() ?? '',
      expertUserId: json['expertUserId']?.toString() ?? '',
      expertName: json['expertName']?.toString() ??
          appTr('Chuyên gia Film', 'Film Expert'),
      expertAvatarUrl: json['expertAvatarUrl']?.toString() ?? '',
      expertExpertise: json['expertExpertise']?.toString(),
      title: json['title']?.toString() ?? '',
      summary: json['summary']?.toString(),
      content: json['content']?.toString() ?? '',
      coverImageUrl: json['coverImageUrl']?.toString() ?? '',
      category: json['category']?.toString(),
      status: json['status']?.toString() ?? 'PUBLISHED',
      publishedAt:
          TimezoneUtils.parseUtcIsoDate(json['publishedAt']?.toString()),
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
              DateTime.now().toUtc(),
      updatedAt: TimezoneUtils.parseUtcIsoDate(json['updatedAt']?.toString()),
    );
  }
}

class ArticleWriteRequestDTO {
  final String title;
  final String? summary;
  final String content;
  final String? coverImageUrl;
  final String? category;
  final bool publishImmediately;

  const ArticleWriteRequestDTO({
    required this.title,
    this.summary,
    required this.content,
    this.coverImageUrl,
    this.category,
    this.publishImmediately = true,
  });

  Map<String, dynamic> toJson() {
    return {
      'title': title.trim(),
      'summary': (summary != null && summary!.trim().isNotEmpty)
          ? summary!.trim()
          : null,
      'content': content.trim(),
      'coverImageUrl':
          (coverImageUrl != null && coverImageUrl!.trim().isNotEmpty)
              ? coverImageUrl!.trim()
              : null,
      'category': (category != null && category!.trim().isNotEmpty)
          ? category!.trim()
          : null,
      'publishImmediately': publishImmediately,
    };
  }
}
