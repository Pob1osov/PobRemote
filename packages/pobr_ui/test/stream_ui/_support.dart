import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pobr_ui/src/device_store.dart';
import 'package:pobr_ui/src/pages/stream_page.dart';
import 'package:pobr_ui/src/scope.dart';
import 'package:pobr_ui/src/services.dart';
import 'package:pobr_ui/src/settings.dart';
import 'package:pobr_ui/src/theme.dart';

/// 截图用的画布 key：包在 MaterialApp 外层。
const Key kStreamSceneKey = Key('stream-ui-scene');

/// 串流页画布：横屏 1600 x 720 逻辑像素（UU 远控页就是 1600 宽）。
const Size kStreamCanvas = Size(1600, 720);

/// 截图目录（v114 串流页控制层截图）。
const String kShotDirDefault = r'E:\POBR\_e2e\v114_stream_ui';

/// 中文字体：等线 Deng.ttf 同时覆盖中文、拉丁字母与数字。
const String kCjkFontPath = r'C:\Windows\Fonts\Deng.ttf';

/// 需要登记同一份字体的家族名（测试默认平台 Android，宿主是 Windows）。
const List<String> kCjkFamilies = <String>[
  'Microsoft YaHei UI',
  'Microsoft YaHei',
  'Noto Sans CJK SC',
  'Noto Sans SC',
  'Roboto',
  'monospace',
  'Consolas',
];

/// 固定测试画布尺寸（物理像素 = 逻辑 x2）。
void sizeStreamCanvas(WidgetTester tester, {Size logical = kStreamCanvas}) {
  tester.view.physicalSize = logical * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// 推进动画（不用 pumpAndSettle：部分组件有无限循环波纹动画）。
Future<void> settle([WidgetTester? tester]) async {
  if (tester == null) {
    return;
  }
  await tester.pump(const Duration(milliseconds: 320));
  await tester.pump(const Duration(milliseconds: 320));
}

/// 加载中文字体（文件缺失时跳过，测试仍可运行）。
Future<void> loadCjkFont() async {
  final File file = File(kCjkFontPath);
  if (!file.existsSync()) {
    return;
  }
  final Uint8List bytes = file.readAsBytesSync();
  for (final String family in kCjkFamilies) {
    final FontLoader loader = FontLoader(family);
    loader.addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

/// 把画布按 widget key 截成 PNG；目录默认 E:\POBR\_e2e\v113_stream_ui。
Future<File> capturePng(
  WidgetTester tester, {
  required String name,
  Key key = kStreamSceneKey,
  double pixelRatio = 2,
}) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(key));
  final ByteData? png = await tester.runAsync<ByteData?>(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    return data;
  });
  expect(png, isNotNull);
  final String dirPath =
      Platform.environment['POBR_E2E_DIR'] ?? kShotDirDefault;
  final Directory dir = Directory(dirPath);
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  final File file = File('${dir.path}${Platform.pathSeparator}$name.png');
  file.writeAsBytesSync(png!.buffer.asUint8List(), flush: true);
  expect(file.lengthSync(), greaterThan(1024));
  return file;
}

/// 假画面源：直接把一张 ui.Image 交给串流页，测试里就有「真实画面」。
class FakeStreamFrameSource implements PobrFrameSource {
  final ValueNotifier<ui.Image?> frames = ValueNotifier<ui.Image?>(null);

  final ValueNotifier<StreamStats> live = ValueNotifier<StreamStats>(
    const StreamStats(latencyMs: 8, fps: 59, bitrateMbps: 1.2, codec: 'HEVC'),
  );

  final ValueNotifier<String> state = ValueNotifier<String>('已连接');

  @override
  ValueListenable<ui.Image?> get frame => frames;

  @override
  ValueListenable<StreamStats> get liveStats => live;

  @override
  ValueListenable<String> get status => state;

  @override
  ValueListenable<ui.Size?>? get videoSize => null;

  @override
  int? get textureId => null;
}

/// 假输入通道：记下串流页真的发了哪些按键。
class FakeStreamInputSink implements PobrInputSink {
  final List<String> keys = <String>[];
  final List<String> buttons = <String>[];
  final List<Offset> moves = <Offset>[];
  final List<String> texts = <String>[];
  final List<String> touches = <String>[];
  int scrolls = 0;

  /// 测试里可改：模拟被控端是否支持多点触控。
  bool multiTouch = false;

  @override
  bool get supportsMultiTouch => multiTouch;

  @override
  bool touch(
    int eventType,
    int pointerId,
    double x,
    double y, {
    double pressure = 1.0,
  }) {
    if (!multiTouch) return false;
    touches.add('$eventType:$pointerId:${x.toStringAsFixed(3)}:${y.toStringAsFixed(3)}');
    return true;
  }

