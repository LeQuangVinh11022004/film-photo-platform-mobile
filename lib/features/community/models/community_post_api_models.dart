import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/widgets.dart';
import '../../../core/utils/timezone_utils.dart';
import 'blog_post.dart';

class CommunityPostImageResponseDTO {
  final String imageId;
  final String imageUrl;
  final String? caption;
  final int displayOrder;

  const CommunityPostImageResponseDTO({
    required this.imageId,
    required this.imageUrl,
    this.caption,
    required this.displayOrder,
  });

  factory CommunityPostImageResponseDTO.fromJson(Map<String, dynamic> json) {
    return CommunityPostImageResponseDTO(
      imageId: json['imageId']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString() ?? '',
      caption: json['caption']?.toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
    );
  }
}

class CommunityPostImageWriteRequestDTO {
  final String imageUrl;
  final String? caption;
  final int displayOrder;

  const CommunityPostImageWriteRequestDTO({
    required this.imageUrl,
    this.caption,
    this.displayOrder = 0,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'imageUrl': imageUrl.trim(),
      'displayOrder': displayOrder,
    };
    if (caption != null && caption!.trim().isNotEmpty) {
      map['caption'] = caption!.trim();
    }
    return map;
  }
}

class CommunityPostResponseDTO {
  final String postId;
  final String userId;
  final String authorName;
  final String authorRole;
  final String authorAvatarUrl;
  final String title;
  final String content;
  final String? category;
  final String status;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final List<CommunityPostImageResponseDTO> images;

  const CommunityPostResponseDTO({
    required this.postId,
    required this.userId,
    required this.authorName,
    required this.authorRole,
    this.authorAvatarUrl = '',
    required this.title,
    required this.content,
    this.category,
    required this.status,
    required this.createdAt,
    this.updatedAt,
    required this.likeCount,
    required this.commentCount,
    required this.isLiked,
    this.images = const [],
  });

