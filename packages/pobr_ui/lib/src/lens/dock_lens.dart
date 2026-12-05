import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../smooth_rrect.dart';
import '../theme.dart';
import 'lens_geometry.dart';
import 'lens_spring.dart';
import 'lens_tokens.dart';

/// 槽位构建器：`index` 是槽位序号，`selected` 表示当前选中项。
typedef DockSlotBuilder = Widget Function(
  BuildContext context,
  int index,
  bool selected,
);

/// Dock 主体：三（或更多）槽位 + 可拖动的液态玻璃透镜。
///
/// 只负责几何、手势和透镜绘制；玻璃载体由调用方（PobrDock）用 LiquidGlass 包住。
/// 每帧刷新只发生在透镜自己的小树里：位置/形变写进 [ValueNotifier]，
/// 由 [AnimatedBuilder] 与 [CustomPainter.repaint] 消费，槽位按钮不重建。
class LensDock extends StatefulWidget {
  const LensDock({
    super.key,
    required this.vertical,
    required this.selectedIndex,
    required this.slotMainExtents,
    required this.slotCrossExtent,
    required this.slotGap,
    required this.slotKeys,
    required this.slotBuilder,
    required this.onSlotSelected,
    this.material = LensMaterial.thick,
    this.lensMainExtent = 72,
    this.lensCrossExtent = 72,
    this.selectOnSnap = true,
    this.lensEnabled = true,
  })  : assert(slotMainExtents.length == slotKeys.length),
        assert(selectedIndex >= 0 && selectedIndex < slotMainExtents.length);

  /// Windows 左侧 Dock 用纵向排列。
  final bool vertical;

  /// 当前选中槽位（透镜默认停在这里）。
  final int selectedIndex;

  /// 每个槽位沿 Dock 轴的长度（横向 Dock 是宽度，纵向是高度）。
  final List<double> slotMainExtents;

  /// 槽位横轴长度（三个槽位一致，便于透镜对齐中线）。
  final double slotCrossExtent;

  /// 槽位间距。
  final double slotGap;

  /// 与 [slotMainExtents] 一一对应的槽位 key（测试与定位用）。
  final List<Key> slotKeys;

  /// 槽位内容（按钮）。
  final DockSlotBuilder slotBuilder;

  /// 点击槽位 / 拖动吸附到新槽位时回调。
  final ValueChanged<int> onSlotSelected;

  /// 透镜材质，默认厚玻璃（设计系统默认值）。
  final LensMaterial material;

  /// 透镜沿 Dock 轴长度。
  final double lensMainExtent;

  /// 透镜横轴长度。
  ///
  /// 取 72 而不是 58：透镜与载体共用 [LensGeometry.dockBorderRadius] 的 60% 平滑圆角，
  /// 而 [smoothRRectPath] 会把平滑项按可用边长收缩，短边必须 >= 2 倍半径（64）
  /// 才不会退化成普通圆角。72 也正好让透镜在 76 高的载体里四周留 2px。
  final double lensCrossExtent;

  /// 松手吸附后是否同时把选中项切到该槽位。
  final bool selectOnSnap;

  /// 是否显示 / 允许拖动透镜。
  final bool lensEnabled;

  @override
  State<LensDock> createState() => _LensDockState();
}

class _LensDockState extends State<LensDock> with SingleTickerProviderStateMixin {
  static const ValueKey<String> _lensKey = ValueKey<String>('pobr-dock-lens');

  late final Ticker _ticker;
  late final LensMotionModel _motion;
  late final ValueNotifier<LensPose> _pose;

  Duration? _lastTick;
  bool _held = false;
  bool _reduced = false;
  double _dragOrigin = 0;
  double _dragTravel = 0;

