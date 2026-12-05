import 'package:flutter/widgets.dart';

import 'theme.dart';

/// 柔和渐变 + 三个大圆形彩色光斑，为液态玻璃提供折射内容。
class PobrBackground extends StatelessWidget {
  const PobrBackground({super.key, required this.child, this.showBlobs = true});

  final Widget child;
  final bool showBlobs;

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[palette.backgroundTop, palette.backgroundBottom],
            ),
          ),
        ),
        if (showBlobs) ...<Widget>[
          Positioned(
            top: -170,
            right: -120,
            child: _Glow(size: 480, color: palette.blobPrimary),
          ),
          Positioned(
            bottom: -150,
            left: -170,
            child: _Glow(size: 460, color: palette.blobSecondary),
          ),
          Positioned(
            top: 250,
            left: -200,
            child: _Glow(size: 420, color: palette.blobWarm),
          ),
        ],
        child,
      ],
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: <Color>[color, color.withValues(alpha: 0)],
              stops: const <double>[0.0, 1.0],
            ),
          ),
        ),
      ),
    );
  }
}
