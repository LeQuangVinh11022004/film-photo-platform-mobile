import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/widgets/device_image_picker.dart';
import '../../../core/widgets/fullscreen_image_viewer.dart';
import '../models/photo_collection.dart';
import '../services/photo_collection_api_service.dart';

class DigitalCollectionsScreen extends StatefulWidget {
  const DigitalCollectionsScreen({super.key});

  @override
  State<DigitalCollectionsScreen> createState() =>
      _DigitalCollectionsScreenState();
}

class _DigitalCollectionsScreenState extends State<DigitalCollectionsScreen> {
  final PhotoCollectionApiService _service = PhotoCollectionApiService();

  bool _isLoading = true;
  bool _isUploading = false;
  List<PhotoCollectionDetailResponseDTO> _collections = [];

  @override
  void initState() {
    super.initState();
    _loadCollections();
  }

  Future<void> _loadCollections() async {
    setState(() => _isLoading = true);
    final page = await _service.getMyCollections(page: 1, pageSize: 50);
    if (!mounted) return;

    if (page == null || page.items.isEmpty) {
      setState(() {
        _collections = [];
        _isLoading = false;
      });
      return;
    }

    final details = await Future.wait(
      page.items.map((item) async {
        final detail = await _service.getCollectionDetail(item.collectionId);
        return detail ??
            PhotoCollectionDetailResponseDTO(
              collectionId: item.collectionId,
              name: item.name,
              description: item.description,
              photoCount: item.photoCount,
              createdAt: item.createdAt,
              updatedAt: item.updatedAt,
            );
      }),
    );

    if (!mounted) return;
    setState(() {
      _collections = details;
      _isLoading = false;
    });
  }

