import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pobr_live/pobr_live.dart';
import 'package:pobr_ui/pobr_ui.dart';

/// 真实端到端测试：真实 Sunshine 配对 + 真实串流解码 + 输入转发。
///
/// 运行前要求：
/// 1) 被控端 Sunshine 以 PIN_STDIN 模式启动（命令行参数 -0），stdin 里备好 PIN；
/// 2) 环境变量 POBR_DEBUG_PIN 与被控端读到的 PIN 一致（本文件用 5338）；
/// 3) 已把 pobr_stream.dll 与 FFmpeg DLL 放到 exe 同目录。
///
/// 运行：flutter test integration_test/app_flow_test.dart -d windows
Future<void> waitUntil(
  WidgetTester tester,
  String label,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 60),
}) async {
  final DateTime deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (condition()) return;
    await tester.pump(const Duration(milliseconds: 120));
  }
  fail('等待超时：' + label);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    '真实配对 + 真实串流 + 输入转发',
    (WidgetTester tester) async {
      final LiveServices live = LiveServices(
        dataDirectory: Directory('E:\\POBR\\_e2e\\appdata_c'),
      );
      addTearDown(live.dispose);
      await tester.pumpWidget(
        PobrDesktopApp(
          services: live,
          homeBuilder: (_) => const DesktopShellPage(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));

      // 1) 主界面：左侧 Dock + 我的设备
      expect(find.text('我的设备'), findsWidgets);

      // 2) 点「快速启动」的虚线添加卡，进入添加被控端
      await tester.tap(
        find.byKey(const ValueKey<String>('devices-quick-start-add')),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('添加被控端'), findsWidgets);

      // 3) 填 IP / 端口并确认
      await tester.enterText(
        find.byKey(const ValueKey<String>('add-device-ip')),
        '127.0.0.1',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('add-device-port')),
        '47989',
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('确认'));
      await tester.pump(const Duration(milliseconds: 300));

      // 4) PIN 弹窗（POBR_DEBUG_PIN）
      await waitUntil(
        tester,
        'PIN 弹窗出现',
        () => find.text('使用以下PIN码连接被控端：').evaluate().isNotEmpty,
        timeout: const Duration(seconds: 30),
      );
      expect(find.text('5338'), findsOneWidget);
      debugPrint('[e2e] PIN 弹窗已显示 5338');

      // 5) 配对完成：弹窗关闭，设备列表出现「连接」按钮
      await waitUntil(
        tester,
        '配对完成',
        () => find.text('连接').evaluate().isNotEmpty,
        timeout: const Duration(seconds: 120),
      );
      debugPrint('[e2e] 配对完成，设备卡片已出现');

      // 6) 点连接，进入串流页并等待真实画面
      await tester.tap(find.text('连接').first);
      await tester.pump(const Duration(milliseconds: 400));
      await waitUntil(
        tester,
        '原生会话建立',
        () => live.frameSource != null,
        timeout: const Duration(seconds: 90),
      );
      final PobrFrameSource source = live.frameSource!;
      await waitUntil(
        tester,
        '首帧画面到达',
        () => source.frame.value != null,
        timeout: const Duration(seconds: 60),
      );
      debugPrint('[e2e] 首帧到达：' + source.frame.value!.width.toString() + 'x' + source.frame.value!.height.toString());

      // 7) 让画面持续一段时间，确认稳定出帧
      final DateTime windowEnd = DateTime.now().add(const Duration(seconds: 4));
      while (DateTime.now().isBefore(windowEnd)) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      final StreamStats stats = await live.stats();
      debugPrint(
        '[e2e] stats fps=' +
            stats.fps.toStringAsFixed(1) +
            ' latency=' +
            stats.latencyMs.toStringAsFixed(2) +
            ' codec=' +
            stats.codec,
      );
      expect(stats.fps, greaterThan(20));

      // 7b) 把 App 内实测到的那一帧写成 PNG，作为「画面确实出来了」的证据。
      final ui.Image frameImage = source.frame.value!;
      final ByteData? png = await frameImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (png != null) {
        final File shot = File('E:/POBR/_e2e/e2e_stream_frame.png');
        await shot.writeAsBytes(png.buffer.asUint8List(), flush: true);
        debugPrint('[e2e] 画面已保存：' + shot.path);
      }

      // 8) 输入转发不抛异常
      final PobrInputSink sink = live.inputSink!;
      sink.pointerMove(320, 240, referenceWidth: 1280, referenceHeight: 720);
      sink.pointerButton(1, true);
      sink.pointerButton(1, false);
      sink.scroll(1);
      sink.key(0x41, true, 0);
      sink.key(0x41, false, 0);
      await tester.pump(const Duration(milliseconds: 300));
      debugPrint('[e2e] 输入事件已发送');

      // 9) 断开
      await live.disconnect();
      await tester.pump(const Duration(milliseconds: 400));
      expect(live.frameSource, isNull);
      debugPrint('[e2e] 已断开，链路验证完成');
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}