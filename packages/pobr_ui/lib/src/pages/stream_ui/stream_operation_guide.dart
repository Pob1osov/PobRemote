import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/lens/kit/lens_kit.dart';
import 'package:pobr_ui/src/theme.dart';

/// 会话内三页操控指南。
///
/// 版式与操作路径跟随 UU 远控 v4.49.0（更多 → 操控指南）：
/// 1/3 手势（按下拖动 / 双指放大 / 双指滚动）；
/// 2/3 右键操作模式；
/// 3/3 控制中心与按键映射说明。
/// 其中 PobR 已实现前两类，按键映射尚未接入，页面会如实标注。
class StreamOperationGuide extends StatefulWidget {
  const StreamOperationGuide({
    super.key,
    required this.onClose,
    this.initialPage = 0,
  });

  final VoidCallback onClose;
  final int initialPage;

  @override
  State<StreamOperationGuide> createState() => _StreamOperationGuideState();
}

class _StreamOperationGuideState extends State<StreamOperationGuide> {
  late int _page = widget.initialPage.clamp(0, 2);

  void _next() {
    if (_page >= 2) {
      widget.onClose();
      return;
    }
    setState(() => _page += 1);
  }

  void _previous() {
    if (_page <= 0) return;
    setState(() => _page -= 1);
  }

