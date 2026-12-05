import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'hand_drawn_icons.dart';
import 'liquid_glass.dart';
import 'smooth_rrect.dart';
import 'theme.dart';

/// 全宽主按钮：主色渐变 + 同色外发光 + 平滑圆角。
class PrimaryButton extends StatefulWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.glyph,
    this.height = 54,
    this.expand = true,
    this.borderRadius = pobrRadiusMd,
  });

  final String label;
  final VoidCallback? onPressed;
  final PobrGlyph? glyph;
  final double height;
  final bool expand;
  final SmoothBorderRadius borderRadius;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final palette = PobrPalette.of(context);
    final radius = widget.borderRadius;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (widget.glyph != null) ...<Widget>[
          HandDrawnIcon(
            widget.glyph!,
            size: 20,
            color: const Color(0xFFFFFFFF).withValues(alpha: enabled ? 1 : 0.6),
            strokeWidth: 2.5,
          ),
          const SizedBox(width: 10),
        ],
        Text(
          widget.label,
          style: context.type.titleSmall!.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            height: 1.2,
            color: const Color(0xFFFFFFFF).withValues(alpha: enabled ? 1 : 0.62),
          ),
        ),
      ],
    );

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.976 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: SmoothPanel(
            borderRadius: radius,
            gradient: enabled
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      PobrColors.primaryLight,
                      PobrColors.primary,
                      PobrColors.primaryDeep,
                    ],
                    stops: <double>[0.0, 0.55, 1.0],
                  )
                : LinearGradient(
                    colors: <Color>[palette.faint, palette.faint],
                  ),
            borderGradient: enabled
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Color(0x66FFFFFF), Color(0x00FFFFFF)],
                  )
                : null,
            borderColor: enabled ? null : palette.glassBorderTop,
            borderWidth: 1,
            innerHighlight: true,
            shadows: enabled
                ? <BoxShadow>[
                    BoxShadow(
                      color: PobrColors.primary.withValues(alpha: 0.32),
                      blurRadius: 22,
                      spreadRadius: -6,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : const <BoxShadow>[],
            width: widget.expand ? double.infinity : null,
            child: SizedBox(
              height: widget.height,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 次按钮：轻量液态玻璃 + 手绘图标。
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    this.onPressed,
    this.glyph,
    this.height = 48,
    this.borderRadius = pobrRadiusMd,
  });

  final String label;
  final VoidCallback? onPressed;
  final PobrGlyph? glyph;
  final double height;
  final SmoothBorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    final enabled = onPressed != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: LiquidGlass.flat(
          borderRadius: borderRadius,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SizedBox(
            height: height,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (glyph != null) ...<Widget>[
                  HandDrawnIcon(
                    glyph!,
                    size: 18,
                    color: palette.text.withValues(alpha: enabled ? 0.9 : 0.4),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: context.type.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: palette.text.withValues(alpha: enabled ? 1 : 0.45),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 圆形玻璃图标按钮。
class PobrGlassIconButton extends StatelessWidget {
  const PobrGlassIconButton({
    super.key,
    required this.glyph,
    this.onPressed,
    this.size = 44,
    this.iconSize = 20,
    this.tint,
    this.color,
  });

  final PobrGlyph glyph;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final Color? tint;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    return MouseRegion(
      cursor: onPressed == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: LiquidGlass.flat(
          borderRadius: smoothBorderRadius(size / 2),
          tint: tint,
          padding: EdgeInsets.zero,
          width: size,
          height: size,
          child: Center(
            child: HandDrawnIcon(
              glyph,
              size: iconSize,
              color: color ?? palette.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// 返回按钮：左上角手绘 “<”。
class PobrBackButton extends StatelessWidget {
  const PobrBackButton({super.key, this.onPressed, this.size = 44});

  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return PobrGlassIconButton(
      glyph: PobrGlyph.back,
      onPressed: onPressed,
      size: size,
      iconSize: 19,
      key: const ValueKey<String>('pobr-back-button'),
    );
  }
}

/// 页面标题栏：标题居中，左侧返回按钮。
class PobrPageHeader extends StatelessWidget {
  const PobrPageHeader({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
    this.height = 56,
  });

  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    return SizedBox(
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          if (onBack != null)
            Align(
              alignment: Alignment.centerLeft,
              child: PobrBackButton(onPressed: onBack),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 60),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: context.type.titleLarge!.copyWith(
                height: 1.2,
                letterSpacing: 0.3,
                color: palette.text,
              ),
            ),
          ),
          if (trailing != null)
            Align(alignment: Alignment.centerRight, child: trailing!),
        ],
      ),
    );
  }
}

/// 液态玻璃输入框，错误提示显示在输入框下方（不弹窗）。
class PobrTextField extends StatefulWidget {
  const PobrTextField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.errorText,
    this.keyboardType,
    this.autofocus = false,
    this.onChanged,
    this.textInputAction,
    this.onSubmitted,
    this.obscureText = false,
    this.maxLength,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String? label;
  final String? hint;
  final String? errorText;
  final TextInputType? keyboardType;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final int? maxLength;

  /// 传给内部 TextField 的 key，便于测试直接输入。
  final Key? fieldKey;

  @override
  State<PobrTextField> createState() => _PobrTextFieldState();
}

class _PobrTextFieldState extends State<PobrTextField> {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocus);
  }

  void _handleFocus() {
    if (_focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocus);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (widget.label != null) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              widget.label!,
              style: context.type.bodyMedium!.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
                height: 1.2,
                color: palette.muted,
              ),
            ),
          ),
        ],
        Stack(
          children: <Widget>[
            LiquidGlass.flat(
              borderRadius: pobrRadiusMd,
              tint: _focused
                  ? Color.alphaBlend(
                      PobrColors.primary.withValues(alpha: 0.10),
                      palette.glassTint,
                    )
                  : null,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: SizedBox(
                height: 48,
                child: Center(
                  child: TextField(
                    key: widget.fieldKey,
                    controller: widget.controller,
                    focusNode: _focusNode,
                    keyboardType: widget.keyboardType,
                    autofocus: widget.autofocus,
                    onChanged: widget.onChanged,
                    textInputAction: widget.textInputAction,
                    onSubmitted: widget.onSubmitted,
                    obscureText: widget.obscureText,
                    maxLength: widget.maxLength,
                    style: context.type.titleSmall!.copyWith(
                      fontWeight: FontWeight.w500,
                      height: 1.25,
                      color: palette.text,
                    ),
                    cursorColor: PobrColors.primary,
                    cursorWidth: 1.6,
                    decoration: InputDecoration(
                      isDense: true,
                      counterText: '',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: widget.hint,
                      hintStyle: context.type.bodyLarge!.copyWith(
                        fontWeight: FontWeight.w400,
                        color: palette.faint,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _FieldBorderPainter(
                    color: hasError
                        ? palette.danger
                        : _focused
                            ? PobrColors.primary.withValues(alpha: 0.85)
                            : palette.glassBorderTop,
                    width: _focused ? 1.4 : 1,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 7),
            child: Text(
              widget.errorText!,
              style: context.type.bodySmall!.copyWith(
                fontWeight: FontWeight.w500,
                height: 1.25,
                color: palette.danger,
              ),
            ),
          ),
      ],
    );
  }
}

class _FieldBorderPainter extends CustomPainter {
  const _FieldBorderPainter({required this.color, required this.width});

  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final path = smoothRRectPath(
      (Offset.zero & size).deflate(width / 2),
      pobrRadiusMd,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_FieldBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.width != width;
}

/// 自绘开关。
class PobrSwitch extends StatelessWidget {
  const PobrSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 48,
    this.height = 28,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    final interactive = onChanged != null;
    final trackColor = value
        ? PobrColors.primary
        : Color.alphaBlend(palette.muted.withValues(alpha: 0.28), palette.glassTint)
            .withValues(alpha: 0.55);
    final thumb = height - 6;
    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: interactive ? () => onChanged!(!value) : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: trackColor,
            borderRadius: BorderRadius.circular(height / 2),
            boxShadow: value
                ? <BoxShadow>[
                    BoxShadow(
                      color: PobrColors.primary.withValues(alpha: 0.28),
                      blurRadius: 12,
                      spreadRadius: -3,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Container(
                width: thumb,
                height: thumb,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFFFF).withValues(alpha: interactive ? 1 : 0.7),
                  shape: BoxShape.circle,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: const Color(0xFF000000).withValues(alpha: 0.16),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 选项组（画质、帧率、语言等），选中项为主色实心。
class PobrChoiceChips<T> extends StatelessWidget {
  const PobrChoiceChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.labelOf,
    this.valueOf,
  });

  final List<T> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final String Function(T value) labelOf;
  final Object Function(T value)? valueOf;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final option in options)
          _PobrChoiceChip(
            key: ValueKey<String>('choice-${valueOf?.call(option) ?? option}'),
            label: labelOf(option),
            selected: option == selected,
            onTap: () => onSelected(option),
          ),
      ],
    );
  }
}

class _PobrChoiceChip extends StatelessWidget {
  const _PobrChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipPath(
          clipper: SmoothRRectClipper(borderRadius: smoothBorderRadius(12)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              // 深色下 glassTint 本身接近背景色，未选中项会只剩一圈描边；
              // 这里用一层白色薄膜（约 14%）补出圆角底色，保持与浅色一致的可读性。
              color: selected
                  ? PobrColors.primary
                  : palette.isDark
                      ? const Color(0x24FFFFFF)
                      : palette.glassTint.withValues(alpha: 0.55),
              border: Border.all(
                color: selected
                    ? PobrColors.primary
                    : palette.glassBorderTop.withValues(alpha: 0.9),
                width: 1,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              label,
              style: context.type.bodyMedium!.copyWith(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                height: 1.2,
                color: selected ? const Color(0xFFFFFFFF) : palette.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 小状态胶囊（在线 / 离线）。
class PobrStatusChip extends StatelessWidget {
  const PobrStatusChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final PobrGlyph? icon;

  @override
  Widget build(BuildContext context) {
    return SmoothPanel(
      borderRadius: smoothBorderRadius(10),
      color: color.withValues(alpha: 0.14),
      borderColor: color.withValues(alpha: 0.24),
      borderWidth: 1,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            HandDrawnIcon(icon!, size: 13, color: color, strokeWidth: 2.2),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: context.type.labelSmall!.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.1,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// 设置区块卡片。
class PobrSectionCard extends StatelessWidget {
  const PobrSectionCard({
    super.key,
    required this.title,
    this.subtitle,
    this.child,
    this.trailing,
    this.padding = const EdgeInsets.all(20),
  });

  final String title;
  final String? subtitle;
  final Widget? child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    return LiquidGlass(
      borderRadius: pobrRadiusLg,
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title,
                      style: context.type.titleSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        color: palette.text,
                      ),
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        style: context.type.bodySmall!.copyWith(
                          fontWeight: FontWeight.w400,
                          height: 1.35,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: 12),
                trailing!,
              ],
            ],
          ),
          if (child != null) ...<Widget>[
            const SizedBox(height: 16),
            child!,
          ],
        ],
      ),
    );
  }
}

/// 设置行：标题 + 说明 + 右侧控件。
class PobrSettingRow extends StatelessWidget {
  const PobrSettingRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.showDivider = false,
    this.padding = const EdgeInsets.symmetric(vertical: 10),
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showDivider;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    final row = Padding(
      padding: padding,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: context.type.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: palette.text,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: context.type.bodySmall!.copyWith(
                      fontWeight: FontWeight.w400,
                      height: 1.35,
                      color: palette.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 16),
            trailing!,
          ],
        ],
      ),
    );
    if (!showDivider) return row;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        row,
        Divider(height: 1, thickness: 1, color: palette.glassBorderTop.withValues(alpha: 0.7)),
      ],
    );
  }
}

