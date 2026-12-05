# AGENT.md — PobR 实现说明（Alpha v0.0.115）

给后续会话/模型的工作交接文档。读完本文应能独立构建、联调与继续开发。

## 1. 目标与约束
- 用免费开源方案替代 UU 远程，界面用 Flutter 重绘。从 Alpha v0.0.115 起移动端主控的传输底座换成 CrossDesk（kunkundi/crossdesk，MiniRTC：ICE/SRTP，局域网直连与 IPv6 公网同一链路），Sunshine + Moonlight 保留为「兼容」路径与 Windows 主控端现状。
- 不包含：远程协助、无线副屏、账户、任何网易服务器相关功能与设置。
- 版本 Alpha v0.0.115；每次改版必须在本目录 changelog.md 追加条目；新增图标要登记到 icons.md。
- Beta v0.0.200 之前只做 Windows 与 Android。
- 从 Alpha v0.0.110 起：页面与操作逻辑按 UU 远程逆向规格重绘（规格见 E:\POBR\docs\uu-reverse.md），Windows 端单一客户端同时具备主控与被控能力；文件传输 / 终端 / 端口映射三个功能必须真实可用。

## 2. 目录结构
- E:\POBR\PobRemote_M —— 移动端 Flutter 工程（仅主控）。
- E:\POBR\PobRemote_C —— 电脑端 Flutter 工程（主控 + Sunshine 被控端设置）。
- E:\POBR\packages\pobr_core —— Dart 侧 GameStream 协议：配对（PairingManager 等价实现）、serverinfo/applist/launch/resume/quit/unpair。
- E:\POBR\packages\pobr_native —— dart:ffi 绑定与会话层（PobrStreamSession），把原生帧变成 ui.Image。
- E:\POBR\packages\pobr_live —— LiveServices：把配对、控制面、原生串流接到 UI 的 PobrServices 接口。
- E:\POBR\packages\pobr_ui —— 设计系统（SmoothRRect / LiquidGlass / 手绘图标 / PobrDock / PobrTheme）与全部页面。
- E:\POBR\packages\pobr_sunshine —— Sunshine 门户（47990）配置 API 与全量配置模型。
- E:\POBR\packages\pobr_peer —— 被控服务与主控客户端：文件传输（HTTP）、终端（WebSocket → powershell）、UPnP IGD 端口映射、局域网 UDP 发现；协议见 E:\POBR\docs\peer-api.md。
- E:\POBR\docs —— uu-reverse.md（UU 逆向规格与功能映射）、peer-api.md（peer 协议）。
- E:\POBR\_native\pobr_stream —— Windows 原生串流库（Moonlight Common C + FFmpeg 解码），产出 pobr_stream.dll。
- E:\POBR\_src —— 解包的上游源码（Sunshine、moonlight-android、moonlight-qt）与 mcc 工作副本，仅供查协议。
- E:\POBR\_ref —— 参考仓库：`crossdesk-mcp-root\crossdesk-mcp`（上游源码，mcp 分支）、`crossdesk_release`（发行版：win 便携宿主 + android APK；jniLibs 的 .so 即从此 APK 解出）。只读参考，不要在里面改代码。

## 3. 关键技术实现

### 3.1 配对（pobr_core/lib/src/pairing/pairing.dart）
- 走 HTTP 47989，不是 HTTPS：未配对客户端在 HTTPS 上会被 verify 回调拦成 401。
- 流程：getservercert（salt + clientcert）→ clientchallenge → serverchallengeresp → clientpairingsecret → pairchallenge。
- AES 密钥 = SHA256(salt 16B + PIN 的 UTF-8) 前 16 字节；加密用 AES-128-ECB 无填充，按块补齐。
- 证书签名字节 = X.509 签名 BIT STRING 去掉 unused-bits 字节，自行用最小 ASN.1 解析器提取。
- Sunshine 新版是异步 PIN：客户端 getservercert 会挂起，直到用户在 Sunshine 网页（或 PIN_STDIN 模式）批准；请求超时需 ≥5 分钟。
- 同一个 uniqueid 的残留会话会返回 409，必须换 uniqueid 重试。