  factory CommunityPostResponseDTO.fromJson(Map<String, dynamic> json) {
    return CommunityPostResponseDTO(
      postId: json['postId']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      authorName: json['authorName']?.toString() ??
          appTr('Thành viên Cộng đồng', 'Community Member'),
      authorRole: json['authorRole']?.toString() ?? 'PHOTOGRAPHER',
      authorAvatarUrl: json['authorAvatarUrl']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      category: json['category']?.toString(),
      status: json['status']?.toString() ?? 'PUBLISHED',
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
              DateTime.now().toUtc(),
      updatedAt: TimezoneUtils.parseUtcIsoDate(json['updatedAt']?.toString()),
      likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
      commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
      isLiked: json['isLiked'] == true,
      images: (json['images'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(CommunityPostImageResponseDTO.fromJson)
              .toList() ??
          [],
    );
  }

  static String localizeCategory(String rawCategory, {bool? english}) {
    final useEn = english ?? isAppEnglish;
    String pick(String vi, String en) => useEn ? en : vi;
    switch (rawCategory.trim()) {
      case 'Tất cả':
        return pick('Tất cả', 'All');
      case 'Chuyên gia':
        return pick('Chuyên gia', 'Experts');
      case 'Chưa có phản hồi':
        return pick('Chưa có phản hồi', 'Unanswered');
      case 'Bài Chuyên gia':
        return pick('Bài Chuyên gia', 'Expert Posts');
      case 'Kỹ thuật Film':
        return pick('Kỹ thuật Film', 'Film Technique');
      case 'Phòng tối':
        return pick('Phòng tối', 'Darkroom');
      case 'Thiết bị':
        return pick('Thiết bị', 'Equipment');
      case 'Góc ảnh':
        return pick('Góc ảnh', 'Photo Showcase');
      case 'Kỹ thuật chụp Film':
        return pick('Kỹ thuật chụp Film', 'Film Photography Technique');
      case 'Tráng rọi Phòng tối':
        return pick('Tráng rọi Phòng tối', 'Darkroom Developing');
      case 'Đánh giá Thiết bị & Film':
        return pick('Đánh giá Thiết bị & Film', 'Gear & Film Reviews');
      case 'Kinh nghiệm Ánh sáng Studio':
        return pick('Kinh nghiệm Ánh sáng Studio', 'Studio Lighting Tips');
      case 'Góc Ảnh Film Cộng Đồng':
        return pick('Góc Ảnh Film Cộng Đồng', 'Community Film Showcase');
      case 'Cộng đồng Film':
        return pick('Cộng đồng Film', 'Film Community');
      case 'Chia sẻ Chuyên gia':
        return pick('Chia sẻ Chuyên gia', 'Expert Insights');
      default:
        return rawCategory;
    }
  }

  static String localizeCategoryOf(BuildContext context, String rawCategory) =>
      localizeCategory(rawCategory, english: context.isEnglish);

  static String localizeRoleDisplayOf(BuildContext context, String rawRole) {
    final parts = rawRole.split('•');
    if (parts.length == 2) {
      final rawPrefix = parts[0].trim();
      final rawCat = parts[1].trim();
      String prefix = rawPrefix;
      if (rawPrefix == 'Chuyên gia Film' || rawPrefix == 'Film Expert') {
        prefix = context.tr('Chuyên gia Film', 'Film Expert');
      } else if (rawPrefix == 'Nhà cung cấp' || rawPrefix == 'Provider') {
        prefix = context.tr('Nhà cung cấp', 'Provider');
      } else if (rawPrefix == 'Nhiếp ảnh gia' || rawPrefix == 'Photographer') {
        prefix = context.tr('Nhiếp ảnh gia', 'Photographer');
      }
      final cat = localizeCategoryOf(context, rawCat);
      return '$prefix • $cat';
    }
    return rawRole;
  }

  static String formatTimeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime.toLocal());
    if (diff.inMinutes < 1) return appTr('Vừa xong', 'Just now');
    if (diff.inMinutes < 60) {
      return appTr(
        '${diff.inMinutes} phút trước',
        '${diff.inMinutes}m ago',
      );
    }
    if (diff.inHours < 24) {
      return appTr(
        '${diff.inHours} giờ trước',
        '${diff.inHours}h ago',
      );
    }
    if (diff.inDays < 30) {
      return appTr(
        '${diff.inDays} ngày trước',
        '${diff.inDays}d ago',
      );
    }
    final local = TimezoneUtils.vietnamTime(dateTime);
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  BlogPost toBlogPost() {
    final cat = (category != null && category!.trim().isNotEmpty)
        ? category!.trim()
        : 'Kỹ thuật Film';
    final upperRole = authorRole.toUpperCase();
    final isExpert = upperRole.contains('EXPERT');
    final rolePrefix = isExpert
        ? appTr('Chuyên gia Film', 'Film Expert')
        : upperRole.contains('PROVIDER')
            ? appTr('Nhà cung cấp', 'Provider')
            : appTr('Nhiếp ảnh gia', 'Photographer');
    final roleDisplay = '$rolePrefix • ${localizeCategory(cat)}';

    final String? mainImg = images.isNotEmpty ? images.first.imageUrl : null;

    final resolvedAvatar = authorAvatarUrl.trim().isNotEmpty
        ? authorAvatarUrl.trim()
        : (isExpert
            ? 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150&auto=format&fit=crop&q=80'
            : 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150&auto=format&fit=crop&q=80');

    return BlogPost(
      id: postId,
      authorUserId: userId,
      authorName: authorName.trim().isNotEmpty
          ? authorName.trim()
          : appTr('Thành viên Film', 'Film Member'),
      authorRole: roleDisplay,
      authorAvatar: resolvedAvatar,
      timeAgo: formatTimeAgo(updatedAt ?? createdAt),
      title: title,
      content: content,
      imageUrl: mainImg,
      images: images.map((e) => e.imageUrl).toList(),
      category: cat,
      status: status,
      isCommunityPost: true,
      likes: likeCount,
      dislikes: 0,
      commentsCount: commentCount,
      sharesCount: 0,
      userReaction: isLiked ? 'like' : null,
    );
  }
}

class CommunityPostWriteRequestDTO {
  final String title;
  final String content;
  final String? category;
  final List<CommunityPostImageWriteRequestDTO> images;

  const CommunityPostWriteRequestDTO({
    required this.title,
    required this.content,
    this.category,
    this.images = const [],
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'title': title.trim(),
      'content': content.trim(),
      'images': images.map((e) => e.toJson()).toList(),
    };
    if (category != null && category!.trim().isNotEmpty) {
      map['category'] = category!.trim();
    }
    return map;
  }
}

class CommunityCommentResponseDTO {
  final String commentId;
  final String postId;
  final String userId;
  final String authorName;
  final String authorRole;
  final String authorAvatarUrl;
  final String? parentCommentId;
  final String content;
  final DateTime createdAt;
  final bool isMine;

  const CommunityCommentResponseDTO({
    required this.commentId,
    required this.postId,
    required this.userId,
    required this.authorName,
    required this.authorRole,
    this.authorAvatarUrl = '',
    this.parentCommentId,
    required this.content,
    required this.createdAt,
    required this.isMine,
  });

  factory CommunityCommentResponseDTO.fromJson(Map<String, dynamic> json) {
    return CommunityCommentResponseDTO(
      commentId: json['commentId']?.toString() ?? '',
      postId: json['postId']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      authorName:
          json['authorName']?.toString() ?? appTr('Thành viên', 'Member'),
      authorRole: json['authorRole']?.toString() ?? 'PHOTOGRAPHER',
      authorAvatarUrl: json['authorAvatarUrl']?.toString() ?? '',
      parentCommentId: json['parentCommentId']?.toString(),
      content: json['content']?.toString() ?? '',
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
              DateTime.now().toUtc(),
      isMine: json['isMine'] == true,
    );
  }
}

class CommunityCommentWriteRequestDTO {
  final String content;
  final String? parentCommentId;

  const CommunityCommentWriteRequestDTO({
    required this.content,
    this.parentCommentId,
  });

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'content': content.trim(),
    };
    if (parentCommentId != null && parentCommentId!.trim().isNotEmpty) {
      map['parentCommentId'] = parentCommentId!.trim();
    }
    return map;
  }
}
