import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../utils/image_utils.dart';

/// Mở trình xem ảnh toàn màn hình hỗ trợ:
/// - Phóng to / thu nhỏ bằng 2 ngón (pinch-to-zoom), chạm đúp (double-tap), hoặc nút thu phóng
/// - Vuốt sang trái / phải để chuyển ảnh khi có nhiều hơn 1 ảnh
/// - Trả về vị trí ảnh cuối cùng người dùng đang xem khi đóng
Future<int?> showFullscreenImageViewer({
  required BuildContext context,
  required List<String> images,
  List<String?>? captions,
  int initialIndex = 0,
}) {
  if (images.isEmpty) return Future.value(null);
  final safeInitialIndex = initialIndex.clamp(0, images.length - 1);

  return Navigator.of(context, rootNavigator: true).push<int>(
    PageRouteBuilder<int>(
      opaque: true,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => FullscreenImageViewer(
        images: images,
        captions: captions,
        initialIndex: safeInitialIndex,
      ),
      transitionsBuilder: (_, animation, _, child) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOut,
          ),
          child: child,
        );
      },
    ),
  );
}

class FullscreenImageViewer extends StatefulWidget {
  final List<String> images;
  final List<String?>? captions;
  final int initialIndex;

  const FullscreenImageViewer({
    super.key,
    required this.images,
    this.captions,
    this.initialIndex = 0,
  });

