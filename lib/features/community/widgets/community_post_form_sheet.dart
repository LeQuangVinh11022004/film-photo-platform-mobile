import 'dart:io';
import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:toastification/toastification.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_upload_converter.dart';
import '../../../core/utils/image_utils.dart';
import '../models/community_post_api_models.dart';
import '../services/community_post_api_service.dart';

typedef MultiImagePickerCallback = Future<List<XFile>> Function();

Future<String?> showCommunityPostFormSheet({
  required BuildContext context,
  required CommunityPostApiService apiService,
  CommunityPostResponseDTO? existing,
  MultiImagePickerCallback? pickMultiImages,
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      fullscreenDialog: true,
      builder: (_) => _CommunityPostFormScreen(
        apiService: apiService,
        existing: existing,
        pickMultiImages: pickMultiImages,
      ),
    ),
  );
}

class _DraftPostImage {
  XFile? file;
  String? uploadedUrl;
  final TextEditingController captionController;

  _DraftPostImage({
    this.file,
    this.uploadedUrl,
    String initialCaption = '',
  }) : captionController = TextEditingController(text: initialCaption);

  void dispose() {
    captionController.dispose();
  }
}

class _CommunityPostFormScreen extends StatefulWidget {
  final CommunityPostApiService apiService;
  final CommunityPostResponseDTO? existing;
  final MultiImagePickerCallback? pickMultiImages;

  const _CommunityPostFormScreen({
    required this.apiService,
    this.existing,
    this.pickMultiImages,
  });

  @override
  State<_CommunityPostFormScreen> createState() =>
      _CommunityPostFormScreenState();
}

class _CommunityPostFormScreenState extends State<_CommunityPostFormScreen> {
  static const int _maxImages = 10;
  static const int _maxContentLength = 4000;
  static const List<String> _defaultCategories = [
    'Kỹ thuật chụp Film',
    'Tráng rọi Phòng tối',
    'Đánh giá Thiết bị & Film',
    'Kinh nghiệm Ánh sáng Studio',
    'Góc Ảnh Film Cộng Đồng',
  ];

  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late final List<String> _categories;
  late String _selectedCategory;

  final List<_DraftPostImage> _selectedImages = [];
  bool _isSubmitting = false;
  String? _submittingStatus;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _contentController = TextEditingController(text: existing?.content ?? '');

    _categories = List<String>.from(_defaultCategories);
    _selectedCategory =
        (existing?.category != null && existing!.category!.trim().isNotEmpty)
            ? existing.category!.trim()
            : _categories.first;
    if (!_categories.contains(_selectedCategory)) {
      _categories.add(_selectedCategory);
    }

