import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:toastification/toastification.dart';
import '../../../core/services/app_data_sync_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/timezone_utils.dart';
import '../../../core/widgets/pagination_bar.dart';
import '../../auth/services/auth_service.dart';
import '../../home/presentation/expert_navigation_screen.dart';
import '../../workshop/models/article_api_models.dart';
import '../../workshop/services/article_api_service.dart';
import '../widgets/article_detail_sheet.dart';
import 'expert_articles_screen.dart';
import '../models/blog_post.dart';
import '../models/community_post_api_models.dart';
import '../services/community_post_api_service.dart';
import '../widgets/community_comments_sheet.dart';
import '../widgets/community_filter_header.dart';
import '../widgets/community_post_card.dart';
import '../widgets/community_post_detail_sheet.dart';
import '../widgets/community_post_form_sheet.dart';
import '../widgets/community_share_sheet.dart';

class CommunityScreen extends StatefulWidget {
  final int initialViewMode;
  const CommunityScreen({super.key, this.initialViewMode = 0});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  static const int _pageSize = 5;

  final CommunityPostApiService _communityPostApiService =
      CommunityPostApiService();
  final ArticleApiService _articleApiService = ArticleApiService();

  List<BlogPost> _posts = [];
  List<CommunityPostResponseDTO> _myCommunityPosts = [];
  List<ArticleResponseDTO> _publishedArticles = [];

  bool _isLoadingFeed = true;
  bool _isLoadingMyPosts = false;
  bool _isLoadingArticles = false;
  bool _myPostsError = false;
  bool _feedError = false;
  bool _articlesError = false;

  int _feedPage = 1;
  int _feedTotalCount = 0;
  int _myPostsPage = 1;
  int _myPostsTotalCount = 0;

  /// Chế độ hiển thị:
  /// 0 = Diễn đàn Chung (GET /api/community/posts)
  /// 1 = Bài đăng Cộng đồng của tôi (GET/POST/PUT/DELETE /api/community/posts/mine)
  int _viewMode = 0;

  int _selectedFilterIndex = 0;
  final List<String> _filters = [
    'Tất cả',
    'Chuyên gia',
    'Kỹ thuật Film',
    'Phòng tối',
    'Thiết bị',
  ];

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _showFab = false;
  String _searchQuery = '';
  final Set<String> _likingPostIds = {};

  final AppDataSyncService _syncService = AppDataSyncService();
  final Map<DataSyncTopic, int> _seenSyncRevisions = {};
  static const _syncTopics = [DataSyncTopic.community, DataSyncTopic.articles];

  @override
  void initState() {
    super.initState();
    _viewMode = widget.initialViewMode;
    _scrollController.addListener(() {
      if (_scrollController.offset > 300 && !_showFab) {
        setState(() => _showFab = true);
      } else if (_scrollController.offset <= 300 && _showFab) {
        setState(() => _showFab = false);
      }
    });
    _syncService.markSynced(_syncTopics, _seenSyncRevisions);
    _syncService.addListener(_onDataSyncChanged);
    _loadCommunityFeed();
    _loadMyCommunityPosts();
  }

