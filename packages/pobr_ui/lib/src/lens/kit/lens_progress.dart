import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'lens_kit_tokens.dart';

/// 光导进度条：46 高轨道，液体渐变填充 + 光导纤维波纹 + 发光发射器。
class LensProgress extends StatefulWidget {
  const LensProgress({
    super.key,
    required this.label,
    required this.value,
    this.max = 100,
    this.completionColor,
    this.completeLabel = '已完成',
    this.wave = true,
    this.onComplete,
    this.tokens,
  });

  final String label;
  final double value;
  final double max;
  final Color? completionColor;
  final String completeLabel;
  final bool wave;
  final VoidCallback? onComplete;
  final LensKitTokens? tokens;

  @override
  State<LensProgress> createState() => _LensProgressState();
}

class _LensProgressState extends State<LensProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: LensKitTokens.wave,
  );

  double get _fraction =>
      widget.max <= 0 ? 0 : (widget.value / widget.max).clamp(0.0, 1.0);

  bool get _complete => widget.max > 0 && widget.value >= widget.max;

  @override
  void initState() {
    super.initState();
    if (widget.wave) {
      _wave.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant LensProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.wave && !_wave.isAnimating) {
      _wave.repeat();
    }
    if (!widget.wave && _wave.isAnimating) {
      _wave.stop();
    }
    final bool wasComplete =
        oldWidget.max > 0 && oldWidget.value >= oldWidget.max;
    if (!wasComplete && _complete) {
      final VoidCallback? done = widget.onComplete;
      if (done != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => done());
      }
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LensKitTokens t = LensKitTokens.of(context, override: widget.tokens);
    final Color completion = widget.completionColor ?? LensKitTokens.opticalGreen;
    final String readout =
        '${( _fraction * 100).round()}%${_complete ? ' · ${widget.completeLabel}' : ''}';
    return Semantics(
      container: true,
      label: widget.label,
      value: readout,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(widget.label, style: t.controlStyle.copyWith(fontWeight: FontWeight.w500)),
              ),
              const SizedBox(width: 16),
              Text(
                readout,
                style: t.controlStyle.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 46,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: _fraction),
              duration: LensKitTokens.indicator,
              curve: LensKitTokens.settle,
              builder: (BuildContext context, double animated, Widget? child) {
                return AnimatedBuilder(
                  animation: _wave,
                  builder: (BuildContext context, Widget? child) => CustomPaint(
                    painter: _ProgressPainter(
                      tokens: t,
                      fraction: animated,
                      completion: completion,
                      complete: _complete,
                      wave: widget.wave,
                      phase: _wave.value,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

class _ProgressPainter extends CustomPainter {
  _ProgressPainter({
    required this.tokens,
    required this.fraction,
    required this.completion,
    required this.complete,
    required this.wave,
    required this.phase,
  });

  final LensKitTokens tokens;
  final double fraction;
  final Color completion;
  final bool complete;
  final bool wave;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final double radius = size.height / 2;
    final RRect track =
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    if (complete) {
      canvas.drawRRect(
        track,
        Paint()
          ..color = completion.withValues(alpha: 0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawRRect(
      track,
      Paint()..color = tokens.surfaceSolid.withValues(alpha: 0.72),
    );
    canvas.drawRRect(
      track,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.black.withValues(alpha: 0.07),
            Colors.transparent,
            Colors.white.withValues(alpha: 0.4),
          ],
        ).createShader(track.outerRect),
    );
    canvas.drawRRect(
      track.deflate(0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = tokens.glassBorder,
    );

    final Rect fill = Rect.fromLTRB(
      4,
      4,
      math.max(6, 4 + (size.width - 8) * fraction),
      size.height - 4,
    );
    final RRect fillRRect =
        RRect.fromRectAndRadius(fill, Radius.circular(radius - 4));
    canvas.save();
    canvas.clipRRect(fillRRect);
    if (complete) {
      canvas.drawRect(fill, Paint()..color = completion);
    } else {
      canvas.drawRect(
        fill,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0x24A0ECFF),
              Color(0x88A9F0FF),
              Color(0xFFE4FCFF),
              Color(0x55B4F0FF),
              Color(0x3389DAEF),
            ],
            stops: <double>[0, 0.47, 0.5, 0.57, 1],
          ).createShader(fill),
      );
    }
    if (wave) {
      final Path fiber = Path();
      bool started = false;
      for (double x = -240; x <= size.width + 240; x += 16) {
        final double y =
            size.height / 2 + math.sin((x + phase * 240) / 34) * 4.2;
        if (!started) {
          fiber.moveTo(x, y);
          started = true;
        } else {
          fiber.lineTo(x, y);
        }
      }
      canvas.drawPath(
        fiber,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = LensKitTokens.fiber
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
      );
    }
    canvas.restore();

    final double emitterX = 4 + (size.width - 8) * fraction;
    final Color emitterGlow =
        complete ? completion : LensKitTokens.opticalLight;
    canvas.drawCircle(
      Offset(emitterX, size.height / 2),
      13,
      Paint()
        ..color = emitterGlow.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    final RRect emitter = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(emitterX, size.height / 2),
        width: 6,
        height: 14,
      ),
      const Radius.circular(3),
    );
    canvas.drawRRect(emitter, Paint()..color = const Color(0xFFEFFFFF));
  }

  @override
  bool shouldRepaint(covariant _ProgressPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.phase != phase ||
        oldDelegate.complete != complete ||
        oldDelegate.completion != completion ||
        oldDelegate.tokens != tokens;
  }
}
