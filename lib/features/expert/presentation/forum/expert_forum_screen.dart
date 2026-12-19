import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';

import '../../../../core/services/app_data_sync_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/image_utils.dart';
import '../../../../core/widgets/pagination_bar.dart';
import '../../../auth/services/auth_service.dart';
import '../../../community/models/blog_post.dart';
import '../../../community/models/community_post_api_models.dart';
import '../../../community/services/community_post_api_service.dart';
import '../../../community/widgets/community_comments_sheet.dart';
import '../../../community/widgets/community_post_detail_sheet.dart';
import '../../../community/widgets/community_post_form_sheet.dart';
import '../articles/expert_articles_screen.dart';

class ExpertForumScreen extends StatefulWidget {
  final int initialTab;
  const ExpertForumScreen({super.key, this.initialTab = 0});

  @override
  State<ExpertForumScreen> createState() => _ExpertForumScreenState();
}

class _ExpertForumScreenState extends State<ExpertForumScreen> {
  static const Color _accent = Color(0xFF7C5CFC);
  static const int _pageSize = 5;

  final CommunityPostApiService _apiService = CommunityPostApiService();
  final AppDataSyncService _syncService = AppDataSyncService();
  final Map<DataSyncTopic, int> _seenSyncRevisions = {};
  static const _syncTopics = [DataSyncTopic.community];

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  int _tabIndex = 0; // 0: Thảo luận chung, 1: Bài viết chuyên môn của tôi
  int _selectedFilterIndex = 0;
  String _searchQuery = '';

  final List<String> _filters = const [
    'Tất cả',
    'Chưa có phản hồi',
    'Kỹ thuật Film',
    'Phòng tối',
    'Thiết bị',
    'Bài Chuyên gia',
  ];

  List<BlogPost> _feedPosts = [];
  List<CommunityPostResponseDTO> _myPosts = [];

  bool _isLoadingFeed = true;
  bool _isLoadingMine = false;
  bool _feedError = false;
  bool _mineError = false;

