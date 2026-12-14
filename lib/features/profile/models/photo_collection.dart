import '../../../core/utils/timezone_utils.dart';

class FilmPhoto {
  final String id;
  final String title;
  final String imageUrl;
  final String filmStock;
  final String cameraUsed;
  final String lensUsed;
  final String dateTaken;
  final int likes;

  FilmPhoto({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.filmStock,
    required this.cameraUsed,
    required this.lensUsed,
    required this.dateTaken,
    this.likes = 0,
  });
}

class PhotoCollection {
  final String id;
  final String albumName;
  final String coverImage;
  final String description;
  final int _initialPhotoCount;
  final List<FilmPhoto> photos;

  PhotoCollection({
    required this.id,
    required this.albumName,
    required this.coverImage,
    required this.description,
    int photoCount = 0,
    required this.photos,
  }) : _initialPhotoCount = photoCount;

  int get photoCount => photos.isNotEmpty ? photos.length : _initialPhotoCount;

  /// Bộ nhớ đệm cục bộ trong phiên (xóa sạch khi đăng xuất)
  static final List<PhotoCollection> collections = [];

  static void clear() {
    collections.clear();
  }
}

class PhotoCollectionResponseDTO {
  final String collectionId;
  final String name;
  final String? description;
  final int photoCount;
  final String? coverPhotoUrl;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const PhotoCollectionResponseDTO({
    required this.collectionId,
    required this.name,
    this.description,
    required this.photoCount,
    this.coverPhotoUrl,
    required this.createdAt,
    this.updatedAt,
  });

  factory PhotoCollectionResponseDTO.fromJson(Map<String, dynamic> json) {
    return PhotoCollectionResponseDTO(
      collectionId: json['collectionId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      photoCount: (json['photoCount'] as num?)?.toInt() ?? 0,
      coverPhotoUrl: json['coverPhotoUrl']?.toString(),
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
              DateTime.now().toUtc(),
      updatedAt: TimezoneUtils.parseUtcIsoDate(json['updatedAt']?.toString()),
    );
  }
}

class PhotoResponseDTO {
  final String photoId;
  final String collectionId;
  final String fileUrl;
  final String? title;
  final String? description;
  final DateTime createdAt;

  const PhotoResponseDTO({
    required this.photoId,
    required this.collectionId,
    required this.fileUrl,
    this.title,
    this.description,
    required this.createdAt,
  });

  factory PhotoResponseDTO.fromJson(Map<String, dynamic> json) {
    return PhotoResponseDTO(
      photoId: json['photoId']?.toString() ?? '',
      collectionId: json['collectionId']?.toString() ?? '',
      fileUrl: json['fileUrl']?.toString() ?? '',
      title: json['title']?.toString(),
      description: json['description']?.toString(),
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
              DateTime.now().toUtc(),
    );
  }
}

class PhotoCollectionDetailResponseDTO {
  final String collectionId;
  final String name;
  final String? description;
  final int photoCount;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final List<PhotoResponseDTO> photos;

  const PhotoCollectionDetailResponseDTO({
    required this.collectionId,
    required this.name,
    this.description,
    required this.photoCount,
    required this.createdAt,
    this.updatedAt,
    this.photos = const [],
  });

  factory PhotoCollectionDetailResponseDTO.fromJson(Map<String, dynamic> json) {
    return PhotoCollectionDetailResponseDTO(
      collectionId: json['collectionId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      photoCount: (json['photoCount'] as num?)?.toInt() ?? 0,
      createdAt:
          TimezoneUtils.parseUtcIsoDate(json['createdAt']?.toString()) ??
              DateTime.now().toUtc(),
      updatedAt: TimezoneUtils.parseUtcIsoDate(json['updatedAt']?.toString()),
      photos: (json['photos'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(PhotoResponseDTO.fromJson)
              .toList() ??
          const [],
    );
  }
}

class PhotoCollectionWriteRequestDTO {
  final String name;
  final String? description;

  const PhotoCollectionWriteRequestDTO({
    required this.name,
    this.description,
  });

  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'description': (description != null && description!.trim().isNotEmpty)
            ? description!.trim()
            : null,
      };
}

class PhotoAddRequestDTO {
  final String fileUrl;
  final String? title;
  final String? description;

  const PhotoAddRequestDTO({
    required this.fileUrl,
    this.title,
    this.description,
  });

  Map<String, dynamic> toJson() => {
        'fileUrl': fileUrl.trim(),
        if (title != null && title!.trim().isNotEmpty) 'title': title!.trim(),
        if (description != null && description!.trim().isNotEmpty)
          'description': description!.trim(),
      };
}

class PhotoUpdateRequestDTO {
  final String? title;
  final String? description;

  const PhotoUpdateRequestDTO({
    this.title,
    this.description,
  });

  Map<String, dynamic> toJson() => {
        'title':
            (title != null && title!.trim().isNotEmpty) ? title!.trim() : null,
        'description': (description != null && description!.trim().isNotEmpty)
            ? description!.trim()
            : null,
      };
}