  @override
  State<FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<FullscreenImageViewer> {
  late final PageController _pageController;
  late int _currentIndex;
  bool _isCurrentPageZoomed = false;
  double _currentScale = 1.0;
  bool _showOverlay = true;

  final Map<int, GlobalKey<_ZoomableGalleryPageState>> _pageKeys = {};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.images.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  GlobalKey<_ZoomableGalleryPageState> _keyForPage(int index) {
    return _pageKeys.putIfAbsent(
      index,
      () => GlobalKey<_ZoomableGalleryPageState>(),
    );
  }

  void _handlePageChanged(int newIndex) {
    _pageKeys[_currentIndex]?.currentState?.resetZoom(animate: false);
    setState(() {
      _currentIndex = newIndex;
      _isCurrentPageZoomed = false;
      _currentScale = 1.0;
    });
  }

  void _handleScaleChanged(int pageIndex, double scale) {
    if (pageIndex != _currentIndex || !mounted) return;
    final zoomed = scale > 1.02;
    if (zoomed != _isCurrentPageZoomed ||
        (scale - _currentScale).abs() >= 0.05) {
      setState(() {
        _isCurrentPageZoomed = zoomed;
        _currentScale = scale;
      });
    }
  }

  void _goToPage(int targetIndex) {
    if (targetIndex < 0 || targetIndex >= widget.images.length) return;
    _pageKeys[_currentIndex]?.currentState?.resetZoom(animate: false);
    _pageController.animateToPage(
      targetIndex,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  void _toggleQuickZoom() {
    final pageState = _pageKeys[_currentIndex]?.currentState;
    if (pageState == null) return;
    if (_isCurrentPageZoomed) {
      pageState.resetZoom();
    } else {
      pageState.zoomToCenter();
    }
  }

  void _closeViewer() {
    Navigator.of(context).pop(_currentIndex);
  }

  String? get _currentCaption {
    final caps = widget.captions;
    if (caps == null || _currentIndex < 0 || _currentIndex >= caps.length) {
      return null;
    }
    final text = caps[_currentIndex]?.trim();
    return (text != null && text.isNotEmpty) ? text : null;
  }

  @override
  Widget build(BuildContext context) {
    final topInset = math.max(
      MediaQuery.paddingOf(context).top,
      MediaQuery.viewPaddingOf(context).top,
    );
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final hasMultiple = widget.images.length > 1;
    final caption = _currentCaption;

    return PopScope<int>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _closeViewer();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Main swipeable & zoomable gallery
              PageView.builder(
                controller: _pageController,
                itemCount: widget.images.length,
                physics: _isCurrentPageZoomed
                    ? const NeverScrollableScrollPhysics()
                    : const BouncingScrollPhysics(),
                onPageChanged: _handlePageChanged,
                itemBuilder: (context, index) {
                  return _ZoomableGalleryPage(
                    key: _keyForPage(index),
                    imageUrl: widget.images[index],
                    onScaleChanged: (scale) => _handleScaleChanged(index, scale),
                    onSingleTap: () {
                      setState(() => _showOverlay = !_showOverlay);
                    },
                  );
                },
              ),

              // Top overlay controls
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  ignoring: !_showOverlay,
                  child: AnimatedOpacity(
                    opacity: _showOverlay ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Container(
                      padding: EdgeInsets.fromLTRB(12, topInset + 8, 12, 20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.72),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          _OverlayCircleButton(
                            icon: Icons.close_rounded,
                            tooltip: context.tr('Đóng', 'Close'),
                            onPressed: _closeViewer,
                          ),
                          const Spacer(),
                          if (hasMultiple)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.16),
                                ),
                              ),
                              child: Text(
                                '${_currentIndex + 1} / ${widget.images.length}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          const Spacer(),
                          if (_isCurrentPageZoomed)
                            InkWell(
                              onTap: _toggleQuickZoom,
                              borderRadius: BorderRadius.circular(20),
                              child: Tooltip(
                                message: context.tr(
                                  'Đặt lại thu phóng',
                                  'Reset zoom',
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.zoom_out_map_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        '${_currentScale.toStringAsFixed(1)}x',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else
                            _OverlayCircleButton(
                              icon: Icons.zoom_in_rounded,
                              tooltip: context.tr('Phóng to', 'Zoom in'),
                              onPressed: _toggleQuickZoom,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom overlay: caption, navigation arrows/dots, and zoom hint
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  ignoring: !_showOverlay,
                  child: AnimatedOpacity(
                    opacity: _showOverlay ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        24,
                        16,
                        bottomInset + 16,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.78),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (caption != null) ...[
                            Text(
                              caption,
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (hasMultiple) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _OverlayCircleButton(
                                  icon: Icons.chevron_left_rounded,
                                  tooltip: context.tr(
                                    'Ảnh trước',
                                    'Previous photo',
                                  ),
                                  onPressed: _currentIndex > 0
                                      ? () => _goToPage(_currentIndex - 1)
                                      : null,
                                ),
                                const SizedBox(width: 12),
                                Flexible(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: List.generate(
                                        widget.images.length,
                                        (index) {
                                          final isActive =
                                              index == _currentIndex;
                                          return GestureDetector(
                                            onTap: () => _goToPage(index),
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 200,
                                              ),
                                              width: isActive ? 22 : 7,
                                              height: 7,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                color: isActive
                                                    ? AppColors.primary
                                                    : Colors.white
                                                        .withValues(alpha: 0.45),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                _OverlayCircleButton(
                                  icon: Icons.chevron_right_rounded,
                                  tooltip: context.tr(
                                    'Ảnh tiếp theo',
                                    'Next photo',
                                  ),
                                  onPressed:
                                      _currentIndex < widget.images.length - 1
                                          ? () => _goToPage(_currentIndex + 1)
                                          : null,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                          ],
                          Text(
                            hasMultiple
                                ? context.tr(
                                    'Vuốt để chuyển ảnh • Chụm hoặc chạm đúp để phóng to',
                                    'Swipe to switch photos • Pinch or double-tap to zoom',
                                  )
                                : context.tr(
                                    'Chụm hoặc chạm đúp để phóng to / thu nhỏ',
                                    'Pinch or double-tap to zoom in / out',
                                  ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.68),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverlayCircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const _OverlayCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: enabled ? 0.55 : 0.25),
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: enabled ? 0.18 : 0.08),
        ),
      ),
      child: IconButton(
        icon: Icon(
          icon,
          color: Colors.white.withValues(alpha: enabled ? 1.0 : 0.35),
          size: 22,
        ),
        tooltip: tooltip,
        onPressed: onPressed,
      ),
    );
  }
}

class _ZoomableGalleryPage extends StatefulWidget {
  final String imageUrl;
  final ValueChanged<double> onScaleChanged;
  final VoidCallback onSingleTap;

  const _ZoomableGalleryPage({
    super.key,
    required this.imageUrl,
    required this.onScaleChanged,
    required this.onSingleTap,
  });

  @override
  State<_ZoomableGalleryPage> createState() => _ZoomableGalleryPageState();
}

class _ZoomableGalleryPageState extends State<_ZoomableGalleryPage>
    with SingleTickerProviderStateMixin {
  static const double _minScale = 1.0;
  static const double _maxScale = 4.5;
  static const double _doubleTapScale = 2.5;

  late final TransformationController _transformationController;
  late final AnimationController _animationController;
  Animation<Matrix4>? _matrixAnimation;
  TapDownDetails? _doubleTapDetails;
  bool _isZoomed = false;

  // Gesture baseline state for smooth simultaneous pinch + pan
  double _gestureStartScale = 1.0;
  Offset _gestureFocalInChild = Offset.zero;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController()
      ..addListener(_onTransformationChanged);
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        if (_matrixAnimation != null) {
          _transformationController.value = _matrixAnimation!.value;
        }
      });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _transformationController
      ..removeListener(_onTransformationChanged)
      ..dispose();
    super.dispose();
  }

  void _onTransformationChanged() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    final zoomed = scale > 1.02;
    if (zoomed != _isZoomed && mounted) {
      setState(() => _isZoomed = zoomed);
    }
    widget.onScaleChanged(scale);
  }

  void _animateToMatrix(Matrix4 target) {
    _animationController.stop();
    _matrixAnimation = Matrix4Tween(
      begin: _transformationController.value.clone(),
      end: target,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );
    _animationController.forward(from: 0);
  }

  void resetZoom({bool animate = true}) {
    if (animate) {
      _animateToMatrix(Matrix4.identity());
    } else {
      _animationController.stop();
      _transformationController.value = Matrix4.identity();
    }
  }

  void zoomToCenter() {
    final renderBox = context.findRenderObject() as RenderBox?;
    final size = renderBox?.size ?? MediaQuery.sizeOf(context);
    _zoomAroundPoint(Offset(size.width / 2, size.height / 2), size);
  }

  Matrix4 _buildClampedMatrix({
    required double scale,
    required double tx,
    required double ty,
    required Size viewportSize,
  }) {
    final clampedScale = scale.clamp(_minScale, _maxScale);
    final minTx = -(viewportSize.width * (clampedScale - 1.0));
    final minTy = -(viewportSize.height * (clampedScale - 1.0));
    final clampedTx = tx.clamp(minTx, 0.0);
    final clampedTy = ty.clamp(minTy, 0.0);

    return Matrix4.identity()
      ..setEntry(0, 0, clampedScale)
      ..setEntry(1, 1, clampedScale)
      ..setEntry(2, 2, 1.0)
      ..setEntry(0, 3, clampedTx)
      ..setEntry(1, 3, clampedTy);
  }

  void _zoomAroundPoint(Offset focalPoint, Size viewportSize) {
    final zoomedMatrix = _buildClampedMatrix(
      scale: _doubleTapScale,
      tx: -focalPoint.dx * (_doubleTapScale - 1.0),
      ty: -focalPoint.dy * (_doubleTapScale - 1.0),
      viewportSize: viewportSize,
    );
    _animateToMatrix(zoomedMatrix);
  }

  void _handleDoubleTap() {
    final currentScale = _transformationController.value.getMaxScaleOnAxis();
    if (currentScale > 1.05) {
      resetZoom();
      return;
    }

    final renderBox = context.findRenderObject() as RenderBox?;
    final size = renderBox?.size ?? MediaQuery.sizeOf(context);
    final tapPos = _doubleTapDetails?.localPosition ??
        Offset(size.width / 2, size.height / 2);
    _zoomAroundPoint(tapPos, size);
  }

  void _handleScaleStart(ScaleStartDetails details) {
    _animationController.stop();
    final matrix = _transformationController.value;
    _gestureStartScale = matrix.getMaxScaleOnAxis();
    final startTx = matrix.entry(0, 3);
    final startTy = matrix.entry(1, 3);
    _gestureFocalInChild = Offset(
      (details.localFocalPoint.dx - startTx) / _gestureStartScale,
      (details.localFocalPoint.dy - startTy) / _gestureStartScale,
    );
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    final renderBox = context.findRenderObject() as RenderBox?;
    final size = renderBox?.size ?? MediaQuery.sizeOf(context);
    final newScale =
        (_gestureStartScale * details.scale).clamp(_minScale, _maxScale);

    // Keep child focal point anchored under the user's fingers while zooming & panning
    final rawTx =
        details.localFocalPoint.dx - _gestureFocalInChild.dx * newScale;
    final rawTy =
        details.localFocalPoint.dy - _gestureFocalInChild.dy * newScale;

    _transformationController.value = _buildClampedMatrix(
      scale: newScale,
      tx: rawTx,
      ty: rawTy,
      viewportSize: size,
    );
  }

  void _handleScaleEnd(ScaleEndDetails details) {
    final currentScale = _transformationController.value.getMaxScaleOnAxis();
    if (currentScale <= 1.02) {
      resetZoom();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onSingleTap,
      onDoubleTapDown: (details) => _doubleTapDetails = details,
      onDoubleTap: _handleDoubleTap,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: <Type, GestureRecognizerFactory>{
          _ConditionalScaleGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                  _ConditionalScaleGestureRecognizer>(
            () => _ConditionalScaleGestureRecognizer(
              allowSinglePointerPan: () => _isZoomed,
            ),
            (_ConditionalScaleGestureRecognizer instance) {
              instance.allowSinglePointerPan = () => _isZoomed;
              instance.onStart = _handleScaleStart;
              instance.onUpdate = _handleScaleUpdate;
              instance.onEnd = _handleScaleEnd;
            },
          ),
        },
        child: ClipRect(
          child: ValueListenableBuilder<Matrix4>(
            valueListenable: _transformationController,
            builder: (context, matrix, child) {
              return Transform(
                transform: matrix,
                child: child,
              );
            },
            child: SizedBox.expand(
              child: Center(
                child: SafeNetworkImage(
                  url: widget.imageUrl,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom [ScaleGestureRecognizer] that yields 1-finger drags to parent
/// [PageView] when not zoomed in, while still capturing 2-finger pinch-to-zoom
/// at any zoom level and 1-finger panning once zoomed in.
class _ConditionalScaleGestureRecognizer extends ScaleGestureRecognizer {
  bool Function() allowSinglePointerPan;

  final Set<int> _activePointers = <int>{};
  Offset? _firstPointerDownPos;

  _ConditionalScaleGestureRecognizer({
    required this.allowSinglePointerPan,
  });

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _activePointers.add(event.pointer);
    if (_activePointers.length == 1) {
      _firstPointerDownPos = event.position;
    }
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _activePointers.remove(event.pointer);
      if (_activePointers.isEmpty) {
        _firstPointerDownPos = null;
      }
      super.handleEvent(event);
      return;
    }

    if (event is PointerMoveEvent &&
        _activePointers.length == 1 &&
        !allowSinglePointerPan()) {
      final start = _firstPointerDownPos;
      if (start != null && (event.position - start).distance > 10.0) {
        resolve(GestureDisposition.rejected);
        return;
      }
    }

    super.handleEvent(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _activePointers.clear();
    _firstPointerDownPos = null;
    super.didStopTrackingLastPointer(pointer);
  }
}