  @override
  Widget build(BuildContext context) {
    const LensKitTokens tokens = LensKitTokens.dark();
    return Theme(
      data: PobrTheme.dark,
      child: ColoredBox(
        key: const ValueKey<String>('stream-operation-guide'),
        color: const Color(0xE6000000),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 10, 28, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const SizedBox(width: 44),
                    Expanded(
                      child: Text(
                        switch (_page) {
                          0 => '鼠标模式手势操作',
                          1 => '右键操作模式',
                          _ => '控制中心与按键映射',
                        },
                        textAlign: TextAlign.center,
                        style: context.type.headlineSmall?.copyWith(
                          color: tokens.text,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    LensIconButton(
                      key: const ValueKey<String>('stream-guide-close'),
                      label: '关闭操控指南',
                      icon: LensGlyph.close,
                      onPress: widget.onClose,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: switch (_page) {
                    0 => _gesturePage(context, tokens),
                    1 => _rightClickPage(context, tokens),
                    _ => _controlCenterPage(context, tokens),
                  },
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (_page > 0) ...<Widget>[
                      LensIconButton(
                        key: const ValueKey<String>('stream-guide-prev'),
                        label: '上一页',
                        icon: LensGlyph.arrowRight,
                        onPress: _previous,
                      ),
                      const SizedBox(width: 18),
                    ],
                    SizedBox(
                      width: 220,
                      child: LensButton(
                        key: const ValueKey<String>('stream-guide-next'),
                        label: switch (_page) {
                          0 => '下一步 (1/3)',
                          1 => '下一步 (2/3)',
                          _ => '完成了 (3/3)',
                        },
                        expand: true,
                        onPress: _next,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _gesturePage(BuildContext context, LensKitTokens tokens) {
    return Column(
      children: <Widget>[
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              // 2244×1080 真机的逻辑宽度约 748，仍然足够三列并排；
              // 只有真正的窄屏（<560）才改为纵向堆叠。
              final bool narrow = constraints.maxWidth < 560;
              final List<Widget> steps = <Widget>[
                const _GestureStep(
                  kind: _GestureKind.drag,
                  title: '按下拖动',
                  detail: '单指按住并滑动',
                ),
                const _GestureStep(
                  kind: _GestureKind.pinch,
                  title: '双指放大',
                  detail: '双指开合缩放画面',
                ),
                const _GestureStep(
                  kind: _GestureKind.scroll,
                  title: '双指滚动',
                  detail: '双指上下滑动',
                ),
              ];
              if (narrow) {
                return Column(
                  children: <Widget>[
                    for (final Widget step in steps) Expanded(child: step),
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  for (final Widget step in steps) Expanded(child: step),
                ],
              );
            },
          ),
        ),
        Text(
          '画面黑边不接收触控；双指缩放后仍按实际画面矩形映射坐标。',
          textAlign: TextAlign.center,
          style: context.type.bodySmall?.copyWith(color: tokens.muted),
        ),
      ],
    );
  }

  Widget _rightClickPage(BuildContext context, LensKitTokens tokens) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool compact = constraints.maxHeight < 300;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: _GuideFeature(
                color: const Color(0xFF3D6FA8),
                title: '右键操作模式',
                detail:
                    '在「鼠标指针」模式下，长按画面约 0.6 秒后松开，'
                    '本次触摸会从主键切换为右键。',
                enabled: true,
                compact: compact,
              ),
            ),
            SizedBox(height: compact ? 8 : 16),
            Expanded(
              child: _GuideFeature(
                color: const Color(0xFF3F6D4C),
                title: '快捷操作键-2',
                detail: 'UU 原版标记为「敬请期待」，PobR 本版不提供假入口。',
                enabled: false,
                compact: compact,
              ),
            ),
            SizedBox(height: compact ? 8 : 16),
            Expanded(
              child: _GuideFeature(
                color: const Color(0xFF78552F),
                title: '快捷操作键-3',
                detail: 'UU 原版标记为「敬请期待」，PobR 本版不提供假入口。',
                enabled: false,
                compact: compact,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _controlCenterPage(BuildContext context, LensKitTokens tokens) {
    return Row(
      children: <Widget>[
        Expanded(
          flex: 3,
          child: CustomPaint(
            painter: const _ControlCenterSketchPainter(),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(width: 28),
        Expanded(
          flex: 4,
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '从右侧工具轨打开「操作」',
                  style: context.type.titleMedium?.copyWith(
                    color: tokens.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '可切换屏幕触控 / 鼠标指针、仅观看、显示参数和自动隐藏策略。',
                  style: context.type.bodyMedium?.copyWith(color: tokens.muted),
                ),
                const SizedBox(height: 18),
                Text(
                  '按键映射',
                  style: context.type.titleSmall?.copyWith(
                    color: tokens.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'UU 可在控制中心开启按键映射并使用云方案；PobR 尚未接入映射引擎，'
                  '本版仅在抽屉中保留说明，不展示不可用的开关。',
                  style: context.type.bodyMedium?.copyWith(color: tokens.muted),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

enum _GestureKind { drag, pinch, scroll }

class _GestureStep extends StatelessWidget {
  const _GestureStep({
    required this.kind,
    required this.title,
    required this.detail,
  });

  final _GestureKind kind;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens tokens = LensKitTokens.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: CustomPaint(
            painter: _GestureSketchPainter(kind),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: context.type.titleMedium?.copyWith(
            color: tokens.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: context.type.bodySmall?.copyWith(color: tokens.muted),
        ),
      ],
    );
  }
}

class _GestureSketchPainter extends CustomPainter {
  const _GestureSketchPainter(this.kind);

  final _GestureKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect panel = Rect.fromLTWH(
      size.width * 0.1,
      size.height * 0.12,
      size.width * 0.8,
      size.height * 0.76,
    );
    final RRect card = RRect.fromRectAndRadius(
      panel,
      const Radius.circular(14),
    );
    canvas.drawRRect(card, Paint()..color = const Color(0x66222A31));
    canvas.drawRRect(
      card,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x554E6474),
    );

    final Paint line = Paint()
      ..color = const Color(0xFFD9E6EE)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final Paint accent = Paint()..color = const Color(0xFF53C7F0);

    final Offset a = Offset(size.width * 0.34, size.height * 0.56);
    final Offset b = Offset(size.width * 0.66, size.height * 0.56);
    switch (kind) {
      case _GestureKind.drag:
        canvas.drawCircle(a, 8, accent);
        canvas.drawCircle(b, 6, Paint()..color = const Color(0xFFF5FAFD));
        canvas.drawLine(a, b, line);
        _arrow(canvas, b, const Offset(1, 0), line);
      case _GestureKind.pinch:
        canvas.drawCircle(a, 7, accent);
        canvas.drawCircle(b, 7, accent);
        canvas.drawLine(a, b, line);
        _arrow(canvas, a, const Offset(-1, 0), line);
        _arrow(canvas, b, const Offset(1, 0), line);
      case _GestureKind.scroll:
        canvas.drawCircle(a, 6, accent);
        canvas.drawCircle(b, 6, accent);
        final Offset top = Offset(size.width * 0.5, size.height * 0.34);
        final Offset bottom = Offset(size.width * 0.5, size.height * 0.72);
        canvas.drawLine(top, bottom, line);
        _arrow(canvas, top, const Offset(0, -1), line);
        _arrow(canvas, bottom, const Offset(0, 1), line);
    }
  }

  void _arrow(Canvas canvas, Offset from, Offset direction, Paint paint) {
    const double length = 14;
    const double wing = 6;
    final Offset end = from + direction * length;
    final Offset normal = Offset(-direction.dy, direction.dx);
    canvas.drawLine(from, end, paint);
    canvas.drawLine(end, end - direction * wing + normal * wing, paint);
    canvas.drawLine(end, end - direction * wing - normal * wing, paint);
  }

  @override
  bool shouldRepaint(covariant _GestureSketchPainter oldDelegate) =>
      oldDelegate.kind != kind;
}

class _GuideFeature extends StatelessWidget {
  const _GuideFeature({
    required this.color,
    required this.title,
    required this.detail,
    required this.enabled,
    this.compact = false,
  });

  final Color color;
  final String title;
  final String detail;
  final bool enabled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final LensKitTokens tokens = LensKitTokens.of(context);
    return Container(
      padding: compact
          ? const EdgeInsets.fromLTRB(14, 7, 14, 7)
          : const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: BoxDecoration(
        color: enabled
            ? color.withValues(alpha: 0.34)
            : const Color(0x3322282E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: enabled ? color.withValues(alpha: 0.75) : Colors.transparent,
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 5,
            height: compact ? 28 : 40,
            decoration: BoxDecoration(
              color: enabled ? color : const Color(0xFF56616A),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          SizedBox(width: compact ? 10 : 16),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      (compact
                              ? context.type.titleSmall
                              : context.type.titleMedium)
                          ?.copyWith(
                            color: tokens.text,
                            fontWeight: FontWeight.w700,
                          ),
                ),
                SizedBox(height: compact ? 2 : 4),
                Text(
                  detail,
                  maxLines: compact ? 2 : null,
                  overflow: compact ? TextOverflow.ellipsis : null,
                  style: context.type.bodySmall?.copyWith(color: tokens.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            enabled ? '可用' : '敬请期待',
            style: context.type.labelSmall?.copyWith(
              color: enabled ? const Color(0xFFAEE6FF) : tokens.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlCenterSketchPainter extends CustomPainter {
  const _ControlCenterSketchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Rect screen = Rect.fromLTWH(
      0,
      size.height * 0.08,
      size.width,
      size.height * 0.84,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(screen, const Radius.circular(16)),
      Paint()..color = const Color(0x55222A31),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(screen.deflate(1), const Radius.circular(15)),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x554E6474),
    );
    final double railX = size.width - 44;
    for (int i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(railX, size.height * (0.22 + i * 0.16)),
        10,
        Paint()
          ..color = i == 0 ? const Color(0xFF2875ED) : const Color(0x99AAB8C2),
      );
    }
    final Rect drawer = Rect.fromLTRB(
      size.width * 0.4,
      0,
      size.width - 54,
      size.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(drawer, const Radius.circular(16)),
      Paint()..color = const Color(0xE62E343A),
    );
    for (int i = 0; i < 4; i++) {
      final Rect row = Rect.fromLTWH(
        drawer.left + 16,
        28 + i * 46,
        drawer.width - 32,
        30,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(row, const Radius.circular(8)),
        Paint()..color = const Color(0xFF47505A),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ControlCenterSketchPainter oldDelegate) =>
      false;
}