/// 空状态：大号手绘插画 + 标题 + 提示。
class PobrEmptyState extends StatelessWidget {
  const PobrEmptyState({
    super.key,
    required this.title,
    required this.hint,
    this.glyph = PobrGlyph.monitor,
  });

  final String title;
  final String hint;
  final PobrGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final palette = PobrPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 188,
          height: 188,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              LiquidGlass.flat(
                borderRadius: smoothBorderRadius(94),
                tint: PobrColors.primary.withValues(alpha: 0.06),
                blur: 16,
                width: 188,
                height: 188,
                child: const SizedBox.expand(),
              ),
              CustomPaint(
                size: const Size(196, 196),
                painter: _OrbitPainter(
                  color: PobrColors.primary.withValues(alpha: palette.isDark ? 0.28 : 0.22),
                ),
              ),
              HandDrawnIcon(
                glyph,
                size: 104,
                color: palette.text.withValues(alpha: palette.isDark ? 0.82 : 0.72),
                strokeWidth: 2.2,
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        Text(
          title,
          style: context.type.headlineSmall!.copyWith(
            fontWeight: FontWeight.w700,
            height: 1.25,
            letterSpacing: 0.4,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          hint,
          textAlign: TextAlign.center,
          style: context.type.bodyMedium!.copyWith(
            fontWeight: FontWeight.w400,
            height: 1.45,
            color: palette.muted,
          ),
        ),
      ],
    );
  }
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = color;
    final path = Path()..addOval(Rect.fromCircle(center: center, radius: 90));
    const dash = 4.0;
    const gap = 7.0;
    final metric = path.computeMetrics().first;
    var distance = 0.0;
    while (distance < metric.length) {
      canvas.drawPath(
        metric.extractPath(distance, math.min(distance + dash, metric.length)),
        paint,
      );
      distance += dash + gap;
    }
    final dotPaint = Paint()..color = color.withValues(alpha: 0.9);
    for (final angle in <double>[-0.6, 2.2, 4.3]) {
      final point = center +
          Offset(math.cos(angle) * 90, math.sin(angle) * 90);
      canvas.drawCircle(point, 2.2, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) => oldDelegate.color != color;
}
