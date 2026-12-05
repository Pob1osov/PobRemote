# PobR Alpha v0.0.100 UI 实现报告

> 交付范围：Android 主控（`E:\POBR\PobRemote_M`）、Windows 主控 / 被控端（`E:\POBR\PobRemote_C`）、共享设计系统包 `E:\POBR\packages\pobr_ui`。
> 文案全部为中文；图标全部为 CustomPainter 手绘，未使用 Material Icons / emoji。

## 1. 新增文件（pobr_ui）

```
packages/pobr_ui/pubspec.yaml
packages/pobr_ui/analysis_options.yaml
packages/pobr_ui/lib/pobr_ui.dart              # barrel
packages/pobr_ui/lib/src/smooth_rrect.dart     # SmoothRRect / SmoothPanel / smoothBorderRadius
packages/pobr_ui/lib/src/theme.dart            # PobrColors / PobrPalette / PobrTheme
packages/pobr_ui/lib/src/background.dart       # 渐变 + 光斑背景
packages/pobr_ui/lib/src/liquid_glass.dart     # LiquidGlass / LiquidGlass.flat
packages/pobr_ui/lib/src/hand_drawn_icons.dart # 11 个手绘图标
packages/pobr_ui/lib/src/dock.dart             # PobrDock + AddDevice 按钮
packages/pobr_ui/lib/src/widgets.dart          # PrimaryButton / GlassButton / 输入框 / Chips / Section / EmptyState
packages/pobr_ui/lib/src/services.dart         # PobrServices / PairHandle / Demo 实现
packages/pobr_ui/lib/src/settings.dart         # PobrSettingsController
packages/pobr_ui/lib/src/device_store.dart     # PobrDeviceStore
packages/pobr_ui/lib/src/scope.dart            # PobrScope (InheritedWidget)
packages/pobr_ui/lib/src/validation.dart       # IPv4/IPv6 校验
packages/pobr_ui/lib/src/sunshine_section.dart # SunshineSettingsSection（接缝）
packages/pobr_ui/lib/src/apps.dart             # PobrMobileApp / PobrDesktopApp
packages/pobr_ui/lib/src/pages/add_device_page.dart
packages/pobr_ui/lib/src/pages/stream_page.dart
packages/pobr_ui/lib/src/pages/mobile_home_page.dart
packages/pobr_ui/lib/src/pages/mobile_settings_page.dart
packages/pobr_ui/lib/src/pages/desktop_shell_page.dart
packages/pobr_ui/lib/src/pages/desktop_settings_page.dart
packages/pobr_ui/tool/gen_icons.ps1            # 图标生成脚本
packages/pobr_ui/tool/capture_preview.ps1      # 预览截图脚本
packages/pobr_ui/tool/preview_desktop.png
packages/pobr_ui/tool/preview_desktop_screen.png
packages/pobr_ui/tool/preview_mobile.png
packages/pobr_ui/tool/preview_mobile_screen.png
```

修改文件：

```
PobRemote_M/pubspec.yaml                       # 增加 pobr_ui path 依赖
PobRemote_M/lib/main.dart                      # runApp(const PobrMobileApp())
PobRemote_M/test/widget_test.dart              # 6 个 widget 测试
PobRemote_M/android/app/build.gradle.kts       # namespace/applicationId = psn.pob.remote
PobRemote_M/android/app/src/main/AndroidManifest.xml  # android:label="PobR"
PobRemote_M/android/app/src/main/kotlin/psn/pob/remote/MainActivity.kt   # 新增（旧包目录已删除）
PobRemote_M/android/app/src/main/res/mipmap-*/ic_launcher.png            # 五档密度重生成
PobRemote_M/windows/runner/main.cpp            # 窗口标题 PobR
PobRemote_M/windows/runner/Runner.rc           # FileDescription/InternalName/ProductName = PobR
PobRemote_M/windows/runner/resources/app_icon.ico

PobRemote_C/pubspec.yaml
PobRemote_C/lib/main.dart                      # runApp(const PobDesktopApp())
PobRemote_C/test/widget_test.dart              # 5 个 widget 测试
PobRemote_C/windows/runner/main.cpp            # 1440x900、居中、标题 PobR
PobRemote_C/windows/runner/win32_window.h/.cpp # Create(center) + WM_GETMINMAXINFO 最小 1024x680
PobRemote_C/windows/runner/Runner.rc           # 应用名 PobR
PobRemote_C/windows/runner/resources/app_icon.ico
```

## 2. 设计系统要点

