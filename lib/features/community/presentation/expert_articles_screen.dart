import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/services/app_data_sync_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../../core/widgets/device_image_picker.dart';
import '../../workshop/models/article_api_models.dart';
import '../../workshop/services/article_api_service.dart';
import '../widgets/article_detail_sheet.dart';

class ExpertArticlesScreen extends StatefulWidget {
  final bool isEmbeddedInTab;

  const ExpertArticlesScreen({
    super.key,
    this.isEmbeddedInTab = false,
  });

  @override
  State<ExpertArticlesScreen> createState() => _ExpertArticlesScreenState();
}

class _ExpertArticlesScreenState extends State<ExpertArticlesScreen> {
  static const Color _accent = Color(0xFF7C5CFC);

  final ArticleApiService _articleApi = ArticleApiService();
  final AppDataSyncService _syncService = AppDataSyncService();
  final Map<DataSyncTopic, int> _seenSyncRevisions = {};
  static const _syncTopics = [DataSyncTopic.articles];

  bool _isLoading = true;
  bool _hasError = false;
  String _statusFilter = ''; // '', PUBLISHED, DRAFT, HIDDEN
  List<ArticleResponseDTO> _articles = [];

  @override
  void initState() {
    super.initState();
    _syncService.markSynced(_syncTopics, _seenSyncRevisions);
    _syncService.addListener(_onDataSync);
    _loadArticles();
  }

  @override
  void dispose() {
    _syncService.removeListener(_onDataSync);
    super.dispose();
  }

  void _onDataSync() {
    if (!mounted) return;
    if (_syncService.hasPendingChanges(_syncTopics, _seenSyncRevisions)) {
      _syncService.markSynced(_syncTopics, _seenSyncRevisions);
      _loadArticles();
    }
  }