  int _feedPage = 1;
  int _feedTotal = 0;
  int _minePage = 1;
  int _mineTotal = 0;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
    _syncService.markSynced(_syncTopics, _seenSyncRevisions);
    _syncService.addListener(_onDataSync);
    _loadFeed();
    _loadMyPosts();
  }

  @override
  void dispose() {
    _syncService.removeListener(_onDataSync);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onDataSync() {
    if (!mounted) return;
    if (_syncService.hasPendingChanges(_syncTopics, _seenSyncRevisions)) {
      _syncService.markSynced(_syncTopics, _seenSyncRevisions);
      _loadFeed(silent: true);
      _loadMyPosts(silent: true);
    }
  }

  bool get _isLocalFeedFilterActive =>
      _selectedFilterIndex != 0 || _searchQuery.isNotEmpty;

  Future<void> _loadFeed({int? page, bool silent = false}) async {
    if (!mounted) return;
    final targetPage = page ?? _feedPage;
    final useLargeBatch = _isLocalFeedFilterActive;
    if (!silent) {
      setState(() {
        _isLoadingFeed = true;
        _feedPage = targetPage;
      });
    }

    final res = await _apiService.getFeed(
      page: useLargeBatch ? 1 : targetPage,
      pageSize: useLargeBatch ? 50 : _pageSize,
    );
    if (!mounted) return;

    if (res != null) {
      setState(() {
        _feedError = false;
        _feedPosts = res.items.map((e) => e.toBlogPost()).toList();
        _feedTotal = res.totalCount > 0 ? res.totalCount : res.items.length;
        _isLoadingFeed = false;
      });
    } else if (!silent) {
      setState(() {
        _feedError = true;
        _isLoadingFeed = false;
      });
    }
  }

  Future<void> _loadMyPosts({int? page, bool silent = false}) async {
    if (!mounted) return;
    final targetPage = page ?? _minePage;
    final useLargeBatch = _searchQuery.isNotEmpty;
    if (!silent) {
      setState(() {
        _isLoadingMine = true;
        _minePage = targetPage;
      });
    }

    final res = await _apiService.getMyPosts(
      page: useLargeBatch ? 1 : targetPage,
      pageSize: useLargeBatch ? 50 : _pageSize,
    );
    if (!mounted) return;

    if (res != null) {
      setState(() {
        _mineError = false;
        _myPosts = res.items;
        _mineTotal = res.totalCount > 0 ? res.totalCount : res.items.length;
        _isLoadingMine = false;
      });
    } else if (!silent) {
      setState(() {
        _mineError = true;
        _isLoadingMine = false;
      });
    }
  }

  List<BlogPost> get _filteredFeedPosts {
    var list = _feedPosts;
    switch (_selectedFilterIndex) {
      case 1:
        list = list.where((p) => p.commentsCount == 0).toList();
        break;
      case 2:
        list = list
            .where((p) =>
                p.category.toLowerCase().contains('kỹ thuật') ||
                p.title.toLowerCase().contains('kỹ thuật') ||
                p.title.toLowerCase().contains('iso'))
            .toList();
        break;
      case 3:
        list = list
            .where((p) =>
                p.category.toLowerCase().contains('phòng tối') ||
                p.category.toLowerCase().contains('darkroom') ||
                p.category.toLowerCase().contains('tráng') ||
                p.title.toLowerCase().contains('tráng'))
            .toList();
        break;
      case 4:
        list = list
            .where((p) =>
                p.category.toLowerCase().contains('thiết bị') ||
                p.category.toLowerCase().contains('film') ||
                p.title.toLowerCase().contains('máy'))
            .toList();
        break;
      case 5:
        list = list
            .where((p) =>
                p.authorRole.toLowerCase().contains('chuyên gia') ||
                p.authorRole.toLowerCase().contains('expert'))
            .toList();
        break;
    }

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list
          .where((p) =>
              p.title.toLowerCase().contains(q) ||
              p.content.toLowerCase().contains(q) ||
              p.authorName.toLowerCase().contains(q) ||
              p.category.toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  List<CommunityPostResponseDTO> get _filteredMyPosts {
    if (_searchQuery.isEmpty) return _myPosts;
    final q = _searchQuery.toLowerCase();
    return _myPosts
        .where((p) =>
            p.title.toLowerCase().contains(q) ||
            p.content.toLowerCase().contains(q) ||
            (p.category ?? '').toLowerCase().contains(q))
        .toList();
  }

  Future<void> _openPostForm({CommunityPostResponseDTO? existing}) async {
    final isEditing = existing != null;
    final savedTitle = await showCommunityPostFormSheet(
      context: context,
      apiService: _apiService,
      existing: existing,
    );
    if (savedTitle != null && mounted) {
      await Future.wait([_loadFeed(), _loadMyPosts()]);
      if (!mounted) return;
      toastification.show(
        context: context,
        type: ToastificationType.success,
        style: ToastificationStyle.flatColored,
        title: Text(
          isEditing
              ? context.tr('Đã cập nhật bài viết!', 'Article updated!')
              : context.tr('Đã xuất bản bài chia sẻ!', 'Article published!'),
        ),
        description: Text(
          context.tr(
            'Bài viết "$savedTitle" đã hiển thị trên diễn đàn.',
            'Article "$savedTitle" is now live on the forum.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
    }
  }

  final Set<String> _likingPostIds = {};

  Future<void> _handleLike(BlogPost post) async {
    if (!post.isCommunityPost ||
        post.id.length < 32 ||
        _likingPostIds.contains(post.id)) {
      return;
    }
    _likingPostIds.add(post.id);
    final wasLiked = post.userReaction == 'like';
    setState(() {
      if (wasLiked) {
        post.userReaction = null;
        if (post.likes > 0) post.likes--;
      } else {
        post.userReaction = 'like';
        post.likes++;
      }
    });

    try {
      final ok = wasLiked
          ? await _apiService.unlikePost(post.id)
          : await _apiService.likePost(post.id);

      if (!ok && mounted) {
        setState(() {
          if (wasLiked) {
            post.userReaction = 'like';
            post.likes++;
          } else {
            post.userReaction = null;
            if (post.likes > 0) post.likes--;
          }
        });
      } else {
        _loadMyPosts(silent: true);
      }
    } finally {
      _likingPostIds.remove(post.id);
    }
  }

  void _openComments(BlogPost post) {
    showCommunityCommentsSheet(
      context: context,
      post: post,
      apiService: _apiService,
      onCommentsCountChanged: (count) {
        if (!mounted) return;
        setState(() => post.commentsCount = count);
      },
    );
  }

  Future<void> _openPostDetail({
    BlogPost? post,
    CommunityPostResponseDTO? myPost,
  }) async {
    CommunityPostResponseDTO? loaded = myPost;
    final targetId = myPost?.postId ?? post?.id ?? '';
    if (targetId.length >= 32) {
      BuildContext? dialogCtx;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          dialogCtx = ctx;
          return const PopScope(
            canPop: false,
            child: Center(
              child: CircularProgressIndicator(color: _accent),
            ),
          );
        },
      );
      try {
        loaded = await _apiService.getPostDetail(targetId);
      } finally {
        if (dialogCtx != null && dialogCtx!.mounted) {
          Navigator.of(dialogCtx!).pop();
        }
      }
      if (!mounted) return;
      if (loaded == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Không thể tải chi tiết bài viết.',
                'Could not load article details.',
              ),
            ),
          ),
        );
        return;
      }
    }
    if (!mounted) return;

    final userId = AuthService().currentUser?.userId;
    final isMine = loaded != null &&
        (_myPosts.any((p) => p.postId == loaded!.postId) ||
            (userId != null && userId.isNotEmpty && userId == loaded.userId));

    await showCommunityPostDetailSheet(
      context: context,
      post: post,
      loadedCommunityPost: loaded,
      isMyOwnCommPost: isMine,
      onOpenComments: _openComments,
      onEdit: (dto) => _openPostForm(existing: dto),
      onDelete: _confirmDeletePost,
    );
  }

  Future<void> _confirmDeletePost(CommunityPostResponseDTO post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          ctx.tr('Xóa bài viết chuyên môn?', 'Delete expert article?'),
        ),
        content: Text(
          ctx.tr(
            'Bạn có chắc muốn xóa bài viết "${post.title}" khỏi diễn đàn?',
            'Are you sure you want to remove "${post.title}" from the forum?',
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
            child: Text(ctx.tr('Xóa bài', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final ok = await _apiService.deletePost(post.postId);
    if (!mounted) return;
    if (ok) {
      await Future.wait([_loadFeed(), _loadMyPosts()]);
      if (!mounted) return;
      toastification.show(
        context: context,
        type: ToastificationType.success,
        style: ToastificationStyle.flatColored,
        title: Text(context.tr('Đã xóa bài viết', 'Article deleted')),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
    } else {
      toastification.show(
        context: context,
        type: ToastificationType.error,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr('Không thể xóa bài viết', 'Could not delete article'),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('Diễn đàn Chuyên gia', 'Expert Forum'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.textColor,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.tr(
                            'Chia sẻ bài viết chuyên sâu & hỗ trợ cộng đồng film',
                            'Share in-depth articles & support the film community',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.textSecColor,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: context.tr(
                      'Bài viết chuyên sâu (Articles)',
                      'Technical Articles',
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ExpertArticlesScreen(),
                        ),
                      );
                    },
                    style: IconButton.styleFrom(
                      foregroundColor: _accent,
                      side: BorderSide(color: _accent.withValues(alpha: 0.45)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.article_outlined, size: 19),
                  ),
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    onPressed: () => _openPostForm(),
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.edit_square, size: 18),
                    label: Text(
                      context.tr('Viết bài', 'Write'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _buildModeSelector(context),
            _buildSearchAndFilterBar(context),
            Expanded(
              child: _tabIndex == 0 ? _buildFeedList() : _buildMyPostsList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeSelector(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.borderColor),
        ),
        child: Row(
          children: [
            Expanded(
              child: _ModeTabButton(
                label: context.tr(
                  'Thảo luận cộng đồng',
                  'Community Discussions',
                ),
                selected: _tabIndex == 0,
                onTap: () => setState(() => _tabIndex = 0),
              ),
            ),
            Expanded(
              child: _ModeTabButton(
                label: context.tr(
                  'Bài chuyên môn ($_mineTotal)',
                  'My Articles ($_mineTotal)',
                ),
                selected: _tabIndex == 1,
                onTap: () {
                  setState(() => _tabIndex = 1);
                  _loadMyPosts();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndFilterBar(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
          child: Container(
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.borderColor),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                final wasLocal = _isLocalFeedFilterActive;
                final prevEmpty = _searchQuery.isEmpty;
                setState(() {
                  _searchQuery = val.trim();
                  _feedPage = 1;
                  _minePage = 1;
                });
                if (wasLocal != _isLocalFeedFilterActive) {
                  _loadFeed(page: 1);
                }
                if (prevEmpty != _searchQuery.isEmpty) {
                  _loadMyPosts(page: 1);
                }
              },
              textAlignVertical: TextAlignVertical.center,
              decoration: InputDecoration(
                filled: false,
                hintText: _tabIndex == 0
                    ? context.tr(
                        'Tìm chủ đề, câu hỏi kỹ thuật, tác giả...',
                        'Search topics, technical questions, authors...',
                      )
                    : context.tr(
                        'Tìm trong bài viết chuyên môn của bạn...',
                        'Search your expert articles...',
                      ),
                hintStyle: TextStyle(color: context.textSecColor, fontSize: 13),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: context.textSecColor,
                  size: 20,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          final wasLocal = _isLocalFeedFilterActive;
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                            _feedPage = 1;
                            _minePage = 1;
                          });
                          if (wasLocal != _isLocalFeedFilterActive) {
                            _loadFeed(page: 1);
                          }
                          _loadMyPosts(page: 1);
                        },
                      )
                    : null,
              ),
            ),
          ),
        ),
        if (_tabIndex == 0)
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              physics: const BouncingScrollPhysics(),
              itemCount: _filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final isSelected = _selectedFilterIndex == index;
                return ChoiceChip(
                  label: Text(
                    CommunityPostResponseDTO.localizeCategoryOf(
                      context,
                      _filters[index],
                    ),
                  ),
                  selected: isSelected,
                  showCheckmark: false,
                  selectedColor: _accent,
                  backgroundColor: context.cardColor,
                  side: BorderSide(
                    color: isSelected ? _accent : context.borderColor,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : context.textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) {
                    final wasLocal = _isLocalFeedFilterActive;
                    setState(() {
                      _selectedFilterIndex = index;
                      _feedPage = 1;
                    });
                    if (wasLocal != _isLocalFeedFilterActive) {
                      _loadFeed(page: 1);
                    }
                  },
                );
              },
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildFeedList() {
    if (_isLoadingFeed) {
      return const Center(child: CircularProgressIndicator(color: _accent));
    }
    if (_feedError) {
      return Center(
        child: TextButton.icon(
          onPressed: () => _loadFeed(),
          icon: const Icon(Icons.refresh_rounded, color: _accent),
          label: Text(
            context.tr(
              'Không thể tải diễn đàn. Nhấn để thử lại.',
              'Could not load forum. Tap to retry.',
            ),
            style: const TextStyle(color: _accent, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    final posts = _filteredFeedPosts;
    if (posts.isEmpty) {
      return RefreshIndicator(
        color: _accent,
        onRefresh: () => _loadFeed(page: 1),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(32, 64, 32, 140),
          children: [
            Icon(
              Icons.forum_outlined,
              size: 52,
              color: context.textSecColor.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 14),
            Text(
              context.tr(
                'Chưa có bài thảo luận phù hợp',
                'No matching discussions found',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: context.textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr(
                'Hãy là chuyên gia đầu tiên mở chủ đề chia sẻ kiến thức nhiếp ảnh film.',
                'Be the first expert to start a film photography discussion.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: context.textSecColor, fontSize: 13),
            ),
          ],
        ),
      );
    }

    final isLocalPaged = _isLocalFeedFilterActive;
    final totalItems = isLocalPaged
        ? posts.length
        : (_feedTotal > posts.length ? _feedTotal : posts.length);
    final totalPages = (totalItems / _pageSize).ceil().clamp(1, 9999);
    final safePage = _feedPage.clamp(1, totalPages);
    final displayed = isLocalPaged
        ? posts.skip((safePage - 1) * _pageSize).take(_pageSize).toList()
        : posts;

    return RefreshIndicator(
      color: _accent,
      onRefresh: () => _loadFeed(page: safePage),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 140),
        itemCount: displayed.length + 1,
        itemBuilder: (context, index) {
          if (index == displayed.length) {
            return PaginationBar(
              currentPage: safePage,
              totalPages: totalPages,
              totalItems: totalItems,
              pageSize: _pageSize,
              itemLabel: context.tr('bài thảo luận', 'discussions'),
              onPageChanged: (newPage) {
                if (_scrollController.hasClients) {
                  _scrollController.animateTo(
                    0,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                  );
                }
                if (isLocalPaged) {
                  setState(() => _feedPage = newPage);
                } else {
                  _loadFeed(page: newPage);
                }
              },
            );
          }
          final post = displayed[index];
          return _ExpertForumPostCard(
            post: post,
            onTap: () => _openPostDetail(post: post),
            onLikeTap: () => _handleLike(post),
            onCommentTap: () => _openComments(post),
          );
        },
      ),
    );
  }

  Widget _buildMyPostsList() {
    if (_isLoadingMine) {
      return const Center(child: CircularProgressIndicator(color: _accent));
    }
    if (_mineError) {
      return Center(
        child: TextButton.icon(
          onPressed: () => _loadMyPosts(),
          icon: const Icon(Icons.refresh_rounded, color: _accent),
          label: Text(
            context.tr(
              'Không thể tải bài viết của bạn. Nhấn để thử lại.',
              'Could not load your articles. Tap to retry.',
            ),
            style: const TextStyle(color: _accent, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    final items = _filteredMyPosts;
    if (items.isEmpty) {
      return RefreshIndicator(
        color: _accent,
        onRefresh: () => _loadMyPosts(page: 1),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(32, 56, 32, 140),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _accent.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.menu_book_rounded,
                size: 42,
                color: _accent,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              context.tr(
                'Chưa có bài viết chuyên môn nào',
                'No expert articles yet',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: context.textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Xuất bản hướng dẫn chụp film, công thức tráng phòng tối hoặc đánh giá thiết bị cho cộng đồng.',
                'Publish film photography guides, darkroom recipes, or gear reviews for the community.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: context.textSecColor,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => _openPostForm(),
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: Text(
                context.tr('Tạo Bài Viết Chuyên Gia', 'Create Expert Article'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }

    final isLocalPaged = _searchQuery.isNotEmpty;
    final totalItems = isLocalPaged
        ? items.length
        : (_mineTotal > items.length ? _mineTotal : items.length);
    final totalPages = (totalItems / _pageSize).ceil().clamp(1, 9999);
    final safePage = _minePage.clamp(1, totalPages);
    final displayed = isLocalPaged
        ? items.skip((safePage - 1) * _pageSize).take(_pageSize).toList()
        : items;

    return RefreshIndicator(
      color: _accent,
      onRefresh: () => _loadMyPosts(page: safePage),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 140),
        itemCount: displayed.length + 1,
        itemBuilder: (context, index) {
          if (index == displayed.length) {
            return PaginationBar(
              currentPage: safePage,
              totalPages: totalPages,
              totalItems: totalItems,
              pageSize: _pageSize,
              itemLabel: context.tr('bài viết', 'articles'),
              onPageChanged: (newPage) {
                if (isLocalPaged) {
                  setState(() => _minePage = newPage);
                } else {
                  _loadMyPosts(page: newPage);
                }
              },
            );
          }
          final dto = displayed[index];
          return _ExpertMyArticleCard(
            post: dto,
            onTap: () => _openPostDetail(myPost: dto),
            onCommentTap: () => _openComments(dto.toBlogPost()),
            onEditTap: () => _openPostForm(existing: dto),
            onDeleteTap: () => _confirmDeletePost(dto),
          );
        },
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF7C5CFC) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : context.textSecColor,
          ),
        ),
      ),
    );
  }
}

class _ExpertForumPostCard extends StatelessWidget {
  static const Color _accent = Color(0xFF7C5CFC);

  final BlogPost post;
  final VoidCallback onTap;
  final VoidCallback onLikeTap;
  final VoidCallback onCommentTap;

  const _ExpertForumPostCard({
    required this.post,
    required this.onTap,
    required this.onLikeTap,
    required this.onCommentTap,
  });

  @override
  Widget build(BuildContext context) {
    final isExpertAuthor =
        post.authorRole.toLowerCase().contains('chuyên gia') ||
            post.authorRole.toUpperCase().contains('EXPERT');
    final isLiked = post.userReaction == 'like';
    final avatarProvider =
        SafeNetworkImage.resolveAvatarProvider(post.authorAvatar);
    final initial = post.authorName.trim().isNotEmpty
        ? post.authorName.trim()[0].toUpperCase()
        : 'F';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isExpertAuthor
              ? _accent.withValues(alpha: 0.32)
              : context.borderColor,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: _accent.withValues(alpha: 0.14),
                    backgroundImage: avatarProvider,
                    child: avatarProvider == null
                        ? Text(
                            initial,
                            style: const TextStyle(
                              color: _accent,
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
                                post.authorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: context.textColor,
                                ),
                              ),
                            ),
                            if (isExpertAuthor) ...[
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.verified_rounded,
                                size: 15,
                                color: _accent,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${isExpertAuthor ? context.tr('Chuyên gia', 'Expert') : context.tr('Photographer', 'Photographer')} • ${post.timeAgo}',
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
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        CommunityPostResponseDTO.localizeCategoryOf(
                          context,
                          post.category,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _accent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                post.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.textColor,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                post.content,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  color: context.textSecColor,
                  height: 1.45,
                ),
              ),
              if (post.imageUrl != null && post.imageUrl!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                SafeNetworkImage(
                  url: post.imageUrl!,
                  width: double.infinity,
                  height: 175,
                  borderRadius: BorderRadius.circular(14),
                ),
              ],
              const SizedBox(height: 12),
              Divider(height: 1, color: context.borderColor),
              const SizedBox(height: 10),
              Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onLikeTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isLiked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 18,
                            color: isLiked
                                ? Colors.redAccent
                                : context.textSecColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${post.likes}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isLiked
                                  ? Colors.redAccent
                                  : context.textSecColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: onCommentTap,
                        style: TextButton.styleFrom(
                          foregroundColor: _accent,
                          backgroundColor: _accent.withValues(alpha: 0.1),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.forum_outlined, size: 16),
                        label: Text(
                          post.commentsCount == 0
                              ? context.tr('Phản hồi đầu tiên', 'First reply')
                              : context.tr(
                                  'Thảo luận (${post.commentsCount})',
                                  'Discuss (${post.commentsCount})',
                                ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExpertMyArticleCard extends StatelessWidget {
  static const Color _accent = Color(0xFF7C5CFC);

  final CommunityPostResponseDTO post;
  final VoidCallback onTap;
  final VoidCallback onCommentTap;
  final VoidCallback onEditTap;
  final VoidCallback onDeleteTap;

  const _ExpertMyArticleCard({
    required this.post,
    required this.onTap,
    required this.onCommentTap,
    required this.onEditTap,
    required this.onDeleteTap,
  });

  @override
  Widget build(BuildContext context) {
    final coverUrl =
        post.images.isNotEmpty ? post.images.first.imageUrl : null;
    final timeStr = CommunityPostResponseDTO.formatTimeAgo(
      post.updatedAt ?? post.createdAt,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        (post.category != null && post.category!.isNotEmpty)
                            ? CommunityPostResponseDTO.localizeCategoryOf(
                                context,
                                post.category!,
                              )
                            : context.tr(
                                'Chia sẻ Chuyên gia',
                                'Expert Insights',
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _accent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      timeStr,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.textSecColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                post.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                post.content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: context.textSecColor,
                  height: 1.4,
                ),
              ),
              if (coverUrl != null && coverUrl.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                SafeNetworkImage(
                  url: coverUrl,
                  width: double.infinity,
                  height: 150,
                  borderRadius: BorderRadius.circular(12),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.favorite_border_rounded,
                        size: 16,
                        color: context.textSecColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${post.likeCount}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.textSecColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 12),
                      InkWell(
                        onTap: onCommentTap,
                        borderRadius: BorderRadius.circular(8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 16,
                              color: context.textSecColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${post.commentCount}',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: context.textSecColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: context.tr(
                          'Chỉnh sửa bài viết',
                          'Edit article',
                        ),
                        onPressed: onEditTap,
                        icon: const Icon(
                          Icons.edit_outlined,
                          size: 19,
                          color: _accent,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: context.tr('Xóa bài viết', 'Delete article'),
                        onPressed: onDeleteTap,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 19,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