- **60% 平滑圆角**：`smoothBorderRadius(radius)` 返回 `SmoothBorderRadius(radius, smoothing: 0.6)`；`smoothRRectPath` 每角 3 段三次贝塞尔（侧翼曲线 + 圆弧），几何与 iOS/Material 官方连续圆角一致。所有卡片 / 按钮 / Dock / 弹窗 / 输入框都走这套裁切或 `SmoothPanel`。
- **液态玻璃** `LiquidGlass`：`BackdropFilter(blur: 24，可调)` + 饱和度矩阵 `ColorFiltered` + 半透明色叠加 + 上左下右 1px 渐变描边 + 内高光 + 柔和外阴影；`LiquidGlass.flat` 为列表项轻量变体（blur 12、无外阴影）。
- **主题** `PobrTheme.light/dark`：白灰底 + `#00C8C8` 青色主色，背景 3 个大圆形彩色光斑供玻璃折射；圆角尺度 12/18/24/32；中文用系统默认字体，无网络字体依赖。
- **手绘图标**：`PobrGlyph` 11 个（monitor/phone/plus/gear/back/more/power/keyboard/mouse/fullscreen/disconnect），2.2–2.6 圆头描边，带轻微偏移的双路径制造手绘感。
- **PobrDock**：Android 底部居中横排（显示器 / 加号 / 齿轮），Windows 左侧 16px 垂直居中（手机 / 加号 / 齿轮）；选中态白色高亮 + 内发光 + 青色小圆点；Dock 内无任何文字。
- **AddDevice 按钮**：56×56，SmoothPanel 圆角 18、`#35E2E2 → #00C8C8 → #00AFAF` 渐变、白色手绘加号、青色外发光 + 顶部玻璃高光。

## 3. 页面

Android（PobRemote_M）
- 设备页：玻璃设备卡（名称 / IP / 在线灰点 / 连接按钮）、空态大号手绘显示器 + “还没有添加设备” + “点击下方 + 添加被控端”、点击卡片进入串流页。
- 添加设备独立页：居中标题、左上角手绘 “<”、IP + 端口（默认 47989 数字键盘）、整宽确认按钮；非法 IP 只在输入框下方红字提示。
- PIN 弹窗：`barrierDismissible=false` + `PopScope(canPop: false)`，PIN 44px / w800 / 字距 10，仅“取消”可关闭。
- 设置页：设备名、画质、帧率、显示/声音、深色模式、关于（Alpha v0.0.100 / PobRemote）；不含任何被禁条目。
- 串流页：全屏黑底 + “正在连接…” 占位、可隐藏顶部浮层（设备名 / 延迟 / 断开）、底部虚拟键鼠占位。

Windows（PobRemote_C）
- 左侧悬浮 Dock；我的设备页含本机被控端状态卡（Sunshine 运行状态 / 端口 / 已配对客户端 / 刷新）、已配对设备列表。
- 添加被控端与 Android 同构（独立内容区 + 居中标题 + 左上返回 + PIN 弹窗）。
- 设置页两块：① 本机被控端（Sunshine）—— `SunshineSettingsSection` 接缝，未注入时显示“配置项由 Sunshine 服务读取”；② PobR 客户端设置（画质 / 帧率 / 语言 / 显示 / 声音 / 深色模式 / 版本）。
- 窗口：1440×900 居中（`Win32Window::Create(..., center=true)`），最小 1024×680（WM_GETMINMAXINFO + DPI 缩放），标题 PobR。

## 4. 图标

由 `E:\POBR\AgentFiles\POBR-iconALPHA.png`（1080×1080）用 System.Drawing 生成：
- Android `mipmap-mdpi…xxxhdpi`：48/72/96/144/192 px；
- Windows `app_icon.ico`：256(PNG) + 128(PNG) + 64/48/32/16(BMP 32bpp，含 AND mask)。

复现命令：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File E:\POBR\packages\pobr_ui\tool\gen_icons.ps1
```

## 5. 验收输出（真实）

```text
# E:\POBR\PobRemote_M
flutter analyze -> No issues found! (ran in 5.3s)
flutter test    -> 00:01 +6: All tests passed!

# E:\POBR\PobRemote_C
flutter analyze -> No issues found! (ran in 5.2s)
flutter test    -> 00:01 +5: All tests passed!

# 两工程 flutter build windows --debug
√ Built build\windows\x64\runner\Debug\pob_remote_c.exe
√ Built build\windows\x64\runner\Debug\pob_remote_m.exe
```

测试覆盖：Dock 三按钮存在且无文字、点加号进入添加设备页、非法 IP 不弹窗、合法 IP 弹 PIN 且点外部不关闭、串流页连接/断开、设置页禁用条目缺席、Sunshine 接缝区块存在。

界面预览：`tool/preview_desktop.png`、`tool/preview_mobile_screen.png`。

## 6. 关键代码片段

平滑圆角路径（每个角 3 段三次贝塞尔，smoothing = 0.6）：

```dart
const double kPobrSmoothing = 0.6;