  Future<void> _loadArticles() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });
    }
    final res = await _articleApi.getMyExpertArticles(
      status: _statusFilter.isEmpty ? null : _statusFilter,
      page: 1,
      pageSize: 50,
    );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (res == null) {
        _hasError = true;
      } else {
        _articles = res.items;
      }
    });
  }

  Future<void> _openForm({ArticleResponseDTO? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ExpertArticleFormSheet(
        existing: existing,
        articleApi: _articleApi,
      ),
    );
    if (saved == true && mounted) {
      await _loadArticles();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing != null
                ? context.tr(
                    'Đã cập nhật bài viết chuyên môn!',
                    'Technical article updated!',
                  )
                : context.tr(
                    'Đã lưu bài viết chuyên môn!',
                    'Technical article saved!',
                  ),
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _changeStatus(ArticleResponseDTO item, String nextStatus) async {
    final res = await _articleApi.updateArticleStatus(
      articleId: item.articleId,
      status: nextStatus,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      await _loadArticles();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(
              'Đã cập nhật trạng thái bài viết!',
              'Article status updated!',
            ),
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
                  'Không thể cập nhật trạng thái.',
                  'Could not update status.',
                ),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _confirmDelete(ArticleResponseDTO item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('Xóa bài viết chuyên sâu?', 'Delete article?')),
        content: Text(
          ctx.tr(
            'Bạn có chắc muốn xóa bài "${item.title}"?',
            'Are you sure you want to delete "${item.title}"?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.tr('Hủy', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: Text(ctx.tr('Xóa', 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final res = await _articleApi.deleteArticle(item.articleId);
    if (!mounted) return;
    if (res['success'] == true) {
      await _loadArticles();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr('Đã xóa bài viết.', 'Article deleted.'),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                context.tr('Không thể xóa bài viết.', 'Could not delete article.'),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusOptions = <({String code, String label})>[
      (code: '', label: context.tr('Tất cả', 'All')),
      (code: 'PUBLISHED', label: context.tr('Đã xuất bản', 'Published')),
      (code: 'DRAFT', label: context.tr('Bản nháp', 'Draft')),
      (code: 'HIDDEN', label: context.tr('Đang ẩn', 'Hidden')),
    ];

    final bottomNavOffset = widget.isEmbeddedInTab
        ? math.max(
              MediaQuery.paddingOf(context).bottom,
              MediaQuery.viewPaddingOf(context).bottom,
            ) +
            84.0
        : 0.0;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isEmbeddedInTab,
        title: Text(
          context.tr('Bài viết Chuyên sâu', 'Technical Articles'),
        ),
        actions: [
          IconButton(
            tooltip: context.tr('Viết bài mới', 'Write article'),
            onPressed: () => _openForm(),
            icon: const Icon(Icons.post_add_rounded),
          ),
        ],
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: bottomNavOffset),
        child: FloatingActionButton.extended(
          heroTag: widget.isEmbeddedInTab
              ? 'expert_article_tab_fab'
              : 'expert_article_fab',
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          onPressed: () => _openForm(),
          icon: const Icon(Icons.edit_note_rounded),
          label: Text(context.tr('Viết bài chuyên sâu', 'New Article')),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: statusOptions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final opt = statusOptions[i];
                final selected = _statusFilter == opt.code;
                return ChoiceChip(
                  label: Text(opt.label),
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: _accent,
                  backgroundColor: context.cardColor,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : context.textColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                  onSelected: (_) {
                    if (_statusFilter == opt.code) return;
                    setState(() => _statusFilter = opt.code);
                    _loadArticles();
                  },
                );
              },
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: _accent),
                  )
                : _hasError
                    ? Center(
                        child: TextButton.icon(
                          onPressed: _loadArticles,
                          icon: const Icon(Icons.refresh_rounded, color: _accent),
                          label: Text(
                            context.tr(
                              'Không thể tải danh sách bài viết. Nhấn để thử lại.',
                              'Could not load articles. Tap to retry.',
                            ),
                          ),
                        ),
                      )
                    : _articles.isEmpty
                        ? RefreshIndicator(
                            color: _accent,
                            onRefresh: _loadArticles,
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(32, 80, 32, 120),
                              children: [
                                Icon(
                                  Icons.article_outlined,
                                  size: 56,
                                  color: context.textSecColor.withValues(alpha: 0.5),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  context.tr(
                                    'Chưa có bài viết chuyên sâu nào',
                                    'No technical articles yet',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: context.textColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  context.tr(
                                    'Soạn các bài cẩm nang đo sáng, tráng rọi phòng tối và đánh giá film để Photographer tham khảo.',
                                    'Write in-depth guides on metering, darkroom developing, and film stocks for Photographers.',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: context.textSecColor,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            color: _accent,
                            onRefresh: _loadArticles,
                            child: ListView.builder(
                              padding: EdgeInsets.fromLTRB(
                                16,
                                10,
                                16,
                                110 + bottomNavOffset,
                              ),
                              itemCount: _articles.length,
                              itemBuilder: (ctx, i) {
                                final item = _articles[i];
                                final upper = item.status.trim().toUpperCase();
                                final localTime = TimezoneUtils.vietnamTime(
                                  item.publishedAt ?? item.createdAt,
                                );
                                return Card(
                                  color: context.cardColor,
                                  elevation: 0,
                                  margin: const EdgeInsets.only(bottom: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    side: BorderSide(color: context.borderColor),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(18),
                                    onTap: () => showArticleDetailSheet(
                                      context: context,
                                      initialArticle: item,
                                      isExpertOwner: true,
                                      onEdit: (a) => _openForm(existing: a),
                                      onDelete: _confirmDelete,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (item.coverImageUrl
                                              .trim()
                                              .isNotEmpty) ...[
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: SafeNetworkImage(
                                                url: item.coverImageUrl,
                                                width: double.infinity,
                                                height: 150,
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                          ],
                                          Row(
                                            children: [
                                              _StatusBadge(status: upper),
                                              if (item.category != null &&
                                                  item.category!
                                                      .trim()
                                                      .isNotEmpty) ...[
                                                const SizedBox(width: 8),
                                                Flexible(
                                                  child: Text(
                                                    item.category!,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: _accent,
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              const Spacer(),
                                              PopupMenuButton<String>(
                                                onSelected: (action) {
                                                  if (action == 'edit') {
                                                    _openForm(existing: item);
                                                  } else if (action ==
                                                      'delete') {
                                                    _confirmDelete(item);
                                                  } else {
                                                    _changeStatus(item, action);
                                                  }
                                                },
                                                itemBuilder: (menuCtx) => [
                                                  PopupMenuItem(
                                                    value: 'edit',
                                                    child: Text(
                                                      menuCtx.tr(
                                                        'Chỉnh sửa nội dung',
                                                        'Edit article',
                                                      ),
                                                    ),
                                                  ),
                                                  if (upper != 'PUBLISHED')
                                                    PopupMenuItem(
                                                      value: 'PUBLISHED',
                                                      child: Text(
                                                        menuCtx.tr(
                                                          'Xuất bản ngay',
                                                          'Publish now',
                                                        ),
                                                      ),
                                                    ),
                                                  if (upper != 'DRAFT')
                                                    PopupMenuItem(
                                                      value: 'DRAFT',
                                                      child: Text(
                                                        menuCtx.tr(
                                                          'Chuyển về bản nháp',
                                                          'Move to draft',
                                                        ),
                                                      ),
                                                    ),
                                                  if (upper != 'HIDDEN')
                                                    PopupMenuItem(
                                                      value: 'HIDDEN',
                                                      child: Text(
                                                        menuCtx.tr(
                                                          'Ẩn bài viết',
                                                          'Hide article',
                                                        ),
                                                      ),
                                                    ),
                                                  PopupMenuItem(
                                                    value: 'delete',
                                                    child: Text(
                                                      menuCtx.tr(
                                                        'Xóa bài viết',
                                                        'Delete article',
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
                                          const SizedBox(height: 6),
                                          Text(
                                            item.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: context.textColor,
                                            ),
                                          ),
                                          if (item.summary != null &&
                                              item.summary!
                                                  .trim()
                                                  .isNotEmpty) ...[
                                            const SizedBox(height: 5),
                                            Text(
                                              item.summary!,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: context.textSecColor,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          Text(
                                            DateFormat('dd/MM/yyyy HH:mm')
                                                .format(localTime),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: context.textSecColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'PUBLISHED' => (context.tr('Đã xuất bản', 'Published'), Colors.green),
      'HIDDEN' => (context.tr('Đang ẩn', 'Hidden'), Colors.orange),
      _ => (context.tr('Bản nháp', 'Draft'), Colors.blueGrey),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ExpertArticleFormSheet extends StatefulWidget {
  final ArticleResponseDTO? existing;
  final ArticleApiService articleApi;

  const _ExpertArticleFormSheet({
    required this.existing,
    required this.articleApi,
  });

  @override
  State<_ExpertArticleFormSheet> createState() =>
      _ExpertArticleFormSheetState();
}

class _ExpertArticleFormSheetState extends State<_ExpertArticleFormSheet> {
  static const Color _accent = Color(0xFF7C5CFC);
  static const List<String> _presetCategories = [
    'Kỹ thuật chụp Film',
    'Phòng tối & Hóa chất',
    'Đo sáng Zone System',
    'Đánh giá Thiết bị',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _summaryCtrl;
  late final TextEditingController _contentCtrl;
  String _coverImageUrl = '';
  bool _publishImmediately = true;
  bool _isUploadingCover = false;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _titleCtrl = TextEditingController(text: ex?.title ?? '');
    _categoryCtrl = TextEditingController(text: ex?.category?.trim() ?? '');
    _summaryCtrl = TextEditingController(text: ex?.summary ?? '');
    _contentCtrl = TextEditingController(text: ex?.content ?? '');
    _coverImageUrl = ex?.coverImageUrl ?? '';
    _publishImmediately = ex == null || ex.isPublished;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _categoryCtrl.dispose();
    _summaryCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadCover() async {
    final picked = await DeviceImagePicker.pickImageFromDevice(
      context,
      title: context.tr('Chọn ảnh bìa bài viết', 'Select article cover image'),
    );
    if (!mounted || picked == null || picked.isEmpty) return;
    final localPath = SafeNetworkImage.extractLocalFilePath(picked) ?? picked;
    if (localPath.isEmpty) return;

    setState(() {
      _isUploadingCover = true;
      _errorText = null;
    });
    final res = await widget.articleApi.uploadCoverImage(XFile(localPath));
    if (!mounted) return;
    setState(() {
      _isUploadingCover = false;
      if (res['success'] == true) {
        _coverImageUrl = res['coverImageUrl']?.toString() ?? '';
      } else {
        _errorText = res['message']?.toString();
      }
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting || _isUploadingCover) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    final catText = _categoryCtrl.text.trim();
    final req = ArticleWriteRequestDTO(
      title: _titleCtrl.text.trim(),
      summary: _summaryCtrl.text.trim(),
      content: _contentCtrl.text.trim(),
      coverImageUrl: _coverImageUrl,
      category: catText.isNotEmpty ? catText : null,
      publishImmediately: _publishImmediately,
    );

    final res = widget.existing != null
        ? await widget.articleApi.updateArticle(
            articleId: widget.existing!.articleId,
            request: req,
          )
        : await widget.articleApi.createArticle(req);

    if (!mounted) return;
    if (res['success'] == true) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _isSubmitting = false;
        _errorText = res['message']?.toString() ??
            context.tr('Không thể lưu bài viết.', 'Could not save article.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final safeBottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final isEditing = widget.existing != null;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 22 + safeBottom),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: context.borderColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isEditing
                              ? context.tr(
                                  'Chỉnh Sửa Bài Viết Chuyên Sâu',
                                  'Edit Technical Article',
                                )
                              : context.tr(
                                  'Viết Bài Chuyên Sâu Mới',
                                  'New Technical Article',
                                ),
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: context.textColor,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  if (_errorText != null) ...[
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _errorText!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (_coverImageUrl.trim().isNotEmpty) ...[
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SafeNetworkImage(
                            url: _coverImageUrl,
                            width: double.infinity,
                            height: 150,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black54,
                            ),
                            onPressed: () =>
                                setState(() => _coverImageUrl = ''),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  OutlinedButton.icon(
                    onPressed: _isUploadingCover ? null : _pickAndUploadCover,
                    icon: _isUploadingCover
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(
                      _coverImageUrl.isEmpty
                          ? context.tr('Tải ảnh bìa bài viết', 'Upload cover image')
                          : context.tr('Đổi ảnh bìa khác', 'Change cover image'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _titleCtrl,
                    decoration: InputDecoration(
                      labelText: context.tr('Tiêu đề bài viết', 'Article title'),
                      filled: true,
                      fillColor: context.bgColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? context.tr(
                            'Vui lòng nhập tiêu đề.',
                            'Please enter a title.',
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _categoryCtrl,
                    decoration: InputDecoration(
                      labelText: context.tr(
                        'Chuyên mục (Tùy chọn, tối đa 100 ký tự)',
                        'Category (Optional, max 100 chars)',
                      ),
                      hintText: context.tr(
                        'VD: Phòng tối & Hóa chất',
                        'e.g. Darkroom & Chemicals',
                      ),
                      filled: true,
                      fillColor: context.bgColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    validator: (v) =>
                        (v != null && v.trim().length > 100)
                            ? context.tr(
                                'Chuyên mục tối đa 100 ký tự.',
                                'Category must be at most 100 characters.',
                              )
                            : null,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _presetCategories
                        .map(
                          (preset) => ActionChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              preset,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onPressed: () =>
                                setState(() => _categoryCtrl.text = preset),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _summaryCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: context.tr(
                        'Tóm tắt ngắn (Tùy chọn)',
                        'Short summary (Optional)',
                      ),
                      filled: true,
                      fillColor: context.bgColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _contentCtrl,
                    minLines: 6,
                    maxLines: 12,
                    decoration: InputDecoration(
                      labelText: context.tr(
                        'Nội dung chuyên sâu',
                        'In-depth content',
                      ),
                      alignLabelWithHint: true,
                      filled: true,
                      fillColor: context.bgColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? context.tr(
                            'Vui lòng nhập nội dung bài viết.',
                            'Please enter article content.',
                          )
                        : null,
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeTrackColor: _accent,
                    title: Text(
                      context.tr(
                        'Xuất bản ngay cho cộng đồng đọc',
                        'Publish immediately for readers',
                      ),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: context.textColor,
                      ),
                    ),
                    subtitle: Text(
                      _publishImmediately
                          ? context.tr(
                              'Hiển thị công khai trên mục Chuyên mục',
                              'Publicly visible in Articles section',
                            )
                          : context.tr(
                              'Lưu dưới dạng Bản nháp (DRAFT)',
                              'Save as Draft (DRAFT)',
                            ),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecColor,
                      ),
                    ),
                    value: _publishImmediately,
                    onChanged: (v) => setState(() => _publishImmediately = v),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isSubmitting ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline_rounded),
                      label: Text(
                        isEditing
                            ? context.tr('Lưu Cập Nhật', 'Save Changes')
                            : (_publishImmediately
                                ? context.tr('Xuất Bản Bài Viết', 'Publish Article')
                                : context.tr('Lưu Bản Nháp', 'Save Draft')),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