  @override
  void pointerMove(
    double x,
    double y, {
    required double referenceWidth,
    required double referenceHeight,
  }) {
    moves.add(Offset(x, y));
  }

  @override
  void pointerButton(int button, bool pressed) {
    buttons.add('$button:$pressed');
  }

  @override
  void scroll(int clicks) {
    scrolls += clicks;
  }

  @override
  void key(int keyCode, bool pressed, int modifiers) {
    keys.add('$keyCode:$pressed:$modifiers');
  }

  @override
  void text(String value) {
    texts.add(value);
  }
}

/// 假串流服务：连接立即成功、统计固定 59 fps / 1.2 Mbps / 8 ms。
class FakeStreamServices extends DemoServices implements PobrAudioControl {
  FakeStreamServices({super.devices});

  final List<bool> mutes = <bool>[];

  @override
  bool get muted => mutes.isNotEmpty && mutes.last;

  @override
  Future<void> setMuted(bool value) async => mutes.add(value);

  final FakeStreamFrameSource source = FakeStreamFrameSource();
  final FakeStreamInputSink sink = FakeStreamInputSink();
  final List<String> connects = <String>[];
  int disconnects = 0;

  @override
  Future<StreamLaunch> connect(
    String host,
    int port, {
    required int appId,
    String password = '',
    String transport = 'sunshine',
  }) async {
    connects.add('$host:$port');
    return const StreamLaunch(
      sessionId: 'fake-session',
      width: 1920,
      height: 1080,
      fps: 60,
    );
  }

  @override
  Future<void> disconnect() async {
    disconnects += 1;
  }

  @override
  Future<StreamStats> stats() async {
    return const StreamStats(
      latencyMs: 8,
      fps: 59,
      bitrateMbps: 1.2,
      codec: 'HEVC',
    );
  }

  @override
  PobrFrameSource get frameSource => source;

  @override
  PobrInputSink get inputSink => sink;
}

/// 页面测试壳。
class StreamHarness {
  StreamHarness({
    required this.services,
    required this.store,
    required this.device,
  });

  final FakeStreamServices services;
  final PobrDeviceStore store;
  final PobrDevice device;

  FakeStreamInputSink get sink => services.sink;
}

/// 串流控制层用到的 UU 原版贴图（预解码清单）。
const List<String> kStreamUuAssets = <String>[
  'assets/uu/app__ic_toolbar_control_center_24.png',
  'assets/uu/app__ic_toolbar_keyboard_24.png',
  'assets/uu/app__ic_toolbar_desktop_24.png',
  'assets/uu/app__ic_toolbar_expand_windows_24.png',
  'assets/uu/app__ic_toolbar_exit_remote_24.png',
  'assets/uu/app__ic_toolbar_rotation.png',
  'assets/uu/app__ic_toolbar_audio_on_24.png',
  'assets/uu/app__ic_toolbar_audio_off_24.png',
  'assets/uu/app__ic_toolbar_view_only_24.png',
  'assets/uu/app__ic_toolbar_gesture_guide.png',
  'assets/uu/app__ic_toolbar_display_24.png',
  'assets/uu/app__ic_toolbar_safety_24.png',
  'assets/uu/app__ic_toolbar_attachment_24.png',
  'assets/uu/app__ic_toolbar_more_24.png',
  'assets/uu/app__ic_toolbar_network_24.png',
  'assets/uu/app__ic_toolbar_hide_toolbar_24.png',
  'assets/uu/app__ic_toolbar_advanced_options.png',
  'assets/uu/app__ic_toolbar_vk_mode_24.png',
  'assets/uu/app__ic_arrow_right_16.png',
  'assets/uu/kmp_widget__ic_close_grey_16.png',
  'assets/uu/kmp_keyboard__ic_key_enter.webp',
  'assets/uu/kmp_keyboard__ic_key_del.webp',
  'assets/uu/kmp_keyboard__ic_key_window.webp',
  'assets/uu/kmp_keyboard__ic_key_top.webp',
  'assets/uu/kmp_keyboard__ic_key_bottom.webp',
  'assets/uu/kmp_keyboard__ic_key_left.webp',
  'assets/uu/kmp_keyboard__ic_key_right.webp',
];