### 3.2 控制面（pobr_core/lib/src/http/nv_http_client.dart）
- HTTPS 47984，SecurityContext 里带客户端证书与私钥；服务端证书用 badCertificateCallback 放行（自签）。
- launch 必须带 rikey / rikeyid / localAudioPlayMode / appid，返回 sessionUrl0 与 gamesession。
- 客户端证书重复登记会被 Sunshine 判为“未启用”而 401；修复方式是在 Sunshine 网页端删除重复设备。

### 3.3 原生串流（_native/pobr_stream）
- Limelight.h 的回调里，解码单元 bufferList 已含 Annex-B 起始码，直接拼接后喂 FFmpeg。
- 视频解码：avcodec H.264/HEVC 低延迟，输出 RGBA；原生维护 3 槽环形缓冲实现零拷贝取帧。
- 阶段/日志/断开不通过回调指针传字符串（Dart 回调是异步的，C 栈字符串会失效），改为原生事件队列 + Dart 轮询 pobr_stream_poll_event。
- 输入：LiSendMousePositionEvent / LiSendMouseButtonEvent / LiSendKeyboardEvent / LiSendUtf8TextEvent / LiSendScrollEvent。

### 3.4 UI（pobr_ui）
- PobrServices 抽象是唯一接缝：beginPairing / connect / disconnect / loadDevices / saveDevices / stats / loadControlledStatus + frameSource / inputSink。
- 串流页从 v0.0.113 起是 UU 式零顶栏：左侧常驻 HUD、右侧四项工具轨、右侧「操作」抽屉、底部键盘浮层；v0.0.114 抽屉改为根页＋显示/更多/自动隐藏子页，并新增三页操控指南。
- 串流画面、命中测试、坐标映射、双指手势必须统一使用同一个 `surfaceViewport`；键盘浮层打开时不能用整屏 `viewSize`（v0.0.113 的触控错位根因）。
- 双指手势分缩放与滚动：缩放写入 `_viewScale/_viewPan`，双指上下滑动调用 `scroll`；只允许单指绝对定位与左键拖动。
- 「鼠标指针」模式长按 600ms：先释放左键，再按下右键；松开只释放右键。`onPointerCancel` 必须清零触点并释放按键。
- Android 进入串流页用 `immersiveSticky` 收系统栏，离开恢复 edgeToEdge；系统返回用 `PopScope` 先 `disconnect()` 再放行路由。
- v0.0.115 起键盘浮层为三页：①系统键盘（拉起安卓输入法，确认后 `text` 直发）②快捷键（`stream_shortcuts.dart` 预制 Ctrl+C/V/S/A、Ctrl+Shift+Esc，真实发送）③完整键盘（`stream_keyboard_overlay.dart`，68 键基础 + 40 键扩展两板块，横向滑动/点按切换）。按键映射仍未接入，界面不得造假开关。
- 添加设备页默认「CrossDesk 局域网」（IP / 端口 / 6 位密码），可切「Sunshine 兼容」；`PobrDevice.password/transport` 随设备持久化。
- 所有圆角走 smoothBorderRadius(…, smoothing: 0.6)；玻璃组件走 LiquidGlass。
- **UI 文件一律 `import 'package:material_ui/material_ui.dart'`**，不要用 flutter/material.dart（否则 ThemeData 等类型与设计系统冲突）。

