import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../device_store.dart';
import '../hand_drawn_icons.dart';
import '../lens/kit/lens_kit.dart';
import '../phone_icon.dart';
import '../scope.dart';
import '../services.dart';
import '../theme.dart';
import 'desktop_common.dart';
import 'desktop_device_detail_view.dart';
import 'desktop_icons.dart';
import 'desktop_lens.dart';
import 'favorites_store.dart';

/// 收藏设备页：标题 + 右上「添加收藏设备」按钮 + 收藏列表 / 空状态。
///
/// v113：列表与空状态都包进 lens 玻璃面板，按钮换成 lens 玻璃胶囊；
/// 标题位置、按钮位置、空状态居中方式与文案保持不变。
class PobrDesktopFavoritesView extends StatelessWidget {
  const PobrDesktopFavoritesView({super.key, this.store});

  /// 收藏仓库；默认为全应用共享实例。
  final PobrFavoritesStore? store;

  PobrFavoritesStore get _store => store ?? PobrFavoritesStore.shared;

  @override
  Widget build(BuildContext context) {
    final PobrPalette palette = PobrPalette.of(context);
    final LensKitTokens k = pobrLensTokens(context);
    final PobrFavoritesStore favorites = _store;
    return AnimatedBuilder(
      animation: favorites,
      builder: (BuildContext context, Widget? _) {
        final List<PobrFavoriteDevice> items = favorites.favorites;
        final Widget header = _buildHeader(context, palette);
        final Widget emptyState = LensPanel(
          label: '收藏列表为空',
          motion: LensPanelMotion.none,
          padding: const EdgeInsets.fromLTRB(40, 36, 40, 36),
          tokens: k,
          child: _buildEmptyState(context, palette),
        );
        if (items.isEmpty) {
          // 标题贴顶；空状态在「剩余空间」里垂直居中（与 UU 收藏页一致）。
          return LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              if (!constraints.hasBoundedHeight) {
                return PobrDesktopBody(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      header,
                      const SizedBox(height: 24),
                      emptyState,
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(28, 18, 28, 36),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1080),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        header,
                        Expanded(
                          child: Center(child: emptyState),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        }
        return PobrDesktopBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              header,
              const SizedBox(height: 24),
              LensPanel(
                label: '收藏设备列表',
                motion: LensPanelMotion.none,
                padding: EdgeInsets.zero,
                tokens: k,
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < items.length; i++)
                      _buildRow(
                        context,
                        items[i],
                        isLast: i == items.length - 1,
                      ),
                  ],
                ),
              ),
              if (favorites.error != null) ...<Widget>[
                const SizedBox(height: 12),
                LensNotification(
                  title: '收藏列表读取失败',
                  description: favorites.error!,
                  tokens: k,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, PobrPalette palette) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            '收藏设备',
            style: context.type.displaySmall!.copyWith(
              letterSpacing: 0.2,
              color: palette.text,
            ),
          ),
        ),
        _OutlineButton(
          label: '添加收藏设备',
          buttonKey: const ValueKey<String>('favorites-add-button'),
          onTap: () => _addFavorite(context),
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context, PobrPalette palette) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SizedBox(
          width: 132,
          height: 118,
          child: CustomPaint(painter: _GiftPainter()),
        ),
        const SizedBox(height: 18),
        Text(
          '暂无收藏',
          style: context.type.headlineSmall!.copyWith(color: palette.text),
        ),
        const SizedBox(height: 10),
        Text(
          '把常用的设备加进收藏，下次连接一步就能打开。',
          style: context.type.bodySmall!.copyWith(height: 1.6, color: palette.faint),
        ),
      ],
    );
  }

  Widget _buildRow(
    BuildContext context,
    PobrFavoriteDevice device, {
    required bool isLast,
  }) {
    final PobrPalette palette = PobrPalette.of(context);
    return PobrDesktopRow(
      key: ValueKey<String>('favorite-row-' + device.id),
      title: device.name,
      subtitle: device.endpoint,
      leading: PobrPlatformBadge(
        glyph: device.isPhone ? null : PobrGlyph.monitor,
        child: device.isPhone
            ? PhoneDeviceIcon(inverted: PobrDark.isDark(context))
            : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          PobrInfoButton(onTap: () => _openDetail(context, device)),
          const SizedBox(width: 6),
          LensIconButton(
            label: '移除收藏',
            icon: LensGlyph.close,
            onPress: () => _store.remove(device.id),
            tokens: pobrLensTokens(context),
          ),
          const SizedBox(width: 4),
          PobrUiIcon(PobrGlyph.chevronRight, size: 16, color: palette.faint),
        ],
      ),
      onTap: () => _openDetail(context, device),
      showDivider: !isLast,
    );
  }

  void _openDetail(BuildContext context, PobrFavoriteDevice device) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => PobrDeviceDetailPage(
          name: device.name,
          host: device.host,
          port: device.port,
          phone: device.isPhone,
          favorites: _store,
        ),
      ),
    );
  }

  Future<void> _addFavorite(BuildContext context) async {
    final PobrFavoritesStore favorites = _store;
    final PobrDeviceStore devices = PobrScope.devicesOf(context);
    final String localName = PobrScope.settingsOf(context).deviceName.trim();
    final List<PobrFavoriteDevice> candidates = <PobrFavoriteDevice>[
      PobrFavoriteDevice(
        id: '127.0.0.1:47989',
        name: localName.isEmpty ? 'PobR 设备' : localName,
        host: '127.0.0.1',
        platform: 'pc',
        note: '本机',
      ),
      for (final PobrDevice device in devices.devices)
        PobrFavoriteDevice(
          id: device.host + ':' + device.port.toString(),
          name: device.name,
          host: device.host,
          port: device.port,
        ),
    ].where((PobrFavoriteDevice item) => !favorites.contains(item.id)).toList();

    final PobrFavoriteDevice? picked = await showDialog<PobrFavoriteDevice>(
      context: context,
      barrierColor: const Color(0x33000000),
      builder: (BuildContext dialogContext) {
        final PobrPalette palette = PobrPalette.of(dialogContext);
        final LensKitTokens k = pobrLensTokens(dialogContext);
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: PobrFlatCard(
            width: 400,
            radius: 16,
            glassOpacity: Theme.of(context).brightness == Brightness.dark ? 0.94 : 0.97,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '添加收藏设备',
                  style: context.type.titleSmall!.copyWith(color: palette.text),
                ),
                const SizedBox(height: 6),
                Text(
                  '从本机与已配对设备里选择一台加入收藏。',
                  style: context.type.bodySmall!.copyWith(
                    height: 1.5,
                    color: palette.faint,
                  ),
                ),
                const SizedBox(height: 12),
                if (candidates.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    child: Text(
                      '没有可添加的设备，先在「添加被控端」里配对一台设备。',
                      style: context.type.bodySmall!.copyWith(
                        height: 1.6,
                        color: palette.faint,
                      ),
                    ),
                  )
                else
                  for (final PobrFavoriteDevice candidate in candidates)
                    PobrDesktopRow(
                      title: candidate.name,
                      subtitle: candidate.endpoint,
                      leading: PobrPlatformBadge(
                        size: 30,
                        glyph: PobrGlyph.monitor,
                      ),
                      onTap: () => Navigator.of(dialogContext).pop(candidate),
                    ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: LensButton(
                    label: '取消',
                    onPress: () => Navigator.of(dialogContext).pop(),
                    tokens: k,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null) return;
    await favorites.add(picked);
  }
}

/// 右上角「添加收藏设备」：保留原 ValueKey，内容换成 lens 玻璃胶囊按钮。
class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.label,
    required this.onTap,
    this.buttonKey,
  });

  final String label;
  final VoidCallback onTap;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: buttonKey,
      child: LensButton(
        label: label,
        icon: LensGlyph.plus,
        onPress: onTap,
        tokens: pobrLensTokens(context),
      ),
    );
  }
}