  @override
  void initState() {
    super.initState();
    assert(
      widget.slotMainExtents.isNotEmpty,
      'LensDock needs at least one slot for its lens.',
    );
    _motion = LensMotionModel(along: _slotCenter(widget.selectedIndex));
    _pose = ValueNotifier<LensPose>(_motion.pose);
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant LensDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool selectionChanged = oldWidget.selectedIndex != widget.selectedIndex;
    final bool geometryChanged = oldWidget.vertical != widget.vertical ||
        oldWidget.slotCrossExtent != widget.slotCrossExtent ||
        oldWidget.slotGap != widget.slotGap ||
        oldWidget.lensMainExtent != widget.lensMainExtent ||
        oldWidget.lensCrossExtent != widget.lensCrossExtent ||
        !listEquals(oldWidget.slotMainExtents, widget.slotMainExtents);
    if (geometryChanged) {
      _animateTo(_slotCenter(widget.selectedIndex), immediate: true);
    } else if (selectionChanged) {
      _animateTo(_slotCenter(widget.selectedIndex));
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _pose.dispose();
    super.dispose();
  }

  // --- 几何 ---------------------------------------------------------------

  int get _slotCount => widget.slotMainExtents.length;

  double get _contentCross => widget.slotCrossExtent;

  double _slotCenter(int index) {
    var prefix = 0.0;
    for (var i = 0; i < index; i++) {
      prefix += widget.slotMainExtents[i] + widget.slotGap;
    }
    return prefix + widget.slotMainExtents[index] / 2;
  }

  /// 透镜中心的可行区间：不越过首尾槽位中心，避免被载体裁掉。
  double get _minAlong => _slotCenter(0);

  double get _maxAlong => _slotCenter(_slotCount - 1);

  int _nearestSlot() {
    var best = 0;
    var bestDistance = double.infinity;
    final double along = _motion.along;
    for (var i = 0; i < _slotCount; i++) {
      final double distance = (along - _slotCenter(i)).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        best = i;
      }
    }
    return best;
  }

  // --- 动画 ---------------------------------------------------------------