Path smoothRRectPath(Rect rect, SmoothBorderRadius borderRadius) {
  final radius = _clampRadius(rect, borderRadius.radius);
  final smoothing = borderRadius.smoothing.clamp(0.0, 1.0);
  final allowedCut = math.min(rect.width, rect.height) / 2;
  final corners = <List<_Cubic>>[
    _cornerCubics(bl, tl, tr, radius, smoothing, allowedCut),
    _cornerCubics(tl, tr, br, radius, smoothing, allowedCut),
    _cornerCubics(tr, br, bl, radius, smoothing, allowedCut),
    _cornerCubics(br, bl, tl, radius, smoothing, allowedCut),
  ];
  final path = Path();
  final first = corners.first.first;
  path.moveTo(first.p0.dx, first.p0.dy);
  for (var i = 0; i < corners.length; i++) {
    for (final cubic in corners[i]) {
      path.cubicTo(cubic.p1.dx, cubic.p1.dy, cubic.p2.dx, cubic.p2.dy,
          cubic.p3.dx, cubic.p3.dy);
    }
    final next = corners[(i + 1) % corners.length].first.p0;
    path.lineTo(next.dx, next.dy);
  }
  return path..close();
}
```

不可外部关闭的 PIN 对话框：

```dart
showDialog<PobrDevice>(
  context: context,
  barrierDismissible: false, // 点遮罩不关闭
  builder: (_) => PairingDialog(handle: handle, host: host, port: port),
);

// PairingDialog.build
return PopScope(
  canPop: false, // 系统返回也不关闭
  child: Dialog(
    backgroundColor: const Color(0x00000000),
    child: LiquidGlass(
      key: const ValueKey<String>('pairing-pin-dialog'),
      width: 360,
      borderRadius: smoothBorderRadius(28),
      child: /* 标题 + PIN(44, w800, letterSpacing 10) + 取消 */,
    ),
  ),
);
```

AddDevice 按钮与 Dock 选中态（无文字，仅手绘图标）：

```dart
SmoothPanel(
  width: 56,
  height: 56,
  borderRadius: smoothBorderRadius(18),
  gradient: const LinearGradient(
    colors: <Color>[Color(0xFF35E2E2), PobrColors.primary, Color(0xFF00AFAF)],
  ),
  innerHighlight: true,
  shadows: <BoxShadow>[
    BoxShadow(color: PobrColors.primary.withValues(alpha: 0.45), blurRadius: 24, offset: Offset(0, 8)),
  ],
  child: const Center(
    child: HandDrawnIcon(PobrGlyph.plus, size: 26, color: Color(0xFFFFFFFF), strokeWidth: 2.8),
  ),
)
```

## 7. lead 需要实现的接口

```dart
abstract class PobrServices {
  Future<PairHandle> beginPairing(String host, int port);
  Future<StreamLaunch> connect(String host, int port, {required int appId});
  Future<void> disconnect();
  Future<List<PobrDevice>> loadDevices();
  Future<void> saveDevices(List<PobrDevice> devices);
  Future<StreamStats> stats();
  Future<ControlledStatus> loadControlledStatus(); // 默认返回“未运行”，Windows 需覆盖
}

abstract class PairHandle {
  String get pin;                 // 4 位 PIN，UI 直接展示
  Future<PobrDevice> get completed; // 配对成功返回设备
  Future<void> cancel();          // 幂等取消
}
```

注入方式：

```dart
runApp(PobrMobileApp(services: LiveServices(...)));            // Android
runApp(PobDesktopApp(
  services: LiveServices(...),
  sunshineBuilder: (context) => SunshineSettingsPanel(...),     // pobr_sunshine 接线点
));
```

其他可注入点：`PobrSettingsController`（持久化）、`PobrScope.of(context)`、`PobrDeviceStore`。
`SunshineSectionBuilder = Widget Function(BuildContext context)`，返回 null 时显示占位区块（key: `sunshine-settings-placeholder`）。

## 8. 已知限制 / 待接线

1. 设置项目前只在内存中（未引入 shared_preferences），lead 可用 `PobrSettingsController` 子类做持久化。
2. 串流画面为占位，原生画面需在 `StreamPage` 的 `_StreamSurface` 位置接入。
3. Demo 配对 6 秒后自动成功；真实 PIN 流程由 `LiveServices.beginPairing` 提供。
4. Android APK 未在本机构建（本次验收只要求 Windows debug 构建）；Android 配置已改好（applicationId / label / 图标 / 包路径）。
5. `PobrStatusChip` 等小型胶囊使用平滑圆角；开关轨道为 iOS 胶囊形（height/2）。