    if (existing != null && existing.images.isNotEmpty) {
      final sorted = List<CommunityPostImageResponseDTO>.from(existing.images)
        ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      for (final img in sorted) {
        if (img.imageUrl.trim().isNotEmpty) {
          final rawCaption = img.caption?.trim() ?? '';
          final initialCaption =
              rawCaption == existing.title.trim() ? '' : rawCaption;
          _selectedImages.add(
            _DraftPostImage(
              uploadedUrl: img.imageUrl.trim(),
              initialCaption: initialCaption,
            ),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    for (final img in _selectedImages) {
      img.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImages() async {
    final remaining = _maxImages - _selectedImages.length;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Bạn chỉ có thể đính kèm tối đa $_maxImages ảnh.',
              'You can attach up to $_maxImages photos.',
            ),
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      final pickedFiles = widget.pickMultiImages != null
          ? await widget.pickMultiImages!()
          : await ImagePicker().pickMultiImage(
              imageQuality: 85,
              maxWidth: 2000,
              maxHeight: 2000,
            );

      if (!mounted || pickedFiles.isEmpty) return;

      final existingPaths = _selectedImages
          .where((e) => e.file != null)
          .map((e) => e.file!.path)
          .toSet();

      final newFiles = pickedFiles
          .where((f) => f.path.trim().isNotEmpty && !existingPaths.contains(f.path))
          .toList();

      if (newFiles.isEmpty) return;

      final toAdd = newFiles.take(remaining).toList();
      final skippedCount = newFiles.length - toAdd.length;

      setState(() {
        for (final file in toAdd) {
          _selectedImages.add(_DraftPostImage(file: file));
        }
      });

      if (skippedCount > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Đã thêm ${toAdd.length} ảnh (tối đa $_maxImages ảnh/bài đăng).',
                'Added ${toAdd.length} photos (max $_maxImages photos/post).',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Không thể mở thư viện ảnh: $e',
              'Could not open photo library: $e',
            ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _removeImageAt(int index) {
    if (index < 0 || index >= _selectedImages.length) return;
    setState(() {
      final removed = _selectedImages.removeAt(index);
      removed.dispose();
    });
  }

  void _clearAllImages() {
    setState(() {
      for (final img in _selectedImages) {
        img.dispose();
      }
      _selectedImages.clear();
    });
  }

  void _moveImage(int oldIndex, int newIndex) {
    if (newIndex < 0 || newIndex >= _selectedImages.length) return;
    setState(() {
      final item = _selectedImages.removeAt(oldIndex);
      _selectedImages.insert(newIndex, item);
    });
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    if (title.isEmpty || title.length > 255 || content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Nhập nội dung và tiêu đề tối đa 255 ký tự.',
              'Please enter content and a title up to 255 characters.',
            ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (content.length > _maxContentLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Nội dung bài đăng tối đa $_maxContentLength ký tự.',
              'Post content cannot exceed $_maxContentLength characters.',
            ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    for (var i = 0; i < _selectedImages.length; i++) {
      if (_selectedImages[i].captionController.text.trim().length > 500) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Chú thích ảnh #${i + 1} tối đa 500 ký tự.',
                'Caption for photo #${i + 1} cannot exceed 500 characters.',
              ),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
      _submittingStatus = null;
    });

    final pendingUploadIndices = <int>[
      for (var i = 0; i < _selectedImages.length; i++)
        if (_selectedImages[i].file != null) i,
    ];

    for (var step = 0; step < pendingUploadIndices.length; step++) {
      final idx = pendingUploadIndices[step];
      final draft = _selectedImages[idx];
      if (!mounted) return;
      setState(() {
        _submittingStatus = context.tr(
          'Đang kiểm tra định dạng ảnh ${step + 1}/${pendingUploadIndices.length}...',
          'Checking image format ${step + 1}/${pendingUploadIndices.length}...',
        );
      });

      final PreparedUploadImage preparedImage;
      try {
        preparedImage = await ImageUploadConverter.prepareForUpload(draft.file!);
      } on FormatException catch (e) {
        if (!mounted) return;
        setState(() {
          _isSubmitting = false;
          _submittingStatus = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Ảnh #${idx + 1}: ${e.message}',
                'Photo #${idx + 1}: ${e.message}',
              ),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      if (preparedImage.bytes.length > 10 * 1024 * 1024) {
        if (!mounted) return;
        setState(() {
          _isSubmitting = false;
          _submittingStatus = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Ảnh #${idx + 1} vượt quá giới hạn 10MB. Vui lòng chọn ảnh nhỏ hơn.',
                'Photo #${idx + 1} exceeds the 10MB limit. Please choose a smaller photo.',
              ),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      if (!mounted) return;
      setState(() {
        _submittingStatus = context.tr(
          'Đang tải ảnh ${step + 1}/${pendingUploadIndices.length}...',
          'Uploading photo ${step + 1}/${pendingUploadIndices.length}...',
        );
      });

      final uploadResult = await widget.apiService.uploadPostImage(
        preparedImage.toXFile(),
      );
      if (!mounted) return;
      if (uploadResult['success'] != true) {
        setState(() {
          _isSubmitting = false;
          _submittingStatus = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uploadResult['message']?.toString() ??
                  context.tr(
                    'Không thể tải ảnh #${idx + 1} lên.',
                    'Could not upload photo #${idx + 1}.',
                  ),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }
      draft.uploadedUrl = (uploadResult['imageUrl'] as String).trim();
      draft.file = null;
    }

    if (!mounted) return;
    setState(() {
      _submittingStatus = _isEditing
          ? context.tr('Đang lưu bài đăng...', 'Saving post...')
          : context.tr('Đang đăng bài...', 'Publishing post...');
    });

    final List<CommunityPostImageWriteRequestDTO> imageDtos = [];
    for (var i = 0; i < _selectedImages.length; i++) {
      final draft = _selectedImages[i];
      final url = draft.uploadedUrl?.trim() ?? '';
      if (url.isEmpty) continue;
      final captionText = draft.captionController.text.trim();
      imageDtos.add(
        CommunityPostImageWriteRequestDTO(
          imageUrl: url,
          caption: captionText.isNotEmpty ? captionText : title,
          displayOrder: imageDtos.length,
        ),
      );
    }

    final requestDto = CommunityPostWriteRequestDTO(
      title: title,
      content: content,
      category: _selectedCategory,
      images: imageDtos,
    );

    final Map<String, dynamic> res = _isEditing
        ? await widget.apiService.updatePost(
            postId: widget.existing!.postId,
            request: requestDto,
          )
        : await widget.apiService.createPost(requestDto);

    if (!mounted) return;

    if (res['success'] == true) {
      Navigator.pop(context, title);
    } else {
      setState(() {
        _isSubmitting = false;
        _submittingStatus = null;
      });
      toastification.show(
        context: context,
        type: ToastificationType.error,
        style: ToastificationStyle.flatColored,
        title: Text(context.tr('Không thể lưu bài đăng', 'Could not save post')),
        description: Text(
          res['message']?.toString() ??
              context.tr(
                'Vui lòng kiểm tra lại kết nối.',
                'Please check your connection.',
              ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 4),
        showProgressBar: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final systemBottomInset = keyboardVisible
        ? 0.0
        : math.max(
            MediaQuery.paddingOf(context).bottom,
            MediaQuery.viewPaddingOf(context).bottom,
          );

    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        backgroundColor: context.bgColor,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: context.cardColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: context.textColor),
          tooltip: context.tr('Đóng', 'Close'),
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
        ),
        title: Text(
          _isEditing
              ? context.tr(
                  'Chỉnh Sửa Bài Đăng Cộng Đồng',
                  'Edit Community Post',
                )
              : context.tr(
                  'Đăng Bài Chia Sẻ Cộng Đồng',
                  'Share Community Post',
                ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: context.textColor,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: context.borderColor),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.tr('Danh mục bài đăng', 'Post category'),
                  filled: true,
                  fillColor: context.cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: context.borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: context.borderColor),
                  ),
                ),
                items: _categories
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(
                          CommunityPostResponseDTO.localizeCategoryOf(
                            context,
                            c,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _isSubmitting
                    ? null
                    : (val) {
                        if (val != null) {
                          setState(() => _selectedCategory = val);
                        }
                      },
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _titleController,
                enabled: !_isSubmitting,
                maxLength: 255,
                decoration: InputDecoration(
                  labelText: context.tr('Tiêu đề bài đăng', 'Post title'),
                  counterText: '',
                  filled: true,
                  fillColor: context.cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: context.borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: context.borderColor),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _contentController,
                enabled: !_isSubmitting,
                maxLength: _maxContentLength,
                minLines: 6,
                maxLines: 12,
                decoration: InputDecoration(
                  labelText: context.tr(
                    'Nội dung chia sẻ cùng cộng đồng...',
                    'Share your thoughts with the community...',
                  ),
                  alignLabelWithHint: true,
                  filled: true,
                  fillColor: context.cardColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: context.borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: context.borderColor),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.tr(
                      'Ảnh đính kèm (${_selectedImages.length}/$_maxImages)',
                      'Attached photos (${_selectedImages.length}/$_maxImages)',
                    ),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textColor,
                    ),
                  ),
                  if (_selectedImages.isNotEmpty)
                    TextButton(
                      onPressed: _isSubmitting ? null : _clearAllImages,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        context.tr('Xóa tất cả', 'Clear all'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _isSubmitting || _selectedImages.length >= _maxImages
                    ? null
                    : _pickImages,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  side: BorderSide(
                    color: context.accentColor.withValues(alpha: 0.6),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.photo_library_outlined),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _selectedImages.isEmpty
                            ? context.tr(
                                'Chọn nhiều ảnh từ thư viện',
                                'Select multiple photos from gallery',
                              )
                            : context.tr(
                                'Thêm ảnh từ thư viện (${_maxImages - _selectedImages.length} còn lại)',
                                'Add photos from gallery (${_maxImages - _selectedImages.length} left)',
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                context.tr(
                  'Hỗ trợ JPG, PNG, WEBP (ảnh định dạng khác sẽ tự động chuyển đổi sang PNG trước khi tải lên).',
                  'Supports JPG, PNG, WEBP (other formats are automatically converted to PNG before upload).',
                ),
                style: TextStyle(
                  fontSize: 12,
                  color: context.textSecColor,
                ),
              ),
              if (_selectedImages.isNotEmpty) ...[
                const SizedBox(height: 14),
                ...List.generate(_selectedImages.length, (index) {
                  final draft = _selectedImages[index];
                  return _buildImageItemCard(context, draft, index);
                }),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + systemBottomInset),
        decoration: BoxDecoration(
          color: context.cardColor,
          border: Border(top: BorderSide(color: context.borderColor)),
        ),
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: _isSubmitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.accentColor,
              disabledBackgroundColor: context.accentColor.withValues(alpha: 0.6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: _isSubmitting
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      ),
                      if (_submittingStatus != null) ...[
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            _submittingStatus!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ],
                  )
                : Text(
                    _isEditing
                        ? context.tr('Lưu Thay Đổi', 'Save Changes')
                        : context.tr('Đăng Bài Ngay', 'Publish Now'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildImageItemCard(
    BuildContext context,
    _DraftPostImage draft,
    int index,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: draft.file != null
                    ? Image.file(
                        File(draft.file!.path),
                        width: double.infinity,
                        height: 170,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: double.infinity,
                          height: 170,
                          color: context.inputColor,
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.image_outlined,
                            size: 36,
                            color: context.textSecColor,
                          ),
                        ),
                      )
                    : SafeNetworkImage(
                        url: draft.uploadedUrl ?? '',
                        width: double.infinity,
                        height: 170,
                        borderRadius: BorderRadius.circular(12),
                      ),
              ),
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    context.tr('Ảnh #${index + 1}', 'Photo #${index + 1}'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (index > 0)
                      _buildImageOverlayAction(
                        icon: Icons.arrow_upward_rounded,
                        tooltip: context.tr(
                          'Đưa ảnh lên trước',
                          'Move photo earlier',
                        ),
                        onPressed: _isSubmitting
                            ? null
                            : () => _moveImage(index, index - 1),
                      ),
                    if (index < _selectedImages.length - 1) ...[
                      const SizedBox(width: 6),
                      _buildImageOverlayAction(
                        icon: Icons.arrow_downward_rounded,
                        tooltip: context.tr(
                          'Đưa ảnh xuống sau',
                          'Move photo later',
                        ),
                        onPressed: _isSubmitting
                            ? null
                            : () => _moveImage(index, index + 1),
                      ),
                    ],
                    const SizedBox(width: 6),
                    _buildImageOverlayAction(
                      icon: Icons.close_rounded,
                      tooltip: context.tr('Xóa ảnh', 'Remove photo'),
                      onPressed:
                          _isSubmitting ? null : () => _removeImageAt(index),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: draft.captionController,
            enabled: !_isSubmitting,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: context.tr(
                'Chú thích ảnh #${index + 1} (tùy chọn)',
                'Caption for photo #${index + 1} (optional)',
              ),
              counterText: '',
              filled: true,
              fillColor: context.inputColor,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageOverlayAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return CircleAvatar(
      radius: 16,
      backgroundColor: Colors.black.withValues(alpha: 0.6),
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: tooltip,
        icon: Icon(icon, size: 16, color: Colors.white),
        onPressed: onPressed,
      ),
    );
  }
}
