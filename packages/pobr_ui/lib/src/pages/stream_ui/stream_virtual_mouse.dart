import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/uu/uu_assets.dart';
import 'package:pobr_ui/src/uu/uu_tokens.dart';

/// 虚拟鼠标：屏幕上的鼠标指针 + 左键 / 滚轮 / 右键浮条。
///
/// 版式与原版远控的虚拟鼠标一致（APK `string/virtual_mouse` = 「虚拟鼠标」）：
/// 指针箭头画在画面上并跟随触点，三个按键在画面底部居中，按住左右键期间
/// 在画面上拖动会移动指针（等价于按住鼠标键拖拽）。
class StreamVirtualMouse extends StatelessWidget {
  const StreamVirtualMouse({
    super.key,
    required this.cursorU,
    required this.cursorV,
    required this.imageRect,
    required this.leftDown,
    required this.rightDown,
    required this.onLeftChanged,
    required this.onRightChanged,
    required this.onScroll,
  });

  /// 指针在画面里的归一化位置（0..1）。
  final double cursorU;
  final double cursorV;

  /// 画面在 viewport 里的实际显示矩形；为空时不画指针。
  final Rect imageRect;

  final bool leftDown;
  final bool rightDown;
  final ValueChanged<bool> onLeftChanged;
  final ValueChanged<bool> onRightChanged;
  final ValueChanged<int> onScroll;

  @override
  Widget build(BuildContext context) {
    if (imageRect.width <= 0 || imageRect.height <= 0) {
      return const SizedBox.shrink();
    }
    final double x = imageRect.left + cursorU * imageRect.width;
    final double y = imageRect.top + cursorV * imageRect.height;
    return Stack(
      children: <Widget>[
        Positioned(
          left: x - 2,
          top: y - 2,
          child: IgnorePointer(
            child: UuAssetIcon(
              UuAssets.cursorArrow,
              size: 22,
              color: UuTokens.scrimText,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 16,
          child: Center(
            child: _VirtualMouseBar(
              leftDown: leftDown,
              rightDown: rightDown,
              onLeftChanged: onLeftChanged,
              onRightChanged: onRightChanged,
              onScroll: onScroll,
            ),
          ),
        ),
      ],
    );
  }
}

class _VirtualMouseBar extends StatelessWidget {
  const _VirtualMouseBar({
    required this.leftDown,
    required this.rightDown,
    required this.onLeftChanged,
    required this.onRightChanged,
    required this.onScroll,
  });

  final bool leftDown;
  final bool rightDown;
  final ValueChanged<bool> onLeftChanged;
  final ValueChanged<bool> onRightChanged;
  final ValueChanged<int> onScroll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xE61E2226),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _MouseKey(
            label: '左键',
            asset: UuAssets.pointerLeft,
            down: leftDown,
            onChanged: onLeftChanged,
          ),
          const SizedBox(width: 6),
          _WheelKey(onScroll: onScroll),
          const SizedBox(width: 6),
          _MouseKey(
            label: '右键',
            asset: UuAssets.pointerRight,
            down: rightDown,
            onChanged: onRightChanged,
          ),
        ],
      ),
    );
  }
}

class _MouseKey extends StatelessWidget {
  const _MouseKey({
    required this.label,
    required this.asset,
    required this.down,
    required this.onChanged,
  });

  final String label;
  final String asset;
  final bool down;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: down,
      label: '鼠标$label',
      child: GestureDetector(
        key: ValueKey<String>('stream-virtual-$label'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => onChanged(true),
        onTapUp: (_) => onChanged(false),
        onTapCancel: () => onChanged(false),
        child: Container(
          width: 64,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: down ? UuTokens.brand : UuTokens.scrimKey,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              UuAssetIcon(
                asset,
                size: 20,
                color: UuTokens.scrimText,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.0,
                  color: UuTokens.scrimText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WheelKey extends StatelessWidget {
  const _WheelKey({required this.onScroll});

  final ValueChanged<int> onScroll;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '鼠标滚轮',
      child: GestureDetector(
        key: const ValueKey<String>('stream-virtual-滚轮'),
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (DragUpdateDetails details) {
          // 手指向下拖 = 向下滚；每 16 逻辑像素一格。
          if (details.delta.dy.abs() < 4) return;
          onScroll(details.delta.dy > 0 ? -1 : 1);
        },
        child: Container(
          width: 56,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: UuTokens.scrimKey,
            borderRadius: BorderRadius.circular(10),
          ),
          child: UuAssetIcon(
            UuAssets.pointerRoller,
            size: 24,
            color: UuTokens.scrimText,
          ),
        ),
      ),
    );
  }
}