  Future<void> _showCollectionEditor({
    PhotoCollectionDetailResponseDTO? existing,
  }) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final descController =
        TextEditingController(text: existing?.description ?? '');

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: dialogCtx.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          existing == null
              ? dialogCtx.tr('Tạo Album Ảnh Mới', 'Create New Photo Album')
              : dialogCtx.tr('Chỉnh Sửa Album', 'Edit Album'),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: dialogCtx.textColor,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: dialogCtx.tr('Tên album', 'Album name'),
                filled: true,
                fillColor: dialogCtx.inputColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descController,
              maxLines: 3,
              maxLength: 2000,
              decoration: InputDecoration(
                labelText: dialogCtx.tr('Mô tả (tùy chọn)', 'Description'),
                filled: true,
                fillColor: dialogCtx.inputColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(dialogCtx.tr('Hủy', 'Cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              if (nameController.text.trim().isEmpty) return;
              Navigator.pop(dialogCtx, true);
            },
            child: Text(dialogCtx.tr('Lưu', 'Save')),
          ),
        ],
      ),
    );

    final albumName = nameController.text.trim();
    final albumDesc = descController.text.trim();
    nameController.dispose();
    descController.dispose();

    if (submitted != true || !mounted || albumName.isEmpty) return;

    final req = PhotoCollectionWriteRequestDTO(
      name: albumName,
      description: albumDesc.isNotEmpty ? albumDesc : null,
    );
    final res = existing == null
        ? await _service.createCollection(req)
        : await _service.updateCollection(
            collectionId: existing.collectionId,
            request: req,
          );
    if (!mounted) return;
    if (res['success'] == true) {
      await _loadCollections();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? context.tr('Đã tạo album mới!', 'Album created!')
                : context.tr('Đã cập nhật album!', 'Album updated!'),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                context.tr('Thao tác thất bại.', 'Operation failed.'),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _confirmDeleteCollection(
    PhotoCollectionDetailResponseDTO col,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: dialogCtx.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(dialogCtx.tr('Xóa album?', 'Delete album?')),
        content: Text(
          dialogCtx.tr(
            'Toàn bộ ảnh trong "${col.name}" sẽ bị xóa vĩnh viễn.',
            'All photos in "${col.name}" will be permanently deleted.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(dialogCtx.tr('Hủy', 'Cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(dialogCtx.tr('Xóa', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final res = await _service.deleteCollection(col.collectionId);
    if (!mounted) return;
    if (res['success'] == true) {
      await _loadCollections();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('Đã xóa album.', 'Album deleted.')),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                context.tr('Không thể xóa album.', 'Unable to delete album.'),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _uploadPhotoToCollection({String? targetCollectionId}) async {
    final pickedPath = await DeviceImagePicker.pickImageFromDevice(
      context,
      title: context.tr(
        'Tải Ảnh Số Hóa Lên Album',
        'Upload Digitized Photo to Album',
      ),
    );
    if (!mounted || pickedPath == null || pickedPath.isEmpty) return;

    final localPath =
        SafeNetworkImage.extractLocalFilePath(pickedPath) ?? pickedPath;
    if (localPath.isEmpty) return;

    setState(() => _isUploading = true);
    String? collectionId = targetCollectionId;

    if (collectionId == null || collectionId.isEmpty) {
      if (_collections.isNotEmpty) {
        collectionId = _collections.first.collectionId;
      } else {
        final createRes = await _service.createCollection(
          PhotoCollectionWriteRequestDTO(
            name: context.tr('Album Ảnh Film Của Tôi', 'My Film Photo Album'),
            description: context.tr(
              'Bộ sưu tập ảnh film số hóa bạn đã tải lên.',
              'Your uploaded collection of digitized film photos.',
            ),
          ),
        );
        final created = createRes['collection'] as PhotoCollectionResponseDTO?;
        collectionId = created?.collectionId;
        if (collectionId == null || collectionId.isEmpty) {
          if (mounted) {
            setState(() => _isUploading = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  createRes['message']?.toString() ??
                      context.tr(
                        'Không thể tạo album mặc định.',
                        'Unable to create default album.',
                      ),
                ),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
          return;
        }
      }
    }

    final uploadRes = await _service.uploadPhoto(
      collectionId: collectionId,
      file: XFile(localPath),
    );
    if (!mounted) return;
    setState(() => _isUploading = false);

    if (uploadRes['success'] == true) {
      await _loadCollections();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Đã tải ảnh lên album thành công!',
              'Photo uploaded to album successfully!',
            ),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uploadRes['message']?.toString() ??
                context.tr(
                  'Không thể tải ảnh lên album.',
                  'Unable to upload photo to album.',
                ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _showPhotoActions(
    PhotoCollectionDetailResponseDTO collection,
    PhotoResponseDTO photo,
    int photoIndex,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.fullscreen_rounded,
                  color: AppColors.primary),
              title: Text(sheetCtx.tr('Xem toàn màn hình', 'View full screen')),
              onTap: () => Navigator.pop(sheetCtx, 'view'),
            ),
            ListTile(
              leading:
                  const Icon(Icons.edit_outlined, color: AppColors.primary),
              title: Text(
                sheetCtx.tr('Chỉnh sửa tiêu đề & mô tả', 'Edit title & notes'),
              ),
              onTap: () => Navigator.pop(sheetCtx, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded,
                  color: Colors.redAccent),
              title: Text(
                sheetCtx.tr('Xóa ảnh khỏi album', 'Remove photo from album'),
                style: const TextStyle(color: Colors.redAccent),
              ),
              onTap: () => Navigator.pop(sheetCtx, 'delete'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;

    if (action == 'view') {
      showFullscreenImageViewer(
        context: context,
        images: collection.photos.map((e) => e.fileUrl).toList(),
        captions: collection.photos.map((e) => e.title).toList(),
        initialIndex: photoIndex,
      );
      return;
    }

    if (action == 'delete') {
      final res = await _service.deletePhoto(
        collectionId: collection.collectionId,
        photoId: photo.photoId,
      );
      if (!mounted) return;
      if (res['success'] == true) {
        await _loadCollections();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr('Đã xóa ảnh.', 'Photo removed.')),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ??
                  context.tr('Không thể xóa ảnh.', 'Unable to delete photo.'),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      return;
    }

    if (action == 'edit') {
      final titleCtrl = TextEditingController(text: photo.title ?? '');
      final descCtrl = TextEditingController(text: photo.description ?? '');
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          backgroundColor: dialogCtx.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            dialogCtx.tr('Cập Nhật Thông Tin Ảnh', 'Update Photo Info'),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                maxLength: 200,
                decoration: InputDecoration(
                  labelText: dialogCtx.tr('Tiêu đề ảnh', 'Photo title'),
                  filled: true,
                  fillColor: dialogCtx.inputColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                maxLength: 2000,
                decoration: InputDecoration(
                  labelText: dialogCtx.tr(
                    'Ghi chú (film, máy, thông số...)',
                    'Notes (film stock, camera, settings...)',
                  ),
                  filled: true,
                  fillColor: dialogCtx.inputColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(dialogCtx.tr('Hủy', 'Cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: Text(dialogCtx.tr('Lưu', 'Save')),
            ),
          ],
        ),
      );

      final nextTitle = titleCtrl.text.trim();
      final nextDesc = descCtrl.text.trim();
      titleCtrl.dispose();
      descCtrl.dispose();

      if (saved != true || !mounted) return;
      final res = await _service.updatePhoto(
        collectionId: collection.collectionId,
        photoId: photo.photoId,
        request: PhotoUpdateRequestDTO(
          title: nextTitle.isNotEmpty ? nextTitle : null,
          description: nextDesc.isNotEmpty ? nextDesc : null,
        ),
      );
      if (!mounted) return;
      if (res['success'] == true) {
        await _loadCollections();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr('Đã cập nhật thông tin ảnh!', 'Photo info updated!'),
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message']?.toString() ??
                  context.tr(
                    'Không thể cập nhật ảnh.',
                    'Unable to update photo.',
                  ),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(
          context.tr('Album Ảnh Film Số Hóa', 'Digitized Film Albums'),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.create_new_folder_outlined,
              color: AppColors.primary,
            ),
            tooltip: context.tr('Tạo album mới', 'Create new album'),
            onPressed: _isUploading ? null : () => _showCollectionEditor(),
          ),
          IconButton(
            icon: _isUploading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  )
                : const Icon(
                    Icons.add_photo_alternate_rounded,
                    color: AppColors.primary,
                    size: 26,
                  ),
            tooltip: context.tr('Tải ảnh mới', 'Upload new photo'),
            onPressed: _isUploading ? null : () => _uploadPhotoToCollection(),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _loadCollections,
                child: _collections.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.65,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.photo_library_outlined,
                                      size: 64,
                                      color: AppColors.textHint,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      context.tr(
                                        'Chưa có album ảnh nào',
                                        'No photo albums yet',
                                      ),
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: context.textColor,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      context.tr(
                                        'Nhấn biểu tượng tạo thư mục hoặc thêm ảnh ở góc trên để lưu trữ ảnh film số hóa của bạn.',
                                        'Tap the new folder or add photo icon above to store your digitized film photos.',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: context.textSecColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(20),
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        itemCount: _collections.length,
                        itemBuilder: (context, index) {
                          final col = _collections[index];
                          final count = col.photos.isNotEmpty
                              ? col.photos.length
                              : col.photoCount;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 24),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: context.cardColor,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: context.borderColor),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        col.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 18,
                                          color: context.textColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.1,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        context.tr(
                                          '$count ảnh',
                                          count == 1
                                              ? '1 photo'
                                              : '$count photos',
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      icon: Icon(
                                        Icons.more_vert_rounded,
                                        color: context.textSecColor,
                                      ),
                                      onSelected: (value) {
                                        if (value == 'upload') {
                                          _uploadPhotoToCollection(
                                            targetCollectionId:
                                                col.collectionId,
                                          );
                                        } else if (value == 'edit') {
                                          _showCollectionEditor(existing: col);
                                        } else if (value == 'delete') {
                                          _confirmDeleteCollection(col);
                                        }
                                      },
                                      itemBuilder: (menuCtx) => [
                                        PopupMenuItem(
                                          value: 'upload',
                                          child: Text(
                                            menuCtx.tr(
                                              'Tải ảnh vào album này',
                                              'Upload photo here',
                                            ),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text(
                                            menuCtx.tr(
                                              'Đổi tên / mô tả',
                                              'Rename / edit description',
                                            ),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text(
                                            menuCtx.tr(
                                              'Xóa album',
                                              'Delete album',
                                            ),
                                            style: const TextStyle(
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                if (col.description != null &&
                                    col.description!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    col.description!.trim(),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: context.textSecColor,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),
                                if (col.photos.isEmpty)
                                  OutlinedButton.icon(
                                    onPressed: _isUploading
                                        ? null
                                        : () => _uploadPhotoToCollection(
                                              targetCollectionId:
                                                  col.collectionId,
                                            ),
                                    icon: const Icon(
                                      Icons.add_photo_alternate_outlined,
                                    ),
                                    label: Text(
                                      context.tr(
                                        'Thêm ảnh đầu tiên',
                                        'Add first photo',
                                      ),
                                    ),
                                  )
                                else
                                  SizedBox(
                                    height: 180,
                                    child: ListView.builder(
                                      scrollDirection: Axis.horizontal,
                                      physics: const BouncingScrollPhysics(),
                                      itemCount: col.photos.length,
                                      itemBuilder: (context, pIndex) {
                                        final photo = col.photos[pIndex];
                                        final title = (photo.title != null &&
                                                photo.title!.trim().isNotEmpty)
                                            ? photo.title!.trim()
                                            : context.tr(
                                                'Ảnh film #${pIndex + 1}',
                                                'Film photo #${pIndex + 1}',
                                              );
                                        return GestureDetector(
                                          onTap: () => _showPhotoActions(
                                            col,
                                            photo,
                                            pIndex,
                                          ),
                                          child: Container(
                                            margin: const EdgeInsets.only(
                                              right: 14,
                                            ),
                                            width: 150,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.08),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                            child: Stack(
                                              children: [
                                                SafeNetworkImage(
                                                  url: photo.fileUrl,
                                                  width: 150,
                                                  height: 180,
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                Positioned(
                                                  bottom: 0,
                                                  left: 0,
                                                  right: 0,
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.all(
                                                      10,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      gradient: LinearGradient(
                                                        begin: Alignment
                                                            .bottomCenter,
                                                        end:
                                                            Alignment.topCenter,
                                                        colors: [
                                                          Colors.black
                                                              .withValues(
                                                            alpha: 0.8,
                                                          ),
                                                          Colors.transparent,
                                                        ],
                                                      ),
                                                      borderRadius:
                                                          const BorderRadius
                                                              .vertical(
                                                        bottom: Radius.circular(
                                                          20,
                                                        ),
                                                      ),
                                                    ),
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Text(
                                                          title,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 11.5,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                        if (photo.description !=
                                                                null &&
                                                            photo.description!
                                                                .trim()
                                                                .isNotEmpty) ...[
                                                          const SizedBox(
                                                            height: 2,
                                                          ),
                                                          Text(
                                                            photo.description!
                                                                .trim(),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style:
                                                                const TextStyle(
                                                              color: Colors
                                                                  .white70,
                                                              fontSize: 10,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
      ),
    );
  }
}