/// 挂载真实的串流页：真主题 + PobrScope + 假服务。
Future<StreamHarness> pumpStreamPage(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
  bool withFrame = true,
  Size logical = kStreamCanvas,
}) async {
  sizeStreamCanvas(tester, logical: logical);
  final FakeStreamServices services = FakeStreamServices(
    devices: const <PobrDevice>[
      PobrDevice(id: 'demo', name: '客厅主机', host: '192.168.1.20', online: true),
    ],
  );
  if (withFrame) {
    final ui.Image image = await buildFakeDesktopImage(tester);
    services.source.frames.value = image;
    addTearDown(image.dispose);
  }
  final PobrDeviceStore store = PobrDeviceStore(services);
  await tester.runAsync<void>(() async {
    await store.load();
  });
  final PobrSettingsController settings = PobrSettingsController(
    deviceName: 'PobR 设备',
    darkMode: brightness == Brightness.dark,
  );
  final StreamHarness harness = StreamHarness(
    services: services,
    store: store,
    device: store.devices.first,
  );
  await tester.pumpWidget(
    RepaintBoundary(
      key: kStreamSceneKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark ? PobrTheme.dark : PobrTheme.light,
        home: PobrScope(
          services: services,
          settings: settings,
          devices: store,
          child: StreamPage(device: harness.device),
        ),
      ),
    ),
  );
  await tester.pump();
  await _precacheUuAssets(tester);
  await settle(tester);
  return harness;
}

Future<void> _precacheUuAssets(WidgetTester tester) async {
  final BuildContext context = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    for (final String asset in kStreamUuAssets) {
      await precacheImage(AssetImage(asset, package: 'pobr_ui'), context);
    }
  });
  await tester.pump();
}

/// 卸载页面：串流页有 1 秒会话计时器与 2.6 秒提示定时器，测试结束前要 dispose。
Future<void> unmountPage(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
}

/// 断言这次渲染没有溢出 / 布局异常。
void expectNoLayoutError(WidgetTester tester) {
  expect(tester.takeException(), isNull);
}

/// 造一张「被控端桌面」截图当串流画面用（1920 x 1080）。
Future<ui.Image> buildFakeDesktopImage(
  WidgetTester tester, {
  Size logical = const Size(1920, 1080),
}) async {
  final ui.Image? image = await tester.runAsync<ui.Image>(() async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder, Offset.zero & logical);
    paintFakeDesktop(canvas, logical);
    final ui.Picture picture = recorder.endRecording();
    final ui.Image rendered = await picture.toImage(
      logical.width.round(),
      logical.height.round(),
    );
    picture.dispose();
    return rendered;
  });
  return image!;
}

/// 画假桌面：渐变底 + 两个窗口 + 任务栏，全部用真中文字体。
void paintFakeDesktop(Canvas canvas, Size size) {
  final Rect full = Offset.zero & size;
  canvas.drawRect(
    full,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        <Color>[const Color(0xFF0B2030), const Color(0xFF133649)],
      ),
  );
  paintText(
    canvas,
    'PobR 远程桌面',
    const Offset(80, 60),
    size: 48,
    weight: FontWeight.w800,
  );
  paintText(
    canvas,
    '被控端 192.168.1.20 · 1920 × 1080 · 60 Hz · HEVC',
    const Offset(80, 128),
    size: 26,
    color: const Color(0xFF9EC3D8),
    weight: FontWeight.w500,
  );
  paintWindow(
    canvas,
    const Rect.fromLTWH(80, 220, 900, 520),
    '资源管理器',
    const <String>['此电脑', '桌面', '文档', '下载', '图片'],
  );
  paintWindow(
    canvas,
    const Rect.fromLTWH(1030, 260, 800, 470),
    '终端',
    const <String>[
      '> flutter test test/stream_ui',
      'All tests passed!',
      '> flutter analyze',
      'No issues found!',
    ],
  );
  canvas.drawRect(
    Rect.fromLTWH(0, size.height - 76, size.width, 76),
    Paint()..color = const Color(0xE6111820),
  );
  paintText(
    canvas,
    '开始    搜索    文件管理器    设置',
    Offset(72, size.height - 52),
    size: 24,
    color: const Color(0xFFB9D6E6),
    weight: FontWeight.w600,
  );
}

/// 画一个窗口卡片。
void paintWindow(Canvas canvas, Rect rect, String title, List<String> lines) {
  final RRect card = RRect.fromRectAndRadius(rect, const Radius.circular(18));
  canvas.drawRRect(card, Paint()..color = const Color(0xFF12212C));
  canvas.drawRRect(
    card,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0x334FB6E8),
  );
  paintText(
    canvas,
    title,
    Offset(rect.left + 28, rect.top + 24),
    size: 30,
    weight: FontWeight.w700,
  );
  double y = rect.top + 92;
  for (final String line in lines) {
    paintText(
      canvas,
      line,
      Offset(rect.left + 28, y),
      size: 24,
      color: const Color(0xFFA9C6DD),
      weight: FontWeight.w500,
    );
    y += 46;
  }
}

/// 用中文字体画一行文字。
void paintText(
  Canvas canvas,
  String text,
  Offset at, {
  double size = 24,
  Color color = const Color(0xFFF2F7FC),
  FontWeight weight = FontWeight.w600,
  double maxWidth = 1600,
}) {
  final TextPainter painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Microsoft YaHei UI',
        fontSize: size,
        color: color,
        fontWeight: weight,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);
  painter.paint(canvas, at);
  painter.dispose();
}