/// 空状态的简笔礼物盒（浅蓝盒身 + 白星），对应 UU 收藏页的空状态插画。
class _GiftPainter extends CustomPainter {
  const _GiftPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint boxPaint = Paint()..color = PobrDesktopColors.giftBlue;
    final Paint lightPaint = Paint()..color = const Color(0xFFD7ECFF);
    final Paint whitePaint = Paint()..color = Colors.white;

    final double w = size.width;
    final double h = size.height;

    // 盒身
    final Rect body = Rect.fromLTWH(w * 0.18, h * 0.42, w * 0.64, h * 0.46);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(10)),
      boxPaint,
    );
    // 盒盖（略宽）
    final Rect lid = Rect.fromLTWH(w * 0.12, h * 0.32, w * 0.76, h * 0.16);
    canvas.drawRRect(
      RRect.fromRectAndRadius(lid, const Radius.circular(7)),
      lightPaint,
    );
    // 打开的斜盖
    final Path flap = Path()
      ..moveTo(w * 0.20, h * 0.32)
      ..lineTo(w * 0.30, h * 0.10)
      ..lineTo(w * 0.46, h * 0.06)
      ..lineTo(w * 0.44, h * 0.30)
      ..close();
    canvas.drawPath(flap, lightPaint);
    // 缎带
    final Paint ribbon = Paint()..color = const Color(0xFF9FD2FF);
    canvas.drawRect(Rect.fromLTWH(w * 0.47, h * 0.32, w * 0.06, h * 0.56), ribbon);

    // 白色五角星
    canvas.save();
    canvas.translate(w * 0.5, h * 0.66);
    canvas.drawPath(_starPath(w * 0.10), whitePaint);
    canvas.restore();
  }

  Path _starPath(double radius) {
    final Path path = Path();
    for (int i = 0; i < 10; i++) {
      final double r = i.isEven ? radius : radius * 0.45;
      final double angle = -math.pi / 2 + i * math.pi / 5;
      final Offset point = Offset(math.cos(angle) * r, math.sin(angle) * r);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _GiftPainter oldDelegate) => false;
}
