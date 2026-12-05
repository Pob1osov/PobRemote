# pobr_live 与服务层接线报告

本次任务把 PobR 的真实服务层（Sunshine / Moonlight GameStream 协议）接进了两个 Flutter 应用，界面不再走 DemoServices。
负责范围：新建 `packages/pobr_live`；接线 `PobRemote_C`（Windows）与 `PobRemote_M`（Android）。
未修改 `pobr_core` / `pobr_native` / `pobr_sunshine` / `pobr_ui` 的任何源码。

---

## 1. 新增与修改的文件

### 新增：E:\POBR\packages\pobr_live

| 文件 | 作用 |
| --- | --- |
| `pubspec.yaml` | name: pobr_live，version: 0.0.100，sdk ^3.14.0；依赖 flutter + 四个 path 包（pobr_core / pobr_native / pobr_sunshine / pobr_ui） |
| `analysis_options.yaml` | 与 pobr_ui 一致：flutter_lints + exclude build/** |
| `lib/pobr_live.dart` | 包入口，导出下面 5 个 src 文件 |
| `lib/src/live_exception.dart` | `LiveServiceException implements Exception`，`toString()` 直接返回中文 message（界面的「连接失败」区域显示的正是 toString） |
| `lib/src/live_store.dart` | 本地持久化：identity.json / devices.json |
| `lib/src/live_pair_handle.dart` | `LivePairHandle implements PairHandle`（pin / status / failure / lastLog / cancel） |
| `lib/src/live_stream.dart` | 原生会话到 PobrFrameSource / PobrInputSink 的适配 + 统计换算 + 状态文案 |
| `lib/src/live_services.dart` | `LiveServices implements PobrServices`，575 行，核心实现 |
| `test/live_services_test.dart` | 20 个单测 |

### 修改：E:\POBR\PobRemote_C（Windows 主控 / 被控）

- `lib/main.dart`（重写，23 行）：注入 `LiveServices` 与顶部错误横幅。
- `lib/pair_notice_banner.dart`（新增）：监听 `LiveServices.lastError` 的顶部提示条（key `live-pair-notice`，10 秒自动隐藏）。
- `pubspec.yaml`：dependencies 里 `pobr_ui` 之后新增 `pobr_live: path: ../packages/pobr_live`。

### 修改：E:\POBR\PobRemote_M（Android 主控）

- `lib/main.dart`（重写，25 行）：先取应用私有目录，再注入 `LiveServices(dataDirectory: ...)`。
- `pubspec.yaml`：新增 `path_provider: ^2.1.5`（取 Android 私有目录）与 `pobr_live: path: ../packages/pobr_live`。

---

## 2. LiveServices 各方法的实现要点

### 持久化（live_store.dart）

- 目录：Windows 取 `%APPDATA%\PobR\`（`Platform.environment['APPDATA']`，取不到退系统临时目录）；Android 由上层 main.dart 用 path_provider 取到应用私有目录后经 `LiveStore(rootDirectory:)` 注入，包内只留 `HOME` / `XDG_DATA_HOME` / 临时目录兜底，保证取不到目录也不会崩。
- `identity.json`：`{version, uniqueId, deviceName, privateKeyPem, certificatePem}`。启动时 `loadOrCreateIdentity()` 读文件；没有或 PEM 解析失败（`ClientIdentity.fromPems` 抛异常）就 `ClientIdentity.generate()` 生成 RSA 2048 自签身份并立即落盘。
- 生成 RSA 密钥是同步的数百毫秒操作，`LiveServices` 用 `_identityLoad` 缓存 Future，避免并发重复生成。
- `devices.json`：`{version, devices: [{id,name,host,port,online}]}`。读的时候容错：坏 JSON / 字段缺失 / 类型不对返回空或跳过该条，port 越界回 47989，重复 id 去重。
- 写入用临时文件 + rename（`_writeJson`），避免写一半掉电留下坏文件。
- **这个包刻意不依赖 path_provider**：只要依赖图里出现任何 Flutter 插件，Windows 构建就会要求系统 Developer Mode 建符号链接；Windows 侧本来也用不到它，所以把「取目录」交给移动端注入，换来 Windows 构建可用（详见第 6 节）。

### beginPairing(host, port)

- 立刻生成 4 位 PIN（`generatePin` = `nextInt(9000) + 1000`，即 1000–9999，绝无前导 0）并返回 `LivePairHandle`，配对在后台跑（`unawaited(_runPairing(handle))`）。
- 同时会 `cancel()` 上一个还在跑的句柄，保证同一时刻只有一次配对。
- 后台流程：`_ensureIdentity()` → `PobHttpClient.pairing(host, port: port)`（**必须走 HTTP 47989 的 pairing 工厂**）→ `GameStreamPairing(identity, httpGet: transport.getBody, deviceName, uniqueId, logger)` → `pair(pin:, onStage: ...)`，`onStage` 转成中文阶段文案写进 `handle.status`（例如「正在等待被控端确认 PIN…」）。
- **requestTimeout 保持 pobr_core 默认的 6 分钟，没有缩短**：Sunshine 新版是门户输 PIN 的异步配对，`getservercert` 最长会挂 5 分钟。
- 成功：`_rememberPairedDevice` 把设备写进 devices.json（id 为 `live-<host>`，按 id 去重后追加），名字取 serverinfo 的 hostname，取不到用「被控端 <ip>」；然后 `handle.completeDevice(device)`。
- 失败：**不把 completed 以错误结束**（否则 UI 的 PairingDialog 没有 onError，会产生未捕获异步异常）。改为 `handle.failWith(中文原因)` + 写 `lastError` + 回调 `onPairingFailed`；`completed` 保持未完成，符合 PairHandle 文档里「取消后此 Future 不再完成」的契约。配对过程中的所有异常都在 `_runPairing` 内部收口。
    - `cancel()` 幂等；取消后迟到的完成/失败都会被忽略。

### 调试用固定 PIN（仅用于自动化联调）

- `beginPairing` 生成 PIN 时先看环境变量 `POBR_DEBUG_PIN`（`LiveServices.debugPinEnvironmentKey`）：存在且去掉空格后是 4 位纯数字就照用，否则随机生成。
- 公开入口：`LiveServices.debugPinFromEnvironment([Map<String,String>? environment])`，默认读 `Platform.environment`，方便测试注入。
- **仅用于自动化联调**：联调时让 app 与本机 Sunshine（PIN_STDIN 模式）用固定 PIN（例如 5338）完成真实配对；普通运行不要设置这个环境变量。

### connect(host, port, appId)

顺序（任何一步失败都转成中文 `LiveServiceException`）：

1. `_connecting` 互斥：重入直接抛「上一次连接还在进行，请稍候。」
2. `_teardownStreaming()` 清掉可能残留的旧会话。
3. **先判断原生串流能力**（`supported` = Windows 或构造参数覆盖），不支持就在触网之前抛「当前平台不支持原生串流…」——Android 上不会白跑到一半才失败。
4. `_ensureIdentity()` → 建 `NvHttpClient(host, identity, uniqueId, httpsPort: controlPortFor(port), httpPort: port)`。端口约定：设备端口 47989 是 HTTP 配对端口，控制面端口取 `port - 5`（47989 → 47984）。
5. `serverInfo()` → 若返回的 `HostInfo.httpsPort` 与推算值不同，用真实端口重建 `NvHttpClient`。
6. `appList()`；空列表抛「被控端没有可启动的应用，请先在 Sunshine 配置里添加应用。」
7. **appId 兜底**：界面 StreamPage 固定传 `appId: 1`，但 Sunshine 的应用 id 是配置生成的（本机实测 Desktop = 881448767）。所以在 appList 里找同 id，找不到就用 `apps.first`——界面不需要改。
8. 先 `PobrStreamSession()` 把原生解码器准备好（没 DLL 会在这里抛「原生串流库不可用」），再 `client.quit()` 一次并吞掉异常，避免「An app is already running on the host」。
9. `launch(appId, width: 1280, height: 720, fps: 60)` → 用返回的 `sessionUrl / riKey / riKeyIv` 调 `session.start(...)`，同时把 `serverInfo` 的 `appVersion` 与 `serverCodecModeSupport` 传进去，host 用设备 IP。
10. 成功才创建 `LiveFrameSource` / `LiveInputSink` 并返回 `StreamLaunch(sessionId: 'live-<host>-<毫秒时间戳>', 1280, 720, 60)`；start 失败会 `session.dispose()` 再 `quit()`，不留悬挂会话。

### frameSource / inputSink

- 未连接时都返回 null（默认实现）。连接后返回同一个会话的适配器。
- `LiveFrameSource`（live_stream.dart）：`frame` 直接透传 `session.image`；`liveStats` 和 `status` 是自建的 ValueNotifier，监听原生层的 image / stats / measuredFps / stage / log / terminated 后重新计算。
- 统计节流 500ms 且值不变就不通知，避免每帧刷 UI。
- 状态文案由一个纯函数 `describeStreamStatus({terminated, stage, log, hasFrame, frameWidth, frameHeight})` 合成，优先级：被终止（「串流已断开：<原因>」）> 已有画面（「串流中 1920×1080」）> 原生阶段 > 原生日志 > 「已连接，正在等待画面…」。这个函数是公开的，单测直接覆盖它，不需要 DLL。
- `detach()` 只移除监听、**不销毁通知器**：StreamPage 在 dispose 阶段还会 `removeListener`，销毁了会在 debug 下断言失败。
- `LiveInputSink`：pointerMove → `sendMousePosition(x, y, refW, refH)`（参考宽高非正时忽略）、pointerButton → `sendMouseButton`、scroll → `sendScroll`、key → `sendKey(..., modifiers:)`、text → `sendText`。

### stats()

- `streamStatsFromSession`：latencyMs = `stats.lastDecodeMs.round()`（用最近一帧解码耗时近似）、fps = `session.measuredFps.value` 取整、codec = `codecNameFor(stats.videoFormat)`（0x0100/0x0200 → HEVC，0x0400/0x0800 → AV1，其余 H264）、bitrateMbps 固定 0（原生层不上报码率）。
- 未连接时返回 `const StreamStats()`。

### disconnect()

- `_teardownStreaming(quitHost: true)`：清空字段 → `source.detach()` → `session.stop()`（**不 dispose**，见上）→ `client.quit()`（异常只 debugPrint）→ 清 lastError 之外的连接态。

### loadControlledStatus()

- 非 Windows 直接返回默认值（false / 47989 / 0）。
- Windows：`SunshineClient.local('', '', requestTimeout: 3s)` 后只用 `isRunning()`（GET /api/configLocale，不看认证）探测 47990 是否在跑——**没有门户口令时绝不假设能登录**。
- 在跑就报 `sunshineRunning: true, port: 47989, pairedClients: 0`，版本号再 try `getConfig()` 取（本机没建门户账号时会抛 SunshineNotConfiguredException，此时版本留空）；finally `close()`。
- 任何异常都返回默认值，绝不抛。

### 配对语义（Lead 追加的硬需求）

1. **只配对一次，之后复用同一份证书**：证书、私钥、uniqueId 全部持久化（identity.json），每次 connect 先读文件复用。Sunshine 每成功配对一次就往 named_devices 追加一条，同一张客户端证书出现两条会直接被 TLS 拒成 401（TLS: Client certificate identity is not enabled）。
2. **连接前用已有证书 HTTPS 探测 serverinfo**，成功就直接连，不重新配对；只有 401 / 连不上才需要走 beginPairing。
3. **配对成功但紧接着 serverinfo 仍 401** → 判定为被控端有重复客户端记录：`LiveServices.duplicateClientMessage`（「被控端存在重复的客户端记录，请在 Sunshine 网页端删除旧设备后重试。」）会同时写进 `lastError` 与 `handle.status`，桌面端顶部横幅立刻显示；connect 侧对应文案是 `_unauthorizedMessage`（先提示去配对，再解释可能是重复记录）。**不做无限重试配对**。
- 另外 409 换过 uniqueId 的情况，会把新 uniqueId 回写 identity.json，保证下次启动还认得出来。

---

## 3. Android 降级策略

1. **纯 Dart 判定，不碰 DLL**：`supported` 在 connect 一开始就检查（Windows，或被 `nativeStreamingEnabled` 覆盖），不是 Windows 就在触网之前抛中文 `LiveServiceException`：「当前平台不支持原生串流：pobr_stream 只有 Windows (x64) 版本，请在 Windows 主控端发起串流。」界面的「连接失败」区域会原样显示这句话（exception 的 toString 就是 message），不崩、不卡在加载态。
2. 即使绕过上面那道判断，`PobrStreamSession()` 构造也会在离屏平台抛 UnsupportedError / 找不到 DLL 抛 StateError，`_createSession` 把它包成「原生串流库不可用：…」，同样不会泄漏成未捕获异常。
3. `frameSource` / `inputSink` 未连接时为 null，StreamPage 已按 null 做了处理（没有画面源就显示状态文案），Android 上不会出现空指针。
4. `loadControlledStatus()` 在非 Windows 上直接返回默认值，不尝试连 127.0.0.1:47990。
5. Android 的数据目录由 main.dart 用 path_provider 取 `getApplicationSupportDirectory()` 再拼 `PobR` 注入；取目录失败只 debugPrint 并退回默认目录，不阻断启动。
6. 单测里用 `LiveServices(nativeStreamingEnabled: false)` 模拟 Android，覆盖「connect 抛中文异常 + disconnect/stats/loadControlledStatus 正常」这条路径（在 Windows 上也能跑，不需要真机）。

---

## 4. 两个 App 的接线

### PobRemote_C（Windows）

`main.dart` 现在等价于：

```dart
void main() {
  final LiveServices services = LiveServices();
  runApp(PobrDesktopApp(
    services: services,
    homeBuilder: (context) => PairNoticeBanner(
      services: services,
      child: const DesktopShellPage(),
    ),
  ));
}
```

- 设置页「本机被控端（Sunshine）」区块由 pobr_ui 自己的真实面板渲染（我不再传 sunshineBuilder，之前那版临时 SunshinePanel 已删除）。
- `PairNoticeBanner` 是唯一新增的外壳件：监听 `LiveServices.lastError`，有内容就在顶部盖一条深色提示条（key `live-pair-notice`），10 秒后自动消失，可手动关。用于把后台配对失败（含重复证书提示）显示出来，因为 PairingDialog 本身没有错误渲染。

### PobRemote_M（Android）

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Directory? dataDirectory;
  try {
    final Directory support = await getApplicationSupportDirectory();
    dataDirectory = Directory(support.path + Platform.pathSeparator + LiveStore.folderName);
  } catch (error) {
    debugPrint('获取应用私有目录失败，改用默认目录：$error');
  }
  runApp(PobrMobileApp(services: LiveServices(dataDirectory: dataDirectory)));
}
```

- 设备列表、证书都落在应用私有目录 `<ApplicationSupport>/PobR/`。

---

## 5. 验证结果（全部本机实测）

| 检查 | 目录 | 结果 |
| --- | --- | --- |
| flutter pub get | packages\pobr_live | exit 0 |
| flutter analyze | packages\pobr_live | **No issues found!** |
| flutter test | packages\pobr_live | **All tests passed!（20 条）** |
| flutter analyze | PobRemote_C | **No issues found!** |
| flutter test | PobRemote_C | **All tests passed!（5 条）** |
| flutter build windows --debug | PobRemote_C | **成功**：√ Built build\windows\x64\runner\Debug\pob_remote_c.exe |
| flutter analyze | PobRemote_M | **No issues found!** |
| flutter test | PobRemote_M | **All tests passed!（6 条）**（lead 已把旧文案断言改好） |
| flutter build apk --debug | PobRemote_M | **成功**（96 秒，`FLUTTER_EXIT=0`）。前三次失败均非代码问题：① Gradle wrapper 下载 PKIX（已绕过）；② 本机 Android SDK 缺 NDK 28.2.13676358（由 lead 离线安装，见第 6 节第 4 条）；③ 第三次构建进程在 25% 处被会话重置连带杀掉（日志无错误，见第 6 节第 5 条）。产物见第 6 节第 6 条 |

20 条单测覆盖：PIN 必为 4 位数字（300 次抽样 + 范围 1000–9999）、同种子可复现、POBR_DEBUG_PIN 固定 PIN（合法采用 / 非法忽略）、端口换算（47989→47984、其它 −5、≤5 原样）、设备列表 JSON 往返 / 容错 / 坏文件、身份持久化（两次读取拿到同一证书与 uniqueId）、Android 降级（connect 抛含「不支持原生串流」的中文异常，disconnect / stats / loadControlledStatus 不抛）、配对句柄（PIN 4 位、cancel 幂等、失败不经 completed 抛异常）、编码映射与阶段文案、串流状态文案 5 例。

---

## 6. 环境限制与已绕过的问题

1. **Windows 构建曾被 Developer Mode 卡住**：pobr_live 早期依赖 path_provider（Flutter 插件），flutter_tools 会为 windows 平台建 `windows/flutter/ephemeral/.plugin_symlinks`，本机未开 Developer Mode（ERROR_PRIVILEGE_NOT_HELD 1314）→ pub get / build 都直接退出。当前进程不是管理员，无法改 HKLM 里的 AppModelUnlock，也没有擅自改系统设置。**解决办法是去掉插件的依赖关系**：pobr_live 改为零插件依赖，目录由移动端注入；之后 PobRemote_C 的 `flutter build windows --debug` 恢复正常。
2. **Android 构建曾被 Gradle wrapper 下载卡住**：`build apk --debug` 失败在 gradle-9.5.0-all.zip 的下载，Java 对 services.gradle.org → github.com → release-assets.githubusercontent.com 这条 307 跳转链做证书验证时报 PKIX（PowerShell 能过，Java 不行；同一台机 Maven Central、dl.google.com 都正常）。处理：从腾讯云镜像下同版本 zip 放进 `~/.gradle/wrapper/dists/gradle-9.5.0-all/aca6g93cdtcf0oapcfka748qh/`，并用官方 `services.gradle.org/distributions/gradle-9.5.0-all.zip.sha256` 校验一致（a3c4ba4aca8f0075688b9c5b18939fd28e8cb4357c227da5c1d9f38343791439，240,667,887 字节）。没有改仓库里的任何构建文件。
3. **pobr_live 不依赖 path_provider 的副作用**：Android 目录必须由上层注入；如果将来有别的宿主直接用 LiveServices()，Android 上会落到 HOME / 临时目录。
4. **Android SDK 缺 NDK 导致 APK 构建失败（环境问题，不是代码问题）**：`flutter build apk --debug` 在依赖全部下完后失败于 `BUILD FAILED in 13m 58s`，原文：`Package ndk not found.` / `Package 28.2.13676358 not found.` / `A problem occurred configuring project ':app'.` / `> Android sdkmanager did not install NDK 28.2.13676358 into E:\POBR\AndroidSdk.`。根因在 `E:\POBR\flutter\packages\flutter_tools\gradle\src\main\kotlin\FlutterPluginUtils.kt:797-930`：`forceNdkDownload()` 对**所有** Flutter app 工程无条件要求 NDK（`finalizeDsl` 里 `maybeHandleToolNdkProvisioning()` 执行 `sdkmanager --sdk_root=<SDK> --install ndk;<version>`，失败即抛 `GradleException`）；触发点是 `E:\POBR\PobRemote_M\android\app\build.gradle.kts:10` 的 `ndkVersion = flutter.ndkVersion`，报错行号指向的是 root `E:\POBR\PobRemote_M\android\build.gradle.kts:19` 的 `project.evaluationDependsOn(":app")`。**去掉 ndkVersion 也绕不过**：`configureSyntheticExternalNativeBuildFallback()`（同文件 :932-967，注释原文 “tricking AGP into downloading the NDK”）会在 `sdkManagerPath != null && !isOffline` 时接管。本机 `E:\POBR\AndroidSdk` 没有 `ndk` 目录，且该 cmdline-tools 是 2026 新版壳（自我声明 deprecated，改调 `android.exe`），`sdkmanager --list` 与 `android.exe sdk list` 里**一条 `ndk;` 包都没有**，所以 sdkmanager 路线走不通。正解是把 NDK 28.2.13676358（= r28c）离线装进 `E:\POBR\AndroidSdk\ndk\28.2.13676358\`（必须保留 `source.properties`，flutter_tools 靠它判定已安装）；zip 地址 `https://dl.google.com/android/repository/android-ndk-r28c-windows.zip`（本机 HEAD 返回 200）。按 lead 安排，下载与解包由 lead 执行，我未重复下载。
5. **NDK 装好后的那次构建被环境掐断（不是构建失败）**：日志停在 `Installing CMake 3.22.1 ... complete` 之后、进度仍显示 25%，`E:\POBR\PobRemote_M\build\app` 最新文件时间戳为 21:32:38，此后 13 分钟无任何写入，dart/构建驱动进程已消失，后台 job 列表也被清空（会话层重置连带杀掉子进程）。原样重跑（NDK/Build-Tools 36/Platform 35/CMake 3.22.1 已装、Gradle 缓存已热）用 96 秒完成：`Running Gradle task 'assembleDebug'... 93,9s` / `√ Built build\app\outputs\flutter-apk\app-debug.apk` / `FLUTTER_EXIT=0 ELAPSED_S=96`（日志 `E:\Agent\apk_build3.log`，job `pwsh-f48584b7581a4661`）。
6. **APK 产物**：`E:\POBR\PobRemote_M\build\app\outputs\flutter-apk\app-debug.apk`，156.65 MB（164,264,626 字节），mtime 2026-11-28 21:47:04，SHA256 `7298FAF9419940ACE725AB9A1387FC8FC4388653CE81AB7BD459BF05BA74198B`。这是 debug 包（含三套 ABI 的 libflutter.so 与 jni，所以体积大），未做 release 签名（release 仍用 debug 签名，工程里有 TODO 待办）。

---

## 7. 需要其它人处理的（不在我的写权限内）

1. ~~**PobRemote_M 的 widget 测试**~~（已由 lead 修为 `find.textContaining('已连接')`）：原断言在 `E:\POBR\PobRemote_M\test\widget_test.dart:96` 用 `find.text('串流通道已建立')`，而 pobr_ui 现在（`packages\pobr_ui\lib\src\pages\stream_page.dart:527`）在 launch 成功后显示的是「已连接，等待画面…」，全仓库已无「串流通道已建立」字样。测试 pump 的是不带 services 的 `const PobrMobileApp()`（走 DemoServices），与我的接线无关，需要把断言改成新文案。
2. ~~Android INTERNET 权限~~：已由 lead 在 `E:\POBR\PobRemote_M\android\app\src\main\AndroidManifest.xml` 补上 `INTERNET` 与 `ACCESS_NETWORK_STATE`（`android/` 不在我的写权限内，只做提醒）。

---

## 8. 没有验证到的部分（明确列出）

1. **真实串流画面**：没有在开着 Sunshine 的 Windows 上真正 `connect()` 收画面。DLL 加载、`launch` 的 RTSP 参数、解码首帧这条链只有静态代码路径保证，没有端到端跑过。
2. **真实配对**：没有用真实 PIN 在门户里完成过一次配对（需要人手动输 PIN，且会往被控端 named_devices 里写记录）。配对失败路径（连 127.0.0.1:1 立刻拒绝）有单测；4 位 PIN 与阶段文案是打桩验证的。
3. **重复证书 401 的真实场景**：`duplicateClientMessage` 的判定与呈现有代码路径，但没有真实的重复记录被控端来复现 401。
4. **Android 真机 / 模拟器运行**：只做了 analyze、单元测试与 APK 构建尝试，没有在 Android 设备上跑过 UI，也没有验证 runtime 上 path_provider 注入目录的读写。
5. **loadControlledStatus 的完整成功分支**：本机 47990 上 Sunshine 在跑但没设门户账号，`getConfig()` 抛 SunshineNotConfiguredException，所以只验证了「探测到运行 + 版本留空」，没验证拿到真实版本号的分支。
6. **输入转发**（鼠标 / 键盘 / 滚动 / 文本）只验证到适配器的参数转发，没有在真实串流会话里验证被控端收到事件。
7. `stats()` 的 fps / latency 只在纯函数层面验证换算，没有真实码流下的数值核对；bitrateMbps 恒为 0（原生层不上报）。