  void _ensureTicking() {
    if (!_ticker.isActive) {
      _lastTick = null;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final Duration? last = _lastTick;
    _lastTick = elapsed;
    final double dt =
        last == null ? 1 / 60 : (elapsed - last).inMicroseconds / 1000000.0;
    if (dt <= 0) {
      return;
    }
    _motion.step(dt);
    final double clamped = _motion.along.clamp(_minAlong, _maxAlong).toDouble();
    if (clamped != _motion.along) {
      _motion.clampAlong(clamped);
    }
    _pose.value = _motion.pose;
    if (!_motion.moving) {
      _ticker.stop();
      _lastTick = null;
    }
  }

  void _animateTo(double target, {bool immediate = false}) {
    if (immediate || _reduced) {
      _motion.jumpTo(target);
      _pose.value = _motion.pose;
      return;
    }
    _motion.targetAlong(target);
    _ensureTicking();
  }

  void _emitSelection(int index) {
    if (!widget.selectOnSnap || index == widget.selectedIndex) {
      return;
    }
    widget.onSlotSelected(index);
  }

  // --- 手势 ---------------------------------------------------------------

  void _handleDragStart(DragStartDetails details) {
    if (!widget.lensEnabled) {
      return;
    }
    _motion.hold(true);
    _dragOrigin = _motion.along;
    _dragTravel = 0;
    setState(() => _held = true);
    _ensureTicking();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!widget.lensEnabled) {
      return;
    }
    _dragTravel += widget.vertical ? details.delta.dy : details.delta.dx;
    final double target =
        (_dragOrigin + _dragTravel).clamp(_minAlong, _maxAlong).toDouble();
    _motion.dragTo(target);
    _pose.value = _motion.pose;
    _ensureTicking();
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!widget.lensEnabled) {
      return;
    }
    _motion.hold(false);
    final int index = _nearestSlot();
    _animateTo(_slotCenter(index));
    setState(() => _held = false);
    _emitSelection(index);
  }

  void _handleDragCancel() {
    if (!widget.lensEnabled) {
      return;
    }
    _motion.hold(false);
    _animateTo(_slotCenter(_nearestSlot()));
    setState(() => _held = false);
  }

  // --- 构建 ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    _reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final PobrPalette palette = PobrPalette.of(context);
    final bool vertical = widget.vertical;

    final List<Widget> slots = <Widget>[];
    for (var i = 0; i < _slotCount; i++) {
      if (i > 0) {
        slots.add(
          SizedBox(
            width: vertical ? 0 : widget.slotGap,
            height: vertical ? widget.slotGap : 0,
          ),
        );
      }
      final double main = widget.slotMainExtents[i];
      final Widget slotChild =
          widget.slotBuilder(context, i, i == widget.selectedIndex);
      // 被透镜盖住的槽位淡出：镜片里已经重绘了放大版，原图留着就会变成双影。
      final double inner = math.max(0, (widget.lensMainExtent - main) / 2);
      slots.add(
        SizedBox(
          key: widget.slotKeys[i],
          width: vertical ? _contentCross : main,
          height: vertical ? main : _contentCross,
          child: widget.lensEnabled
              ? _SlotUnderLens(
                  pose: _pose,
                  center: _slotCenter(i),
                  inner: inner,
                  outer: inner + 20,
                  child: slotChild,
                )
              : slotChild,
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Flex(
          direction: vertical ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: slots,
        ),
        if (widget.lensEnabled)
          _buildLensLayer(context: context, palette: palette),
      ],
    );
  }

  Widget _buildLensLayer({
    required BuildContext context,
    required PobrPalette palette,
  }) {
    final bool vertical = widget.vertical;
    final double lensMain = widget.lensMainExtent;
    final double lensCross = widget.lensCrossExtent;
    final double crossOffset = (_contentCross - lensCross) / 2;

    return Positioned.fill(
      child: AnimatedBuilder(
        animation: _pose,
        builder: (BuildContext context, Widget? child) {
          final LensPose pose = _pose.value;
          final double scaleAlong = pose.scaleAlong * pose.lift;
          final double scaleAcross = pose.scaleAcross * pose.lift;
          return Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(
                left: vertical ? crossOffset : pose.along - lensMain / 2,
                top: vertical ? pose.along - lensMain / 2 : crossOffset,
                width: vertical ? lensCross : lensMain,
                height: vertical ? lensMain : lensCross,
                child: Transform.scale(
                  alignment: Alignment.center,
                  scaleX: vertical ? scaleAcross : scaleAlong,
                  scaleY: vertical ? scaleAlong : scaleAcross,
                  child: child,
                ),
              ),
            ],
          );
        },
        child: _buildLens(context: context, palette: palette),
      ),
    );
  }

  Widget _buildLens({
    required BuildContext context,
    required PobrPalette palette,
  }) {
    final bool vertical = widget.vertical;
    return ExcludeSemantics(
      child: MouseRegion(
        cursor: _held ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (TapUpDetails details) =>
              widget.onSlotSelected(_nearestSlot()),
          onPanStart: _handleDragStart,
          onPanUpdate: _handleDragUpdate,
          onPanEnd: _handleDragEnd,
          onPanCancel: _handleDragCancel,
          child: SizedBox(
            key: _lensKey,
            width: vertical ? widget.lensCrossExtent : widget.lensMainExtent,
            height: vertical ? widget.lensMainExtent : widget.lensCrossExtent,
            child: _LensSurface(
              palette: palette,
              material: widget.material,
              pose: _pose,
              vertical: vertical,
              magnifiedContent: _MagnifiedLensContent(
                pose: _pose,
                vertical: vertical,
                slotWidgets: <Widget>[
                  for (var i = 0; i < _slotCount; i++)
                    widget.slotBuilder(context, i, i == widget.selectedIndex),
                ],
                centers: <double>[
                  for (var i = 0; i < _slotCount; i++) _slotCenter(i),
                ],
                extents: widget.slotMainExtents,
                slotCrossExtent: widget.slotCrossExtent,
                lensMainExtent: widget.lensMainExtent,
                lensCrossExtent: widget.lensCrossExtent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 透镜本体：60% 平滑圆角裁剪 + 折射滤镜（缩放 + 模糊）+ 饱和度 + 边缘光。
class _LensSurface extends StatelessWidget {
  const _LensSurface({
    required this.palette,
    required this.material,
    required this.pose,
    required this.vertical,
    required this.magnifiedContent,
  });

  final PobrPalette palette;
  final LensMaterial material;
  final ValueListenable<LensPose> pose;

  /// 纵向 Dock 用纵向圆角半径（30），与载体保持一致。
  final bool vertical;

  /// 镜片里被放大的最近槽位内容（见 [_MagnifiedLensContent]）。
  final Widget magnifiedContent;

  /// 饱和度矩阵：`c = mix(vec3(luma), c, LensOptics.saturation)`。
  static const List<double> _saturationMatrix = <double>[
    0.213 + 0.787 * LensOptics.saturation,
    0.715 - 0.715 * LensOptics.saturation,
    0.072 - 0.072 * LensOptics.saturation,
    0,
    0,
    0.213 - 0.213 * LensOptics.saturation,
    0.715 + 0.285 * LensOptics.saturation,
    0.072 - 0.072 * LensOptics.saturation,
    0,
    0,
    0.213 - 0.213 * LensOptics.saturation,
    0.715 - 0.715 * LensOptics.saturation,
    0.072 + 0.928 * LensOptics.saturation,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  @override
  Widget build(BuildContext context) {
    final Color tint = _tintColor();
    // 玻璃纱：镜片自身那一点色，光下更淡，避免浅色背景上糊成白块。
    final Color veil = (palette.isDark
            ? const Color(0xFF04191B)
            : const Color(0xFFFFFFFF))
        .withValues(alpha: palette.isDark ? 0.10 : 0.06);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size size = constraints.biggest;
        final SmoothBorderRadius lensRadius =
            LensGeometry.lensBorderRadius(vertical: vertical);
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // 玻璃本体：背景模糊 + 饱和度提升 + 自身着色（真机上这就是折射层）。
            // 裁剪用与 Dock 外框同一套 smooth_rrect 曲线（半径 32/30、smoothing 0.6），
            // 不是 ClipOval / ClipRRect 的近似。
            ClipPath(
              clipper: SmoothRRectClipper(borderRadius: lensRadius),
              child: ColorFiltered(
                colorFilter: const ColorFilter.matrix(_saturationMatrix),
                child: BackdropFilter(
                  filter: _lensFilter(size),
                  child: ColoredBox(color: tint),
                ),
              ),
            ),
            // 放大内容：显式重绘最近槽位，保持锐利（放大镜本来就该看清），
            // 任何渲染路径（含 RenderRepaintBoundary 离屏截图）都可见。
            IgnorePointer(
              child: ClipPath(
                clipper: SmoothRRectClipper(borderRadius: lensRadius),
                child: magnifiedContent,
              ),
            ),
            // 玻璃纱：给放大内容罩一层极淡的镜片色，避免它像贴图。
            IgnorePointer(child: ColoredBox(color: veil)),
            IgnorePointer(
              child: CustomPaint(
                painter: _LensRimPainter(
                  palette: palette,
                  material: material,
                  pose: pose,
                  vertical: vertical,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// 玻璃自身着色：`mix(tint, uTint + uBlur*.12 + uDark*.10)`。
  Color _tintColor() {
    final double alpha = (0.018 +
            material.blur * LensOptics.tintFromBlur +
            (palette.isDark ? LensOptics.tintFromDark : 0))
        .clamp(0.0, 0.24)
        .toDouble();
    final Color base =
        palette.isDark ? const Color(0xFF07211F) : const Color(0xFFF2FDFF);
    return base.withValues(alpha: alpha);
  }

  /// 折射近似：以镜片中心为轴放大 [LensOptics.magnification]，再叠一层高斯模糊。
  ui.ImageFilter _lensFilter(Size size) {
    final double k = LensOptics.magnification;
    final Float64List matrix = Float64List(16);
    matrix[0] = k;
    matrix[5] = k;
    matrix[10] = 1;
    matrix[15] = 1;
    matrix[12] = (1 - k) * size.width / 2;
    matrix[13] = (1 - k) * size.height / 2;
    return ui.ImageFilter.compose(
      outer: ui.ImageFilter.blur(
        sigmaX: LensOptics.backdropBlurSigma,
        sigmaY: LensOptics.backdropBlurSigma,
      ),
      inner: ui.ImageFilter.matrix(matrix, filterQuality: ui.FilterQuality.medium),
    );
  }
}

/// 透镜扫过时让下面的槽位淡出：完全被盖住（距离 <= inner）时透明，
/// 离开到 outer 之后恢复。只重建 Opacity 这一层，槽位子树原样复用。
class _SlotUnderLens extends StatelessWidget {
  const _SlotUnderLens({
    required this.pose,
    required this.center,
    required this.inner,
    required this.outer,
    required this.child,
  });

  final ValueListenable<LensPose> pose;
  final double center;
  final double inner;
  final double outer;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<LensPose>(
      valueListenable: pose,
      child: child,
      builder: (BuildContext context, LensPose value, Widget? child) {
        final double span = outer - inner;
        final double t = span <= 0
            ? 1.0
            : ((value.along - center).abs() - inner) / span;
        final double clamped = t.clamp(0.0, 1.0);
        // smoothstep：淡出不是线性的，避免拖动时“闪一下”。
        final double opacity = clamped * clamped * (3 - 2 * clamped);
        return Opacity(opacity: opacity, child: child);
      },
    );
  }
}

/// 镜片里的放大内容：把最近的槽位按 [LensOptics.magnification] 重绘并随透镜平移。
///
/// 为什么不用 BackdropFilter 的缩放矩阵：BackdropFilter 只能处理整层背景，
/// 而且实测在 RenderRepaintBoundary.toImage 的离屏捕获里不产生任何像素变化
/// （把 backdropBlurSigma 从 2.6 改成 24，导出的 PNG 逐字节相同），
/// 那样镜片下就看不到任何放大。直接重绘最近槽位是确定性的：
/// 真机与离屏截图都能看到放大后的图标，而且随透镜移动产生“镜片扫过内容”的视差。
///
/// 平移量：槽位内容在镜片局部坐标系里的左上角 =
/// 槽位中心 - 主轴尺寸/2 - (透镜中心 - 透镜主轴尺寸/2)。
class _MagnifiedLensContent extends StatelessWidget {
  const _MagnifiedLensContent({
    required this.pose,
    required this.vertical,
    required this.slotWidgets,
    required this.centers,
    required this.extents,
    required this.slotCrossExtent,
    required this.lensMainExtent,
    required this.lensCrossExtent,
  });

  final ValueListenable<LensPose> pose;
  final bool vertical;
  final List<Widget> slotWidgets;
  final List<double> centers;
  final List<double> extents;
  final double slotCrossExtent;
  final double lensMainExtent;
  final double lensCrossExtent;

  int _nearest(double along) {
    var nearest = 0;
    var best = double.infinity;
    for (var i = 0; i < centers.length; i++) {
      final double distance = (along - centers[i]).abs();
      if (distance < best) {
        best = distance;
        nearest = i;
      }
    }
    return nearest;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pose,
      builder: (BuildContext context, Widget? child) {
        final double along = pose.value.along;
        final int nearest = _nearest(along);
        final double main = extents[nearest];
        final double alongAxis =
            centers[nearest] - main / 2 - (along - lensMainExtent / 2);
        final double crossAxis = (lensCrossExtent - slotCrossExtent) / 2;
        return Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Positioned(
              left: vertical ? crossAxis : alongAxis,
              top: vertical ? alongAxis : crossAxis,
              width: vertical ? slotCrossExtent : main,
              height: vertical ? main : slotCrossExtent,
              child: Transform.scale(
                alignment: Alignment.center,
                scale: LensOptics.magnification,
                child: slotWidgets[nearest],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 镜片边缘：宽面反射、厚度内阴影、焦散、定向高光、菲涅尔轮廓、色散。
///
/// 所有图层都沿 [LensGeometry.lensPath] 的 60% 平滑圆角轮廓绘制：
/// 轮廓与内阴影用整条 path，焦散/高光照用 [PathMetric.extractPath] 按周长比例取弧段，
/// 不再用 drawOval / drawArc（椭圆或普通圆角）去近似。
class _LensRimPainter extends CustomPainter {
  _LensRimPainter({
    required this.palette,
    required this.material,
    required this.pose,
    required this.vertical,
  }) : super(repaint: pose);

  /// 与 Dock 载体同一套圆角定义（横向 32 / 纵向 30）。
  Path _outline(Rect rect) => LensGeometry.lensPath(rect, vertical: vertical);

  /// 沿周长取 [from, to] 比例的一段轮廓。
  ///
  /// 路径起点在左中、顺时针：0.00–0.25 左上、0.25–0.50 右上、
  /// 0.50–0.75 右下、0.75–1.00 左下。
  Path _segment(Rect rect, double from, double to) {
    final List<ui.PathMetric> metrics = _outline(rect).computeMetrics().toList();
    if (metrics.isEmpty) {
      return Path();
    }
    final ui.PathMetric metric = metrics.first;
    final double length = metric.length;
    if (!length.isFinite || length <= 0) {
      return Path();
    }
    final double start = (from.clamp(0.0, 1.0) * length).toDouble();
    final double end = (to.clamp(0.0, 1.0) * length).toDouble();
    return metric.extractPath(start, math.max(start, end));
  }

  static const Color _white = Color(0xFFFFFFFF);
  static const Color _ink = Color(0xFF04191B);

  final PobrPalette palette;
  final LensMaterial material;
  final ValueListenable<LensPose> pose;
  final bool vertical;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final bool dark = palette.isDark;
    final Rect bounds = Offset.zero & size;
    final double shortSide = math.min(size.width, size.height);
    final double designScale = shortSide / LensOptics.designLensExtent;
    final double bevel = math.min(
      shortSide * LensOptics.bevelFraction,
      LensOptics.bevelCap * designScale,
    );
    final double thickness = material.thicknessPixels * designScale;
    final double pressure =
        pose.value.pressure.clamp(0.0, LensMotion.maxPressure).toDouble();

    // 1) 宽面反射：broadReflection = .045 + pressure*.035。
    final double broad =
        (0.045 + pressure * 0.035) * (dark ? 1.0 : 1.35);
    canvas.save();
    canvas.clipPath(_outline(bounds));
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.55, -0.62),
          radius: 1.05,
          colors: <Color>[
            _white.withValues(alpha: broad.clamp(0.0, 0.24).toDouble()),
            _white.withValues(alpha: 0),
          ],
          stops: const <double>[0.0, 0.92],
        ).createShader(bounds),
    );
    canvas.restore();

    // 2) 镜片厚度：内缘暗边（背光侧最重），宽度由 bevel/thickness 换算。
    final double innerStroke = math.max(1.8, bevel * 0.55);
    canvas.drawPath(
      _outline(bounds.deflate(innerStroke / 2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = innerStroke
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          math.max(0.8, thickness * 0.16),
        )
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            _ink.withValues(alpha: 0.02),
            _ink.withValues(alpha: dark ? 0.20 : 0.11),
          ],
          stops: const <double>[0.0, 0.85],
        ).createShader(bounds),
    );

    // 3) 焦散：背光内缘亮带（exp(-((d+3)/1.65)^2) * opposite * .038）。
    canvas.drawPath(
      _segment(bounds.deflate(3.0), 0.52, 0.80),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6)
        ..color = _white.withValues(
          alpha: (LensOptics.causticAlpha * 6.2 * (dark ? 1.0 : 1.15))
              .clamp(0.0, 0.4)
              .toDouble(),
        ),
    );

    // 4) 定向高光：pow(dot(n,light),7) 只点亮亮面（左上，241.9°）。
    final double specular =
        (LensOptics.rimDirectional * (dark ? 0.85 : 1.0) +
                LensOptics.rimFresnel) *
            (1 + pressure * 0.28);
    canvas.drawPath(
      _segment(bounds.deflate(2.2), 0.02, 0.30),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.1)
        ..color = _white.withValues(alpha: specular.clamp(0.0, 0.9).toDouble()),
    );

    // 5) 菲涅尔轮廓：outline*(.018 + directional*.35 + opposite*.15) + fresnel*.035。
    canvas.drawPath(
      _outline(bounds.deflate(0.8)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..shader = LinearGradient(
          begin: const Alignment(-0.7, -1),
          end: const Alignment(0.7, 1),
          colors: <Color>[
            _white.withValues(alpha: dark ? 0.52 : 0.72),
            _white.withValues(alpha: 0.02),
          ],
          stops: const <double>[0.0, 0.78],
        ).createShader(bounds),
    );

    // 6) 色散：亮面两侧的极细冷暖边（uDispersion）。
    if (material.dispersion > 0.05) {
      final double dispersion = material.dispersion;
      canvas.drawPath(
        _segment(bounds.deflate(1.1), 0.03, 0.13),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = const Color(0xFF90E8FA).withValues(alpha: 0.16 * dispersion),
      );
      canvas.drawPath(
        _segment(bounds.deflate(2.4), 0.87, 0.97),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = const Color(0xFFE2B54E).withValues(alpha: 0.12 * dispersion),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LensRimPainter oldDelegate) {
    return oldDelegate.material != material ||
        oldDelegate.palette.isDark != palette.isDark ||
        oldDelegate.vertical != vertical ||
        oldDelegate.pose != pose;
  }
}