  @override
  void dispose() {
    _syncService.removeListener(_onDataSyncChanged);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onDataSyncChanged() {
    if (!mounted) return;
    if (_syncService.hasPendingChanges(_syncTopics, _seenSyncRevisions)) {
      _syncService.markSynced(_syncTopics, _seenSyncRevisions);
      _loadCommunityFeed(silent: true);
      _loadMyCommunityPosts(silent: true);
      if (_viewMode == 2) {
        _loadPublishedArticles(silent: true);
      }
    }
  }

  Future<void> _loadPublishedArticles({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) {
      setState(() {
        _isLoadingArticles = true;
        _articlesError = false;
      });
    }
    final res = await _articleApiService.getPublishedArticles(
      keyword: _searchQuery.isEmpty ? null : _searchQuery,
      page: 1,
      pageSize: 50,
    );
    if (!mounted) return;
    if (res != null) {
      setState(() {
        _articlesError = false;
        _publishedArticles = res.items;
        _isLoadingArticles = false;
      });
    } else if (!silent) {
      setState(() {
        _articlesError = true;
        _isLoadingArticles = false;
      });
    }
  }

  String _postsSignature(List<BlogPost> list) => list
      .map((p) =>
          '${p.id}|${p.title}|${p.content.hashCode}|${p.images.join(",")}|${p.likes}|${p.userReaction}|${p.commentsCount}|${p.status}')
      .join(';');

  bool get _isLocalFeedFilterActive =>
      _selectedFilterIndex != 0 || _searchQuery.isNotEmpty;

  /// Gọi GET /api/community/posts cho Diễn đàn chung (hỗ trợ phân trang server-side).
  Future<void> _loadCommunityFeed({
    String? category,
    int? page,
    bool silent = false,
  }) async {
    if (!mounted) return;
    final targetPage = page ?? _feedPage;
    final useLargeBatch = _isLocalFeedFilterActive;
    if (!silent) {
      setState(() {
        _isLoadingFeed = true;
        _feedPage = targetPage;
      });
    }

    try {
      final result = await _communityPostApiService.getFeed(
        category: category,
        page: useLargeBatch ? 1 : targetPage,
        pageSize: useLargeBatch ? 50 : _pageSize,
      );
      if (!mounted) return;
      if (result != null) {
        final mapped = result.items.map((dto) => dto.toBlogPost()).toList();
        final nextTotal =
            result.totalCount > 0 ? result.totalCount : result.items.length;
        final changed = !silent ||
            nextTotal != _feedTotalCount ||
            _postsSignature(mapped) != _postsSignature(_posts);
        if (changed) {
          setState(() {
            _feedError = false;
            _posts = mapped;
            _feedTotalCount = nextTotal;
            _isLoadingFeed = false;
          });
        }
      } else if (!silent) {
        setState(() {
          _feedError = true;
          _isLoadingFeed = false;
        });
      }
    } catch (e) {
      debugPrint('Không thể tải bài đăng cộng đồng: $e');
      if (!mounted || silent) return;
      setState(() {
        _feedError = true;
        _isLoadingFeed = false;
      });
    }
  }

  /// Gọi GET /api/community/posts/mine cho cả PHOTOGRAPHER và EXPERT (hỗ trợ phân trang server-side).
  Future<void> _loadMyCommunityPosts({int? page, bool silent = false}) async {
    if (!mounted) return;
    final targetPage = page ?? _myPostsPage;
    final useLargeBatch = _searchQuery.isNotEmpty;
    if (!silent) {
      setState(() {
        _isLoadingMyPosts = true;
        _myPostsPage = targetPage;
      });
    }

    try {
      final result = await _communityPostApiService.getMyPosts(
        page: useLargeBatch ? 1 : targetPage,
        pageSize: useLargeBatch ? 50 : _pageSize,
      );
      if (!mounted) return;
      if (result != null) {
        final nextTotal =
            result.totalCount > 0 ? result.totalCount : result.items.length;
        final prevSig = _myCommunityPosts
            .map((p) => '${p.postId}|${p.title}|${p.likeCount}|${p.commentCount}')
            .join(';');
        final nextSig = result.items
            .map((p) => '${p.postId}|${p.title}|${p.likeCount}|${p.commentCount}')
            .join(';');
        if (!silent || nextTotal != _myPostsTotalCount || nextSig != prevSig) {
          setState(() {
            _myPostsError = false;
            _myCommunityPosts = result.items;
            _myPostsTotalCount = nextTotal;
            _isLoadingMyPosts = false;
          });
        }
      } else if (!silent) {
        setState(() {
          _myPostsError = true;
          _isLoadingMyPosts = false;
        });
      }
    } catch (e) {
      debugPrint('Không thể tải bài đăng của bạn: $e');
      if (!mounted || silent) return;
      setState(() {
        _myPostsError = true;
        _isLoadingMyPosts = false;
      });
    }
  }

  List<BlogPost> get _filteredPosts {
    List<BlogPost> list = _posts;

    if (_selectedFilterIndex == 1) {
      list = list
          .where((p) =>
              p.authorRole.toLowerCase().contains('chuyên gia') ||
              p.authorRole.toLowerCase().contains('expert'))
          .toList();
    } else if (_selectedFilterIndex == 2) {
      list = list
          .where((p) =>
              p.category.toLowerCase().contains('kỹ thuật') ||
              p.title.toLowerCase().contains('kỹ thuật') ||
              p.title.toLowerCase().contains('iso'))
          .toList();
    } else if (_selectedFilterIndex == 3) {
      list = list
          .where((p) =>
              p.category.toLowerCase().contains('darkroom') ||
              p.category.toLowerCase().contains('phòng tối') ||
              p.category.toLowerCase().contains('tráng') ||
              p.title.toLowerCase().contains('phòng tối') ||
              p.title.toLowerCase().contains('tráng'))
          .toList();
    } else if (_selectedFilterIndex == 4) {
      list = list
          .where((p) =>
              p.category.toLowerCase().contains('thiết bị') ||
              p.category.toLowerCase().contains('camera') ||
              p.title.toLowerCase().contains('film') ||
              p.title.toLowerCase().contains('kodak'))
          .toList();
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

  List<CommunityPostResponseDTO> get _filteredMyCommunityPosts {
    if (_searchQuery.isEmpty) return _myCommunityPosts;
    final q = _searchQuery.toLowerCase();
    return _myCommunityPosts
        .where((p) =>
            p.title.toLowerCase().contains(q) ||
            p.content.toLowerCase().contains(q) ||
            (p.category ?? '').toLowerCase().contains(q))
        .toList();
  }

  /// PUT /api/community/posts/{postId}/like & DELETE /api/community/posts/{postId}/like
  Future<void> _handleLike(BlogPost post) async {
    if (_likingPostIds.contains(post.id)) return;
    _likingPostIds.add(post.id);

    final bool wasLiked = post.userReaction == 'like';
    setState(() {
      if (wasLiked) {
        post.userReaction = null;
        if (post.likes > 0) post.likes--;
      } else {
        if (post.userReaction == 'dislike') {
          if (post.dislikes > 0) post.dislikes--;
        }
        post.userReaction = 'like';
        post.likes++;
      }
    });

    try {
      if (post.isCommunityPost && post.id.length >= 32) {
        final bool ok = wasLiked
            ? await _communityPostApiService.unlikePost(post.id)
            : await _communityPostApiService.likePost(post.id);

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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.tr(
                  'Không thể cập nhật lượt thích.',
                  'Could not update like.',
                ),
              ),
            ),
          );
        } else {
          _loadMyCommunityPosts(silent: true);
        }
      }
    } finally {
      _likingPostIds.remove(post.id);
    }
  }

  bool _isMyCommunityPost(String postId, String? authorUserId) {
    if (_myCommunityPosts.any((p) => p.postId == postId)) return true;
    final userId = AuthService().currentUser?.userId;
    return userId != null && userId.isNotEmpty && userId == authorUserId;
  }

  Future<void> _showPostDetailModal({
    BlogPost? post,
    CommunityPostResponseDTO? communityPost,
  }) async {
    CommunityPostResponseDTO? loadedCommunityPost = communityPost;
    final String targetId = communityPost?.postId ?? post?.id ?? '';

    if (targetId.length >= 32) {
      BuildContext? dialogCtx;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          dialogCtx = ctx;
          return PopScope(
            canPop: false,
            child: Center(
              child: CircularProgressIndicator(color: ctx.accentColor),
            ),
          );
        },
      );

      try {
        loadedCommunityPost =
            await _communityPostApiService.getPostDetail(targetId);
      } finally {
        if (dialogCtx != null && dialogCtx!.mounted) {
          Navigator.of(dialogCtx!).pop();
        }
      }

      if (!mounted) return;
      if (loadedCommunityPost == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Không thể tải chi tiết bài đăng.',
                'Could not load post details.',
              ),
            ),
          ),
        );
        return;
      }
    }

    if (!mounted) return;

    final bool isMyOwnCommPost = loadedCommunityPost != null &&
        _isMyCommunityPost(
          loadedCommunityPost.postId,
          loadedCommunityPost.userId,
        );

    await showCommunityPostDetailSheet(
      context: context,
      post: post,
      loadedCommunityPost: loadedCommunityPost,
      isMyOwnCommPost: isMyOwnCommPost,
      onOpenComments: _showCommentsModal,
      onEdit: (dto) => _showCommunityPostFormModal(existing: dto),
      onDelete: _handleDeleteCommunityPost,
    );
  }

  Future<void> _showCommunityPostFormModal({
    CommunityPostResponseDTO? existing,
  }) async {
    final isEditing = existing != null;
    final savedTitle = await showCommunityPostFormSheet(
      context: context,
      apiService: _communityPostApiService,
      existing: existing,
    );

    if (savedTitle != null && mounted) {
      await Future.wait([
        _loadCommunityFeed(),
        _loadMyCommunityPosts(),
      ]);
      if (!mounted) return;
      toastification.show(
        context: context,
        type: ToastificationType.success,
        style: ToastificationStyle.flatColored,
        title: Text(
          isEditing
              ? context.tr('Đã cập nhật bài đăng!', 'Post updated!')
              : context.tr(
                  'Đăng bài cộng đồng thành công!',
                  'Community post published!',
                ),
        ),
        description: Text(
          context.tr(
            'Bài đăng "$savedTitle" đã được đồng bộ lên Diễn đàn Cộng đồng.',
            'Post "$savedTitle" has been synced to the Community Forum.',
          ),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 4),
        showProgressBar: false,
      );
    }
  }

  /// DELETE /api/community/posts/{postId}
  Future<void> _handleDeleteCommunityPost(
    CommunityPostResponseDTO post,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          ctx.tr('Xóa bài đăng cộng đồng?', 'Delete community post?'),
        ),
        content: Text(
          ctx.tr(
            'Bạn có chắc chắn muốn xóa bài đăng "${post.title}" không?',
            'Are you sure you want to delete the post "${post.title}"?',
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

    if (confirmed != true || !mounted) return;

    final ok = await _communityPostApiService.deletePost(post.postId);
    if (!mounted) return;

    if (ok) {
      await Future.wait([
        _loadMyCommunityPosts(),
        _loadCommunityFeed(),
      ]);
      if (!mounted) return;
      toastification.show(
        context: context,
        type: ToastificationType.success,
        style: ToastificationStyle.flatColored,
        title: Text(
          context.tr('Đã xóa bài đăng cộng đồng', 'Community post deleted'),
        ),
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
          context.tr('Xóa bài đăng thất bại', 'Failed to delete post'),
        ),
        alignment: Alignment.topCenter,
        autoCloseDuration: const Duration(seconds: 3),
        showProgressBar: false,
      );
    }
  }

  void _showCommentsModal(BlogPost post) {
    showCommunityCommentsSheet(
      context: context,
      post: post,
      apiService: _communityPostApiService,
      onCommentsCountChanged: (count) {
        if (!mounted) return;
        setState(() {
          post.commentsCount = count;
        });
      },
    );
  }

  void _showShareModal(BlogPost post) {
    showCommunityShareSheet(
      context: context,
      onCopyLink: () {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Đã sao chép liên kết bài viết vào khay nhớ tạm!',
                'Post link copied to clipboard!',
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(
          _viewMode == 2
              ? context.tr('Chuyên Mục Chuyên Gia', 'Expert Articles')
              : _viewMode == 1
                  ? context.tr('Bài Đăng Cộng Đồng Của Tôi', 'My Community Posts')
                  : context.tr('Diễn Đàn Cộng Đồng Film', 'Film Community Forum'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.post_add_rounded,
              color: context.accentColor,
              size: 26,
            ),
            tooltip: context.tr(
              'Đăng bài chia sẻ cộng đồng',
              'Create community post',
            ),
            onPressed: () => _showCommunityPostFormModal(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            CommunityViewModeToggle(
              viewMode: _viewMode,
              myPostsCount: _myPostsTotalCount > 0
                  ? _myPostsTotalCount
                  : _myCommunityPosts.length,
              onModeChanged: (mode) {
                setState(() {
                  _viewMode = mode;
                  if (mode != 0) _showFab = false;
                });
                if (mode == 1) {
                  _loadMyCommunityPosts();
                } else if (mode == 2) {
                  _loadPublishedArticles();
                }
              },
            ),
            CommunitySearchAndFilters(
              searchController: _searchController,
              searchQuery: _searchQuery,
              viewMode: _viewMode,
              filters: _filters,
              selectedFilterIndex: _selectedFilterIndex,
              onSearchChanged: (val) {
                final wasLocal = _isLocalFeedFilterActive;
                final prevSearch = _searchQuery;
                setState(() {
                  _searchQuery = val.trim();
                  _feedPage = 1;
                  _myPostsPage = 1;
                });
                if (wasLocal != _isLocalFeedFilterActive) {
                  _loadCommunityFeed(page: 1);
                }
                if (prevSearch.isEmpty != _searchQuery.isEmpty) {
                  _loadMyCommunityPosts(page: 1);
                }
                if (_viewMode == 2) {
                  _loadPublishedArticles();
                }
              },
              onClearSearch: () {
                final wasLocal = _isLocalFeedFilterActive;
                _searchController.clear();
                setState(() {
                  _searchQuery = '';
                  _feedPage = 1;
                  _myPostsPage = 1;
                });
                if (wasLocal != _isLocalFeedFilterActive) {
                  _loadCommunityFeed(page: 1);
                }
                _loadMyCommunityPosts(page: 1);
                if (_viewMode == 2) {
                  _loadPublishedArticles();
                }
              },
              onFilterSelected: (index) {
                final wasLocal = _isLocalFeedFilterActive;
                setState(() {
                  _selectedFilterIndex = index;
                  _feedPage = 1;
                });
                if (wasLocal != _isLocalFeedFilterActive) {
                  _loadCommunityFeed(page: 1);
                }
              },
            ),
            Expanded(
              child: _viewMode == 2
                  ? _buildPublishedArticlesView()
                  : _viewMode == 1
                      ? _buildMyCommunityPostsView()
                      : _buildCommunityFeedView(),
            ),
          ],
        ),
      ),
      floatingActionButton: (_showFab && _viewMode == 0)
          ? Padding(
              padding: EdgeInsets.only(
                bottom: math.max(
                      MediaQuery.paddingOf(context).bottom,
                      MediaQuery.viewPaddingOf(context).bottom,
                    ) +
                    12,
              ),
              child: FloatingActionButton(
                onPressed: () {
                  if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      0,
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeOut,
                    );
                  }
                },
                backgroundColor: context.accentColor,
                shape: const CircleBorder(),
                child:
                    const Icon(Icons.arrow_upward_rounded, color: Colors.white),
              ),
            )
          : null,
    );
  }

  Widget _buildCommunityFeedView() {
    if (_isLoadingFeed) {
      return Center(
        child: CircularProgressIndicator(color: context.accentColor),
      );
    }

    if (_feedError) {
      return Center(
        child: TextButton(
          onPressed: _loadCommunityFeed,
          child: Text(
            context.tr(
              'Không thể tải bài đăng. Nhấn để thử lại.',
              'Could not load posts. Tap to retry.',
            ),
          ),
        ),
      );
    }

    final posts = _filteredPosts;
    if (posts.isEmpty) {
      return RefreshIndicator(
        color: context.accentColor,
        onRefresh: _loadCommunityFeed,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 100),
            const Icon(
              Icons.search_off_rounded,
              size: 56,
              color: AppColors.textHint,
            ),
            const SizedBox(height: 16),
            Text(
              context.tr(
                'Không tìm thấy bài viết phù hợp',
                'No matching posts found',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: context.textSecColor,
              ),
            ),
          ],
        ),
      );
    }

    final bool isLocalPaged = _isLocalFeedFilterActive;
    final int totalItems = isLocalPaged
        ? posts.length
        : (_feedTotalCount > posts.length ? _feedTotalCount : posts.length);
    final int totalPages = (totalItems / _pageSize).ceil().clamp(1, 9999);
    final int safePage = _feedPage.clamp(1, totalPages);
    final List<BlogPost> displayedPosts = isLocalPaged
        ? posts.skip((safePage - 1) * _pageSize).take(_pageSize).toList()
        : posts;

    return RefreshIndicator(
      color: context.accentColor,
      onRefresh: () => _loadCommunityFeed(page: safePage),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          24 + (_showFab ? 72 : 0),
        ),
        itemCount: displayedPosts.length + 1,
        itemBuilder: (context, index) {
          if (index == displayedPosts.length) {
            return PaginationBar(
              currentPage: safePage,
              totalPages: totalPages,
              totalItems: totalItems,
              pageSize: _pageSize,
              itemLabel: context.tr('bài viết', 'posts'),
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
                  _loadCommunityFeed(page: newPage);
                }
              },
            );
          }
          final post = displayedPosts[index];
          return CommunityPostCard(
            post: post,
            onOpenDetail: () => _showPostDetailModal(post: post),
            onLikeTap: () => _handleLike(post),
            onCommentsTap: () => _showCommentsModal(post),
            onShareTap: () => _showShareModal(post),
          );
        },
      ),
    );
  }

  /// Giao diện quản lý Bài đăng Cộng đồng của chính mình (GET /api/community/posts/mine)
  Widget _buildMyCommunityPostsView() {
    if (_isLoadingMyPosts) {
      return Center(
        child: CircularProgressIndicator(color: context.accentColor),
      );
    }
    if (_myPostsError) {
      return Center(
        child: TextButton(
          onPressed: _loadMyCommunityPosts,
          child: Text(
            context.tr(
              'Không thể tải bài đăng của bạn. Nhấn để thử lại.',
              'Could not load your posts. Tap to retry.',
            ),
          ),
        ),
      );
    }

    final items = _filteredMyCommunityPosts;
    if (items.isEmpty) {
      return RefreshIndicator(
        color: context.accentColor,
        onRefresh: _loadMyCommunityPosts,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 50),
            const Icon(
              Icons.forum_outlined,
              size: 64,
              color: AppColors.textHint,
            ),
            const SizedBox(height: 16),
            Text(
              context.tr(
                'Bạn chưa có bài đăng cộng đồng nào',
                'You have no community posts yet',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: context.textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Chia sẻ kinh nghiệm chụp film, góc ảnh đẹp hoặc đặt câu hỏi cùng cộng đồng Photographer & Chuyên gia.',
                'Share film photography tips, favorite shots, or ask questions with fellow Photographers & Experts.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: context.textSecColor,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _showCommunityPostFormModal(),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.accentColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add),
              label: Text(
                context.tr('Đăng Bài Cộng Đồng Mới', 'Create New Community Post'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }

    final bool isLocalPaged = _searchQuery.isNotEmpty;
    final int totalItems = isLocalPaged
        ? items.length
        : (_myPostsTotalCount > items.length ? _myPostsTotalCount : items.length);
    final int totalPages = (totalItems / _pageSize).ceil().clamp(1, 9999);
    final int safePage = _myPostsPage.clamp(1, totalPages);
    final List<CommunityPostResponseDTO> displayedItems = isLocalPaged
        ? items.skip((safePage - 1) * _pageSize).take(_pageSize).toList()
        : items;

    return RefreshIndicator(
      color: context.accentColor,
      onRefresh: () => _loadMyCommunityPosts(page: safePage),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          24 + (_showFab ? 72 : 0),
        ),
        itemCount: displayedItems.length + 1,
        itemBuilder: (context, index) {
          if (index == displayedItems.length) {
            return PaginationBar(
              currentPage: safePage,
              totalPages: totalPages,
              totalItems: totalItems,
              pageSize: _pageSize,
              itemLabel: context.tr('bài viết', 'posts'),
              onPageChanged: (newPage) {
                if (isLocalPaged) {
                  setState(() => _myPostsPage = newPage);
                } else {
                  _loadMyCommunityPosts(page: newPage);
                }
              },
            );
          }
          final postDto = displayedItems[index];
          final blogPost = postDto.toBlogPost();

          return CommunityMyPostCard(
            post: postDto,
            onOpenDetail: () => _showPostDetailModal(communityPost: postDto),
            onOpenComments: () => _showCommentsModal(blogPost),
            onEdit: () => _showCommunityPostFormModal(existing: postDto),
            onDelete: () => _handleDeleteCommunityPost(postDto),
          );
        },
      ),
    );
  }

  bool get _isCurrentUserExpert =>
      (AuthService().currentUser?.role ?? '').trim().toUpperCase().contains(
            'EXPERT',
          );

  void _openExpertArticlesManager() {
    if (ExpertNavigationScreen.trySwitchTab(
      context,
      ExpertNavigationScreen.articlesTabIndex,
    )) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ExpertArticlesScreen()),
    ).then((_) {
      if (mounted) _loadPublishedArticles();
    });
  }

  Widget _buildExpertArticlesManagerBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.expertPrimary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.expertPrimary.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.expertPrimary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.edit_note_rounded,
              color: AppColors.expertPrimary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Quản lý Bài viết Chuyên sâu của bạn',
                    'Manage Your Technical Articles',
                  ),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: context.textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.tr(
                    'Viết bài mới, chỉnh sửa bản nháp hoặc đổi trạng thái xuất bản',
                    'Write new guides, edit drafts, or update publish status',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: _openExpertArticlesManager,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expertPrimary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 36),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              context.tr('Quản lý', 'Manage'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPublishedArticlesView() {
    final isExpert = _isCurrentUserExpert;
    final currentUserId = AuthService().currentUser?.userId ?? '';

    if (_isLoadingArticles) {
      return Center(
        child: CircularProgressIndicator(color: context.accentColor),
      );
    }
    if (_articlesError) {
      return Center(
        child: TextButton(
          onPressed: _loadPublishedArticles,
          child: Text(
            context.tr(
              'Không thể tải chuyên mục bài viết. Nhấn để thử lại.',
              'Could not load articles. Tap to retry.',
            ),
          ),
        ),
      );
    }
    if (_publishedArticles.isEmpty) {
      return RefreshIndicator(
        color: context.accentColor,
        onRefresh: _loadPublishedArticles,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
          children: [
            if (isExpert) _buildExpertArticlesManagerBanner(),
            const SizedBox(height: 50),
            const Icon(
              Icons.menu_book_outlined,
              size: 60,
              color: AppColors.textHint,
            ),
            const SizedBox(height: 16),
            Text(
              context.tr(
                'Chưa có bài viết chuyên mục nào',
                'No expert articles published yet',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: context.textColor,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: context.accentColor,
      onRefresh: _loadPublishedArticles,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        itemCount: _publishedArticles.length + (isExpert ? 1 : 0),
        itemBuilder: (context, index) {
          if (isExpert && index == 0) {
            return _buildExpertArticlesManagerBanner();
          }
          final article = _publishedArticles[index - (isExpert ? 1 : 0)];
          final isMyArticle = isExpert &&
              currentUserId.isNotEmpty &&
              article.expertUserId == currentUserId;
          final localDate = TimezoneUtils.vietnamTime(
            article.publishedAt ?? article.createdAt,
          );
          final avatarProvider = SafeNetworkImage.resolveAvatarProvider(
            article.expertAvatarUrl,
          );
          return Card(
            color: context.cardColor,
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: context.borderColor),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => showArticleDetailSheet(
                context: context,
                initialArticle: article,
                isExpertOwner: isMyArticle,
                onEdit: isMyArticle ? (_) => _openExpertArticlesManager() : null,
              ),
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (article.coverImageUrl.trim().isNotEmpty) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SafeNetworkImage(
                          url: article.coverImageUrl,
                          width: double.infinity,
                          height: 155,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (article.category != null &&
                        article.category!.trim().isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          article.category!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      article.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: context.textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      (article.summary != null &&
                              article.summary!.trim().isNotEmpty)
                          ? article.summary!.trim()
                          : article.content,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textSecColor,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor:
                              AppColors.primary.withValues(alpha: 0.14),
                          backgroundImage: avatarProvider,
                          child: avatarProvider == null
                              ? Text(
                                  article.expertName.isNotEmpty
                                      ? article.expertName[0].toUpperCase()
                                      : 'E',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            article.expertName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: context.textColor,
                            ),
                          ),
                        ),
                        Text(
                          DateFormat('dd/MM/yyyy').format(localDate),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.textSecColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