### 3.4b UU 界面基础层（pobr_ui/lib/src/uu，v0.0.115 界面重绘轮新增）
- 解包规格：`E:\POBR\docs\uu-apk-reverse.md`（APK 解包产物在 `E:\POBR\_src\uu449\`、`_src\uu449_res\`、`_src\uu449_jadx\`）。
- `uu_tokens.dart`：颜色逐条取自 APK `resources.arsc` 的 `color/*`（`aapt2 dump resources`），串流控制层色取真机实测；尺寸取 `dimen/*` 与实测换算。改色先查 `E:\POBR\_src\uu449_res\colors.txt`。
- `uu_assets.dart`：`UuAssets` 常量 + `UuAssetIcon`（`color` 走 `ColorFilter.mode(srcIn)` 染色，`invert` 走反色矩阵）。贴图在 `packages/pobr_ui/assets/uu/<模块>__<文件名>`，共 288 张；**与网易服务器/会员/支付/账号相关的 86 张已剔除，不要重新引入**（清单见 uu-apk-reverse.md 第 3 节）。
- `uu_kit.dart`：页面骨架与控件（`UuPageScaffold` / `UuPageHeader` / `UuCard` / `UuListRow` / `UuSwitch` / `UuSegmented` / `UuQuickTile` / `UuFeatureButton` / `UuSheet` / `UuTextButton` / `showUuToast`）。`UuPageHeader` 内置 `ValueKey('pobr-back-button')`，二级页不要再自己包返回键。
- `uu_keyboard_layout.dart`：**生成文件，不要手改**；用 `E:\POBR\tools\gen_uu_keyboard.ps1`（读 `_src\uu449\assets\fullkeyboard\*.json` + `tools\uu_keyboard_header.dart`）重新生成。键数：主键区 74 / 功能键 13 / 小键盘 14，合计 101。
- 键盘浮层第三页是「电脑键盘」，直接用这套原版阵列；浮层只占屏高 2/3（`stream_layout.dart` 的 `kStreamKeyboardRegionFactor`），上方 1/3 留给被控端画面，**不要**改成 `Positioned.fill`。
- 四种输入模式在 `stream_input_mode.dart`：屏幕触控 / 鼠标指针 / 平板触控 / 虚拟鼠标。平板触控走原生 `pobr_stream_send_touch`（mcc `LiSendTouchEvent`），能力位查 `pobr_stream_host_feature_flags`（bit 0x01）；被控端 Sunshine 需开 `native_pen_touch` 才会置位。CrossDesk 链路只有单点指针，`supportsMultiTouch` 恒为 false，界面必须如实提示，不要造假。
- 虚拟鼠标浮条在 `stream_virtual_mouse.dart`（指针 + 左键 / 滚轮 / 右键），手指落点只移动指针不注入点击。
- 改过 `PobrInputSink`（新增 `touch()` / `supportsMultiTouch` 带默认实现）后，实现类要用 `extends` 才能吃到默认实现（`implements` 会要求补全）。
- 移动端与串流控制层已全部改用这套组件；旧的 `mobile_lens_widgets.dart` / `mobile_surfaces.dart` / `mobile_widgets.dart` / `lens/kit` 仅桌面端与 Dock 还在用。
- 贴图是异步解码：截图测试必须先 `precacheImage`（见 `test/mobile_lens/_support.dart` 的 `precacheUuAssets`、`test/stream_ui/_support.dart` 的 `kStreamUuAssets`、`PobRemote_M/test/ui_v110_screenshots_test.dart` 的 `_uuPreloadAssets`），否则截图里图标是空的。
- 串流控制层固定深色 scrim，不跟随宿主浅/深主题：抽屉与工具轨的贴图一律染成 `UuTokens.scrimText`。
- 黑色线性贴图在浅色页染 `surfaces.text`、深色页 `invert: true`；彩色贴图（gallery、transfer_from_device、device_type_*、wallpaper_*）不要染色也不要反色。

### 3.5 被控服务（pobr_peer）
- 被控端在 PobRemote_C 里由 lib/peer_host.dart 的 LivePeerHost 内嵌启动 PeerServer：默认 0.0.0.0:47995、6 位访问码、共享根目录可配，设置页常规 tab 有「被控服务」卡可启停与查看状态。
- 文件传输：HTTP + 自写 multipart 解析 + PathGuard 防目录穿越；终端：WebSocket 帧协议驱动真实 powershell.exe（ConPTY 不可用时用管道）；端口映射：手写 SSDP/UPnP IGD 客户端（无网关时返回可读失败而不是抛异常）。
- 主控端通过 PobrScope 注入的 PeerClient 调用；Android 端见 PobRemote_M/lib/peer_bridge.dart。

### 3.6 液态玻璃 Dock（pobr_ui/lens）
- 移植 lens 设计系统的可拖动透镜：dock_lens.dart 用 ValueNotifier<LensPose> + AnimatedBuilder，每帧只重建透镜子树；lens_tokens.dart 存材质参数；lens_spring.dart 实现弹簧与果冻形变。
- 参数：折射 0.90、雾化 0.24、厚度随缩放（min(0.48×短边, 19×scale)）、7 次幂边缘高光、菲涅尔 0.04+0.96·(1−n.z)⁵、放大 1.35、弹簧 k=260 / c=17。加号绘制中心 = size 中心（C13）。
- **离屏截图里 BackdropFilter 完全不生效**（sigma 变化导出像素逐字节相同），验收玻璃效果必须用真实窗口截图（E:\POBR\_e2e\shot_window.ps1）。

### 3.7 Android 串流（pobr_live + _native/pobr_stream 的 POSIX 分支）
- 原生库在 Android 走 src/pobr_stream_posix.c + src/pobr_decode_android.c（AMediaCodec ByteBuffer 输出 + C 里 YUV→RGBA，不使用 Surface，因为 MuMu 上 `setPortMode ... DynamicANWBuffer failed w/ err -1010` 会让 Surface 永远拿不到 AImage）。
- 串流地址必须改写成客户端实际拨号地址：LiveServices.rewriteSessionUrlHost 把 launch 返回的 sessionUrl0 主机段替换为设备 IP（Sunshine 在 NAT 下会用自己的客户端源地址，客户端路由不到）。
- MuMu 模拟器访问宿主必须用 10.0.2.2：guest 的 127.0.0.1 只转发 TCP，控制流/视频/音频的 UDP（47998/47999/48000）不通。
- 走 decodeImageFromPixels 出 ui.Image，不走 Flutter texture（PobrFrameSource.textureId 恒为 null）。

### 3.8 CrossDesk 传输底座（pobr_live/crossdesk_session.dart + PobRemote_M 原生桥）
- Android 端直接复用 CrossDesk 发行 APK 里的 `lib/arm64-v8a/libcrossdesk_android.so`（放在 PobRemote_M/android/app/src/main/jniLibs/arm64-v8a）。JNI 按名字绑定 `cn.crossdesk.mobile.NativeSession`，这个类必须保持包名、类名与回调方法签名（`onNativeEvent/onNativeAudio/onNativeVideoFrame`）与上游一致；PobR 自己的逻辑都放在 `PobrCrossDeskBridge.java`（MethodChannel `pobr/crossdesk`：connect/pointer/button/scroll/key/text/mute/disconnect；事件推 status/connected/ended/videoSize/audio/stats/data）。MainActivity.kt 在 configureFlutterEngine 里注册该桥。
- 视频由 MediaCodec 解码到 Flutter 外部纹理（`TextureRegistry.SurfaceTextureEntry`），UI 用 `frameSource.textureId` + `videoSize` 渲染；音频由 `AudioPlayer`（AudioTrack 48k 单声道）播放；输入用上游 `RemoteAction` 协议（nPointer/nKey/nChord/nText/nControl）。
- 被控端是 CrossDesk Windows 便携版（`E:\POBR\_ref\crossdesk_release\win\CrossDesk.exe`，端口 52888，`data\config.ini` 已关服务安装提示）。它和 Sunshine 是两套互不相干的被控端。
- 音频由 `audio_capture` 控制动作开关（type=2）：宿主收到 a=1 才 `StartSpeakerCapturer`，日志会出现 `System audio capture started`；没有这一行就没有声音。宿主被强杀（taskkill）后采集控制器可能留下坏状态，重启 CrossDesk.exe 即恢复——先看宿主日志 `logs\crossdesk.log` 再怀疑客户端。
- Dart 侧测试入口：`CrossDeskSession.forTesting(channel)` + `debugHandleMethod`；`dispose()` 后迟到事件会被丢弃，`close()` 的收尾写入受 `_disposed` 守卫。
- 目前只有 Android 主控接了 CrossDesk；PobRemote_C 作为主控仍走 Sunshine/Moonlight（见 3.1–3.3）。

## 4. 构建

### 4.1 原生库（Windows）
- 命令：E:\POBR\_native\pobr_stream\build_win.cmd
- 依赖：VS2022（MSVC 14.44）、CMake+Ninja、FFmpeg shared（E:\POBR\_native\ffmpeg）、mcc 工作副本（E:\POBR\_src\mcc-pins\b618ef2）。
- 产物：E:\POBR\_native\pobr_stream\build-win\pobr_stream.dll 与 FFmpeg DLL。
- 把 pobr_stream.dll + avcodec/avutil/swscale 等 DLL 复制到 Flutter 的 exe 同目录即可被加载。

### 4.2 Flutter
- Windows：在 PobRemote_C 下 `flutter build windows --debug`（或 --release）；运行前确认 DLL 已在输出目录。
- Android：在 PobRemote_M 下 `flutter build apk --debug`。
- 环境：flutter 在 E:\POBR\flutter\bin\flutter.bat；PUB_CACHE=E:\POBR\.pub-cache。
- Android 必须装 NDK 28.2.13676358（Flutter 3.50 的 Gradle 插件对每个 app 工程强制要求 NDK，即使没有原生代码）：官方 android-ndk-r28c-windows.zip 解包后整目录放到 `E:\POBR\AndroidSdk\ndk\28.2.13676358`（目录名必须是版本号，根下必须有 source.properties 且 Pkg.Revision = 28.2.13676358）。新版 sdkmanager 的仓库里没有 ndk 包，`--install ndk;<ver>` 必然失败，只能离线装。

## 5. 联调
- 被控端：Sunshine 默认端口 47984/47989/47990/48010。自动化联调可用 PIN_STDIN 模式（sunshine.exe -0，stdin 喂 4 位 PIN）。
- 主控端：添加设备填 IP + 端口 47989 → 弹 PIN → 在被控端批准 → 连接 → 选应用启动。
- 环境变量 POBR_DEBUG_PIN=xxxx 可固定 PIN，仅用于联调。

## 6. 已知坑
- LensChoices 是多选胶囊：点另一项时 `onChange` 收到的集合同时含新旧两个值，必须取「与当前不同的那个」（抽屉用 `StreamControlDrawer.singleValue`，添加设备页用循环找 `tapped`）。直接 `next.contains(x)` 会让切换键在已选中时失效（v0.0.115 真机发现）。
- 条件表达式里的 `is` 只对子类型做类型提升：`services is PobrAudioControl ? services : null` 在 `PobrAudioControl` 不是 `PobrServices` 子类型时不会收窄，要先转成 `Object?` 再 `is`。
- 真机截图预览（ViewImage）是缩放过的（520 宽或 1080 宽），点击坐标必须按「真实宽 / 预览宽」换算；沉浸横屏下 uiautomator dump 抓不到 Flutter 节点，不要依赖它。
- adb server 会随每次 Bash 调用结束被回收：下一条命令前先 `adb get-state` 预热，并把点击与截图拆成两条命令。
- 键盘浮层打开后画面被压成顶部条带，`GestureDetector`、`Listener`、`streamImageRect`、`_viewport` 必须全部使用压缩后的 `surfaceViewport`；只改画面不改输入会整体垂直错位。
- 双指手势必须用 `focalPointDelta` 区分滚动和缩放，并设 8px / 3.5% 死区；否则轻微抖动会变成缩放，双指滚动永远不触发。
- 触摸 `PointerCancel` 不处理会留下被控端左键按下；`onPointerCancel` 要同时清触点、缩放态和按键。
- 系统返回若只依赖路由默认 pop，`dispose()` 不会断开串流；必须 `PopScope` → `_disconnect()`，并且放行 pop 前先设 `_allowPop`。
- 键盘键帽不要用 `⇧/⌫/⌘` 单字符，系统中文字体缺字形会显示空白；用「上档 / 退格 / Win」。
- 不要在 Dart 回调里直接读 C 传来的 char*（异步执行会悬垂）——已改事件队列。
- Sunshine 配置 POST /api/config 是整体覆盖写，必须 read-modify-write 并保留未知键。
- Windows 修改显示模式时 DM_PELSWIDTH 是 0x00080000；写成 0x00800000 会让所有模式返回 -2。
- 缺少 NDK 时 Android 构建报 `Android sdkmanager did not install NDK 28.2.13676358 into E:\POBR\AndroidSdk`，根因在 flutter_tools 的 forceNdkDownload，不要改 app/build.gradle.kts 去绕（AGP 仍会要 NDK）。
- RDP/会话切换会让 Sunshine 采集失败，联调请在本机控制台会话进行。
- Android 连 Windows 被控端时，控制流（UDP 47999）能连上但无画面，多半是视频 UDP 没通：先用 `adb shell nc -w 2 <host> 48010` 验证 TCP，再确认地址是 10.0.2.2 而不是 127.0.0.1。
- p/Invoke 截图（shot_window.ps1）偶尔抓到 181x32 的纯黑图，说明窗口矩形取错了（窗口刚启动/最小化）；重跑一次或先 ShowWindow + SetForegroundWindow。
- 内嵌被控服务与串流实验都会改桌面分辨率（Sunshine display prep），每次实验收尾跑 E:\POBR\_e2e\set_resolution.ps1 -Width 2560 -Height 1440 -Hz 240。
- 被控服务（pobr_peer）启动状态初值必须是 running=false；若写成 starting=true，PeerHost.start() 会因 `_snapshot.starting` 直接返回，端口永不监听（v0.0.110 实测踩到）。
- 文件传输页的「本机文件路径（发送用）」与「下载保存目录」必须是两个字段（key: transfer-local-path / transfer-save-path）：共用一个字段会让下载把文件当目录，抛 errno=183 且被 catch 吞掉。
- Android 解码偶发整屏偏绿：ByteBuffer 输出里 chroma 平面全 0（logcat 里 `avgU=0 avgV=0`，正常应为 128）。排查时先看 PobrStream 的 diag 行；不要在 UI 层做颜色补丁。
- Windows 端导航按 C18 定为 UU 式左侧栏（不用悬浮 Dock）；移动端才保留 lens 液态玻璃悬浮 Dock。改动前先确认目标端，别把两侧交互混用。
- Android 偶发绿屏的真正根因（v0.0.111 查清）：MediaCodec ByteBuffer 输出必须用 `AMediaCodecBufferInfo.offset/size` 定位帧，并按 `output format changed` 给出的 colorFormat 分支解析平面；MuMu 的软解对 1280x720 给的是 I420（0x13, chromaStride=640, chromaBytes=460800），按 NV12 读就会整屏饱和绿。色度平面均值 ≤8 视为缺失并丢帧请求 IDR。
- 同包内文件不能用 barrel 的 export：`package:pobr_ui/pobr_ui.dart` 里 export 了 `src/sunshine_ports.dart`，但 `lib/src/pages/*.dart`、`lib/src/desktop/*.dart` 仍要各自 `import '../sunshine_ports.dart';`，否则 build 报 "The getter 'PobrSunshinePorts' isn't defined"（analyze 也能看到，别只截末尾几行）。
- 检查 analyze 结果不要用 `| Select-Object -Last N`：error 行在列表最前，截尾会把真正的编译错误丢掉，只留 info。要 grep ' error ' 或看完整输出。
- Windows 端 `flutter build` 与 `flutter test` 必须用 E:\POBR\flutter\bin\flutter.bat（PATH 上的 flutter 是 flutter-ohos/Dart 3.12.2，会报 `Because pob_remote_c requires SDK version ^3.14.0`）。
- Sunshine 门户密码不要自己算哈希写 sunshine_state.json：不同分支的 salt/hash 组合对不上，正确做法是调用 `sunshine.exe --creds <user> <pass>` 让 Sunshine 自己写。
- 应用自动拉起 Sunshine 时端口必须跟着实例走：Sunshine 的 `port` 决定 HTTPS=port-5 / Web UI=port+1 / RTSP=port+11；写死 47989/47990 会让隔离实例（如 port=48989）显示错端口、PIN 区连不上。现在用 POBR_SUNSHINE_{HTTP,CONTROL,PORTAL}_PORT 三个环境变量覆盖。
