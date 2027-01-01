import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

/// 通用「滑块平移」分段控件：高亮滑块位于选项文字底层，自适应任意选项数与宽度。
///
/// - 通过 [GlobalKey] + PostFrame 测量每个选项相对控件坐标系的真实矩形，
///   再用 [AnimatedPositioned] 以 240ms + Cubic(0.22, 1, 0.36, 1) 平滑过渡
///   left / top / width / height；
/// - 首个布局帧完成测量后直接落位（不播放飞入动画），避免滑块从左上角滑入；
/// - 支持横向滚动（滑块与选项同处滚动内容内，随滚动整体平移）；
/// - 选项数量变化时自动重建测量键并重新落位，快速连点由隐式动画自然重定向；
/// - 滑块与可选的逐项底衬均用纯绘制实现，零 BackdropFilter，不占用模糊预算。
class SlidingSegmentedControl extends StatefulWidget {
  const SlidingSegmentedControl({
    super.key,
    required this.itemCount,
    required this.selectedIndex,
    required this.itemBuilder,
    required this.sliderDecoration,
    this.sliderKey,
    this.itemBackgrounds,
    this.gap = 2.0,
    this.duration = const Duration(milliseconds: 240),
    this.curve = const Cubic(0.22, 1, 0.36, 1),
  })  : assert(itemCount > 0),
        assert(selectedIndex >= 0 && selectedIndex < itemCount);

  /// 选项数量（任意数量，自动适配）。
  final int itemCount;

  /// 当前选中项索引。
  final int selectedIndex;

  /// 选项内容构建器（文字、圆点、点击热区等）。
  final IndexedWidgetBuilder itemBuilder;

  /// 高亮滑块的装饰（背景色 / 圆角 / 描边 / 投影 / 顶微光）。
  final BoxDecoration sliderDecoration;

  /// 滑块挂载的 Key（测试可借此读取 [AnimatedPositioned] 的时长、曲线与实时矩形）。
  final Key? sliderKey;

  /// 可选的逐项静态底衬（如 Optical 独立胶囊底色）；绘制在滑块之下、选项文字之下。
  final List<BoxDecoration?>? itemBackgrounds;

  /// 选项间距。
  final double gap;

  /// 滑块平移时长（默认 240ms）。
  final Duration duration;

  /// 滑块平移曲线（默认 Cubic(0.22, 1, 0.36, 1)）。
  final Curve curve;

  @override
  State<SlidingSegmentedControl> createState() => _SlidingSegmentedControlState();
}

class _SlidingSegmentedControlState extends State<SlidingSegmentedControl> {
  final GlobalKey _stackKey = GlobalKey();
  final List<GlobalKey> _itemKeys = <GlobalKey>[];
  List<Rect> _itemRects = const <Rect>[];
  Rect? _sliderRect;
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    _syncItemKeys();
  }

  @override
  void didUpdateWidget(covariant SlidingSegmentedControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount) {
      _syncItemKeys();
      // 选项数量变化（例如后续状态精简为 2 态）：清空旧几何，重新落位不产生跨项飞入
      _itemRects = const <Rect>[];
      _sliderRect = null;
    } else if (oldWidget.selectedIndex != widget.selectedIndex &&
        _itemRects.length == widget.itemCount) {
      // 复用上一帧实测几何：选中项切换当帧即启动滑块平移动画，避免额外帧延迟；
      // 随后仍会在 PostFrame 复测一次，以捕获同一帧内文案/计数变化导致的宽度变化。
      _sliderRect =
          _itemRects[widget.selectedIndex.clamp(0, _itemRects.length - 1)];
    }
    if (oldWidget.itemCount != widget.itemCount ||
        oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.gap != widget.gap) {
      _scheduleMeasure();
    }
  }

  void _syncItemKeys() {
    while (_itemKeys.length < widget.itemCount) {
      _itemKeys.add(GlobalKey());
    }
    while (_itemKeys.length > widget.itemCount) {
      _itemKeys.removeLast();
    }
  }

  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted) return;
      _measureSegments();
    });
  }

  void _measureSegments() {
    final RenderBox? stackBox =
        _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || !stackBox.hasSize) return;
    final List<Rect> rects = <Rect>[];
    for (final GlobalKey key in _itemKeys) {
      final RenderBox? box =
          key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final Offset topLeft =
          box.localToGlobal(Offset.zero, ancestor: stackBox);
      rects.add(topLeft & box.size);
    }
    if (rects.isEmpty) return;
    final int index = widget.selectedIndex.clamp(0, rects.length - 1);
    final Rect target = rects[index];
    final bool rectsChanged = !listEquals(_itemRects, rects);
    final bool targetChanged = _sliderRect != target;
    if (!rectsChanged && !targetChanged) return;
    setState(() {
      _itemRects = rects;
      _sliderRect = target;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // 文本缩放、字体加载、主题切换或可用宽度变化都会重建/重排本控件；
        // 每次布局后校验一次矩形，仅在几何真正变化时 setState（避免循环重建）。
        _scheduleMeasure();
        final Rect? rect = _sliderRect;
        final List<BoxDecoration?>? backgrounds = widget.itemBackgrounds;
        final bool hasBackgrounds =
            backgrounds != null && _itemRects.length == widget.itemCount;
        return Stack(
          key: _stackKey,
          clipBehavior: Clip.none,
          children: <Widget>[
            if (hasBackgrounds)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _SegmentBackgroundPainter(
                      rects: _itemRects,
                      decorations: backgrounds,
                    ),
                  ),
                ),
              ),
            if (rect != null)
              AnimatedPositioned(
                key: widget.sliderKey,
                duration: widget.duration,
                curve: widget.curve,
                left: rect.left,
                top: rect.top,
                width: rect.width,
                height: rect.height,
                child: IgnorePointer(
                  child: DecoratedBox(decoration: widget.sliderDecoration),
                ),
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (int i = 0; i < widget.itemCount; i++) ...[
                  if (i > 0) SizedBox(width: widget.gap),
                  KeyedSubtree(
                    key: _itemKeys[i],
                    child: widget.itemBuilder(context, i),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

/// 逐项静态底衬绘制器：按实测矩形依次绘制 [BoxDecoration]（零模糊、零额外 Widget 层）。
class _SegmentBackgroundPainter extends CustomPainter {
  const _SegmentBackgroundPainter({
    required this.rects,
    required this.decorations,
  });

  final List<Rect> rects;
  final List<BoxDecoration?> decorations;

  @override
  void paint(Canvas canvas, Size size) {
    final int count =
        rects.length < decorations.length ? rects.length : decorations.length;
    for (int i = 0; i < count; i++) {
      final BoxDecoration? decoration = decorations[i];
      final Rect rect = rects[i];
      if (decoration == null || rect.isEmpty) continue;
      final BoxPainter painter = decoration.createBoxPainter();
      painter.paint(
        canvas,
        rect.topLeft,
        ImageConfiguration(size: rect.size, textDirection: TextDirection.ltr),
      );
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _SegmentBackgroundPainter oldDelegate) {
    return !listEquals(oldDelegate.rects, rects) ||
        !listEquals(oldDelegate.decorations, decorations);
  }
}
