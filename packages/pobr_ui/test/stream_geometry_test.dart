import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pobr_ui/pobr_ui.dart';

const double eps = 1e-6;

void expectOffset(Offset actual, double dx, double dy) {
  expect(actual.dx, closeTo(dx, eps));
  expect(actual.dy, closeTo(dy, eps));
}

void main() {
  group('画面居中（viewport 1000x1000，远程 1920x1080）', () {
    const Size viewport = Size(1000, 1000);
    const Size remote = Size(1920, 1080);
    final Rect rect = streamImageRect(viewport, remote);

    test('letterbox 矩形居中且等比', () {
      expect(rect.left, closeTo(0, eps));
      expect(rect.top, closeTo(218.75, eps));
      expect(rect.width, closeTo(1000, eps));
      expect(rect.height, closeTo(562.5, eps));
    });

    test('画面中心映射到被控端中心', () {
      expectOffset(mapPointerToRemote(const Offset(500, 500), viewport, rect, remote), 960, 540);
    });

    test('画面左上角与右下角映射到被控端边界', () {
      expectOffset(mapPointerToRemote(const Offset(0, 218.75), viewport, rect, remote), 0, 0);
      expectOffset(mapPointerToRemote(const Offset(1000, 781.25), viewport, rect, remote), 1920, 1080);
    });

    test('上下黑边夹到画面边界而不是算出负数', () {
      expectOffset(mapPointerToRemote(const Offset(500, 50), viewport, rect, remote), 960, 0);
      expectOffset(mapPointerToRemote(const Offset(500, 950), viewport, rect, remote), 960, 1080);
    });

    test('归一化映射与像素映射一致', () {
      expectOffset(
        mapPointerToRemoteUnit(const Offset(500, 500), viewport, rect, remote),
        0.5,
        0.5,
      );
    });
  });

  group('画面偏上（矩形 Rect.fromLTWH(120, 40, 800, 450)）', () {
    const Size viewport = Size(1000, 1000);
    const Size remote = Size(1920, 1080);
    const Rect rect = Rect.fromLTWH(120, 40, 800, 450);

    test('左上角 / 中心 / 右下角', () {
      expectOffset(mapPointerToRemote(const Offset(120, 40), viewport, rect, remote), 0, 0);
      expectOffset(mapPointerToRemote(const Offset(520, 265), viewport, rect, remote), 960, 540);
      expectOffset(mapPointerToRemote(const Offset(920, 490), viewport, rect, remote), 1920, 1080);
    });

    test('非对称位置按矩形自身推导（不假设居中）', () {
      expectOffset(mapPointerToRemote(const Offset(320, 377.5), viewport, rect, remote), 480, 810);
    });
  });

  group('画面缩小到 50%', () {
    const Size viewport = Size(1000, 1000);
    const Size remote = Size(1920, 1080);
    final Rect rect = streamImageRect(viewport, remote, scale: 0.5);

    test('缩放后矩形是铺满矩形的一半且仍居中', () {
      expect(rect.left, closeTo(250, eps));
      expect(rect.top, closeTo(359.375, eps));
      expect(rect.width, closeTo(500, eps));
      expect(rect.height, closeTo(281.25, eps));
    });

    test('缩小后中心与四分点映射正确', () {
      expectOffset(mapPointerToRemote(const Offset(500, 500), viewport, rect, remote), 960, 540);
      expectOffset(mapPointerToRemote(const Offset(250, 359.375), viewport, rect, remote), 0, 0);
      expectOffset(mapPointerToRemote(const Offset(375, 429.6875), viewport, rect, remote), 480, 270);
    });
  });

  group('横屏', () {
    test('横屏 viewport 与 2560x1440 远程正好铺满', () {
      const Size viewport = Size(1600, 900);
      const Size remote = Size(2560, 1440);
      final Rect rect = streamImageRect(viewport, remote);
      expect(rect, const Rect.fromLTWH(0, 0, 1600, 900));
      expectOffset(mapPointerToRemote(const Offset(800, 450), viewport, rect, remote), 1280, 720);
      expectOffset(mapPointerToRemote(const Offset(400, 225), viewport, rect, remote), 640, 360);
    });

    test('竖屏被控端放进横屏 viewport 时按左右黑边换算', () {
      const Size viewport = Size(1000, 500);
      const Size remote = Size(1080, 1920);
      final Rect rect = streamImageRect(viewport, remote);
      expect(rect.left, closeTo(359.375, eps));
      expect(rect.top, closeTo(0, eps));
      expect(rect.width, closeTo(281.25, eps));
      expect(rect.height, closeTo(500, eps));
      expectOffset(mapPointerToRemote(const Offset(500, 250), viewport, rect, remote), 540, 960);
      expectOffset(mapPointerToRemote(const Offset(359.375, 0), viewport, rect, remote), 0, 0);
      expectOffset(mapPointerToRemote(const Offset(640.625, 500), viewport, rect, remote), 1080, 1920);
    });
  });

  group('远程 1920x1080 与 1280x720 在同一 viewport 下换算', () {
    const Size viewport = Size(800, 600);

    test('1920x1080 的中心与四分点', () {
      const Size remote = Size(1920, 1080);
      final Rect rect = streamImageRect(viewport, remote);
      expect(rect.height, closeTo(450, eps));
      expectOffset(mapPointerToRemote(const Offset(400, 300), viewport, rect, remote), 960, 540);
      expectOffset(mapPointerToRemote(const Offset(200, 187.5), viewport, rect, remote), 480, 270);
    });

    test('1280x720 的中心与四分点（同一触摸点应得到不同远程像素）', () {
      const Size remote = Size(1280, 720);
      final Rect rect = streamImageRect(viewport, remote);
      expect(rect.height, closeTo(450, eps));
      expectOffset(mapPointerToRemote(const Offset(400, 300), viewport, rect, remote), 640, 360);
      expectOffset(mapPointerToRemote(const Offset(200, 187.5), viewport, rect, remote), 320, 180);
    });
  });

  group('退化与边界', () {
    test('远程尺寸无效时返回 Offset.zero', () {
      expectOffset(
        mapPointerToRemote(const Offset(10, 10), const Size(100, 100), const Rect.fromLTWH(0, 0, 50, 50), Size.zero),
        0,
        0,
      );
    });

    test('imageRect 为空时退化为把远程尺寸等比放进 viewport', () {
      expectOffset(
        mapPointerToRemote(const Offset(400, 300), const Size(800, 600), Rect.zero, const Size(1920, 1080)),
        960,
        540,
      );
    });

    test('viewport 为空时返回 Offset.zero 而不是除零', () {
      expectOffset(
        mapPointerToRemote(const Offset(1, 1), Size.zero, Rect.zero, const Size(1920, 1080)),
        0,
        0,
      );
    });

    test('矩形外坐标被夹到边界', () {
      final Rect rect = streamImageRect(const Size(800, 600), const Size(1920, 1080));
      expectOffset(mapPointerToRemote(const Offset(-50, -50), const Size(800, 600), rect, const Size(1920, 1080)), 0, 0);
      expectOffset(mapPointerToRemote(const Offset(900, 900), const Size(800, 600), rect, const Size(1920, 1080)), 1920, 1080);
    });

    test('isInsideImageRect 区分画面与黑边', () {
      const Rect rect = Rect.fromLTWH(0, 75, 800, 450);
      expect(isInsideImageRect(const Offset(400, 300), rect), isTrue);
      expect(isInsideImageRect(const Offset(400, 40), rect), isFalse);
      expect(isInsideImageRect(const Offset(400, 300), Rect.zero), isFalse);
    });
  });

  group('缩放平移约束', () {
    test('clampStreamPan 放大后可平移范围与不露白一致', () {
      expectOffset(clampStreamPan(const Offset(1000, -900), const Size(800, 600), const Size(1920, 1080), scale: 2), 400, -150);
      expectOffset(clampStreamPan(const Offset(100, 50), const Size(800, 600), const Size(1920, 1080), scale: 2), 100, 50);
      expectOffset(clampStreamPan(const Offset(300, 300), const Size(800, 600), const Size(1920, 1080)), 0, 0);
    });

    test('nextStreamScale 夹在 1 到 4 之间', () {
      expect(nextStreamScale(1, 2), closeTo(2, eps));
      expect(nextStreamScale(3, 2), closeTo(4, eps));
      expect(nextStreamScale(1, 0.1), closeTo(1, eps));
      expect(nextStreamScale(2, double.nan), closeTo(2, eps));
    });

    test('围绕中心放大时平移不变，围绕偏移焦点放大时平移反向补偿', () {
      expectOffset(
        scaleStreamPanAround(
          pan: Offset.zero,
          scale: 1,
          nextScale: 2,
          focal: const Offset(400, 300),
          viewport: const Size(800, 600),
          content: const Size(1920, 1080),
        ),
        0,
        0,
      );
      expectOffset(
        scaleStreamPanAround(
          pan: Offset.zero,
          scale: 1,
          nextScale: 2,
          focal: const Offset(600, 300),
          viewport: const Size(800, 600),
          content: const Size(1920, 1080),
        ),
        -200,
        0,
      );
    });
  });
}
