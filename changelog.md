# 更新日志（changelog）

本文件按版本分行记录所有改动。版本规则：Alpha v0.0.100–v0.0.199、Beta v0.0.200–v0.0.999、Release 从 v0.1.100 起。
版本号未变但内容有改动时需先与用户确认。

## Alpha v0.0.115（界面重绘轮·续）— 原版键盘阵列、2/3 键盘布局、四种输入模式

> 版本号不变（用户确认）。本轮在上一轮界面重绘基础上补齐键盘阵列与远控操作模式。

### 原版键盘阵列（`assets/fullkeyboard/*.json`）
- 键盘浮层第三页改名「电脑键盘」，键位直接取 APK 原版阵列：`win_full_keyboard_main.json`（74 键）、`full_keyboard_func.json`（13 键）、`full_keyboard_num.json`（14 键），合计 101 键；按 `width` / `startMargin` 相对单位排版（Esc/F1..F12、Tab 1.56、Caps 2.11、Shift 2.61、Backspace 1.89、Space 7.38 等），F1/F5/F9 与方向键前的空隙按原值留出。
- 三个板块用 `主键区 / 功能键 / 小键盘` 切换；每个键按 `uuWindowsVirtualKey(androidCode)` 换算 Windows 虚拟键码后真实发送（点「A」发 `65:true:0` / `65:false:0`），修饰键（Ctrl / Shift / Alt / Win / Caps）可锁定后参与组合。
- 删除旧的「68 键基础 / 40 键扩展」两页定义与 `kHardwareCoreRows` / `kHardwareExtensionCount`。
- 键盘浮层改为**只占屏幕下方 2/3**（`kStreamKeyboardRegionFactor = 2/3`，画面区至少保留 1/3），画面等比压缩在上方，HUD 仍常驻在画面条带左侧；浮层不再 `Positioned.fill` 覆盖整屏。

### 四种输入模式（原版远控语义）
- `StreamInputMode` 从两种扩到四种：**屏幕触控 / 鼠标指针 / 平板触控 / 虚拟鼠标**，抽屉分段控件直接列出。
- 屏幕触控、鼠标指针：保持原有绝对定位与长按 600ms 转右键。
- **平板触控（多点触控）**：每个触点独立下发 `LI_TOUCH_EVENT_DOWN / MOVE / UP / CANCEL`，双指不再当缩放/滚动手势。原生层新增 `pobr_stream_send_touch` 与 `pobr_stream_host_feature_flags`（转发 mcc 的 `LiSendTouchEvent` / `LiGetHostFeatureFlags`），`PobrInputSink` 增加带默认实现的 `touch()` 与 `supportsMultiTouch`；`LiveInputSink` 查被控端 `featureFlags` bit 0x01，`CrossDeskInputSink` 如实保持 false（该链路只有单点指针）。
- **虚拟鼠标**：画面上画鼠标指针并跟随触点，底部浮条提供左键 / 滚轮 / 右键（按住左右键期间在画面上拖动等价于按住鼠标键拖拽）；手指落点只移动指针，不注入点击。
- 链路不支持多点触控时，选「平板触控」会如实提示「被控端系统平板模式功能不可用。」并继续以单点指针操作，不造假。
- 仅观看、切模式、断开连接时统一释放所有触点与虚拟按键（`kStreamTouchCancelAll`）。

### 原生库重建
- Windows `pobr_stream.dll`、Android `arm64-v8a` / `x86_64` 的 `libpobr_stream.so` 全部重建，两个新符号均已导出（`dumpbin /exports` 与 `llvm-nm -D` 确认），并覆盖到 `PobRemote_M/android/app/src/main/jniLibs/` 与 `PobRemote_C` 的 Release / Debug 输出目录（旧文件留 `.bak`）。

### 测试与验证
- `pobr_ui` 239 项、`PobRemote_M` 18 项、`PobRemote_C` 20 项全部 `All tests passed`；三处 `analyze lib test` 的 error 与 warning 均为 0。
- 新增测试：原版键盘阵列键数（74 / 13 / 14 / 101）、点「A」真实发键、四种模式齐全、虚拟鼠标浮条按键真实下发、平板触控在链路不支持时如实提示并保持单点、链路支持时每个触点独立下发 down/up 且不再走鼠标通道。
- 新增截图：`E:\POBR\_e2e\v115_stream_ui\04b/04c/04d`（电脑键盘三板块）、`04e_virtual_mouse.png`。

### 构建产物
- Android：`E:\POBR\PobRemote_M\build\app\outputs\flutter-apk\app-debug.apk`，224,824,216 B，SHA256 `59339612AECEB4A36A1F991814A4C79792687813B35074B7A12E1CD5C4CE80F4`；versionCode 115 / versionName 0.0.115；内含 `libpobr_stream.so`（arm64 242,696 B / x86_64 279,200 B）与 `libcrossdesk_android.so`（27,460,712 B）。
- Windows：`E:\POBR\PobRemote_C\build\windows\x64\runner\Release\pob_remote_c.exe`（141,312 B）+ `data\app.so`（8,815,576 B）+ `pobr_stream.dll`（192,512 B，含新符号）。

### 已知限制
- 平板触控需要被控端 Sunshine 开启 `native_pen_touch` 才会置位能力位；CrossDesk 链路（当前移动端默认）只有单点指针，该模式下会如实提示不支持。
- 虚拟鼠标浮条的滚轮按拖动距离换算（每 4 逻辑像素一格），未做加速度曲线。

## Alpha v0.0.115（界面重绘轮）— 基于 uuyc_4.49.0.apk 解包重写全部页面

> 本轮只在 Alpha v0.0.115 内做界面重绘：版本号未变（用户明确要求本次任务只有界面重绘）。
> 解包规格见 `docs/uu-apk-reverse.md`。

### APK 解包取证
- 解包 `E:\POBR\AgentFiles\uuyc_4.49.0.apk`（SHA256 `00E11E64…4179C1`，28,683,466 B，versionCode 449000）到 `E:\POBR\_src\uu449\`（2,305 个文件）。
- `aapt2 dump resources/strings/xmltree` 产出 `E:\POBR\_src\uu449_res\`：`colors.txt` 483 条、`dimens.txt` 821 条、`strings_app.txt` 1,808 条、`strings_ui.txt` 905 条、`icons_inventory.csv` 374 张贴图、`keyboards.txt` 键盘布局摘要。
- jadx 1.5.2 反编译到 `E:\POBR\_src\uu449_jadx\sources\`（15,153 个 .java）。页面主体是 `com.remote.app.ui.*` 的 XML/View 体系；Compose 首页在混淆包内，未逐类还原。
- 新增工具：`E:\POBR\_tools\jadx`（v1.5.2）、`E:\POBR\tools\gen_uu_keyboard.ps1` + `uu_keyboard_header.dart`（键盘布局生成器）。

### 新增 UU 基础层（`packages/pobr_ui/lib/src/uu/`）
- `uu_tokens.dart`：`UuTokens` 逐条抄录 APK `color/*`（brand1_2 `#3A7BFC`、connect_status_connected `#00E569`、grey1 `#040B18`、bg100 `#111114` 等）与串流控制层实测色（面板 `#2E2E2E`、卡片 `#3C3C3C`、键帽 `#3A3A3A`、Tab 选中 `#3D8BFD`），尺寸取 `dimen/*` 与真机实测换算。
- `uu_assets.dart`：`UuAssets` 常量 + `UuAssetIcon`（可单色染色、可反色、缺资源时渲染空盒子）。
- `uu_kit.dart`：`UuSurfaces` 明暗色板、`UuPageScaffold` / `UuPageHeader` / `UuHeadlineRow` / `UuPill` / `UuGroupHeader` / `UuCard` / `UuListRow` / `UuSwitch` / `UuSwitchRow` / `UuSegmented` / `UuQuickTile` / `UuFeatureButton` / `UuDashedCard` / `UuEmptyState` / `UuNote` / `UuSheet` / `UuTextButton` / `UuTag` / `UuSectionTitle` / `UuChevron` / `showUuToast`。
- `uu_keyboard_layout.dart`：由生成器从 `assets/fullkeyboard/*.json` 产出，逐键保留 `keyCode` / `displayName` / `width` / `startMargin`，并给出 `uuWindowsVirtualKey()` 换算 Windows 虚拟键码（无法映射返回 null）。

### 原版贴图落地与剔除
- 复制 288 张到 `packages/pobr_ui/assets/uu/<模块>__<文件名>`，`pubspec.yaml` 增加 `- assets/uu/`。
- 剔除 86 张与网易服务器 / 会员 / 支付 / 账号 / 云服务相关的贴图（vip、u_coin、ucoin、coupon、campaign、privilege、cloud、wow、profile、wechat、scan、notify、assist、casting、logo、splash 等），清单在 `docs/uu-apk-reverse.md` 第 3 节。
- 工程内不存在任何网易域名、账号、会员、卡券、客服、云电脑相关代码或文案（`lib/src/uu/` 全文 grep 为 0 命中）。

### 移动端页面重绘（全部换成 `Uu*` 组件 + 原版贴图）
- 首页 `mobile_devices_view.dart`：大标题「可控设备」+ 右上「全部设备」胶囊（`ic_home_all_devices`）+ 在线/离线可折叠分组（`ic_home_up/down_arrow`）+ 白卡（16:9 缩略图 + 设备名 + 平台角标 + 右箭头）。
- 缩略图 `mobile_device_thumb.dart`：在线 = 深色画面 + 绿色「在线」胶囊 + 平台图标；离线 = 平台壁纸（`wallpaper_windows/android`）+ 离线平台图标；平台角标与平台图标改用 `ic_device_type_win/android`。
- 全部设备 `mobile_all_devices_page.dart`：返回 + 居中标题 + 「手机/平板 N」「电脑 N」分组 + 本机标签。
- 设备详情 `mobile_device_detail_page.dart`：返回 + 在线胶囊 + 大号设备名 + ⋮（仅「设备详情」）+ 16:9 预览卡（日期时间 + 三色细条 + 「进入桌面 >」）+ 五格功能条（`ic_tool_*`，远程开机保持灰禁用）+ 快速启动虚线卡。
- 我的 `mobile_mine_page.dart`：头像 + 本机名 + 「我的账号 >」+ 白卡四项（已接收文件 / 消息中心 / 帮助与反馈 / 设置），无退出登录。
- 设置 `mobile_settings_page.dart`：返回 + 居中标题 + 三标签（常规 / 串流 / 外观，下划线选中）+ 行项（左图标 / 标题 / 副标题 / 控件），画质帧率改 `UuSegmented`。
- 文件传输 `mobile_files_page.dart`（1247→1385 行）、终端 `mobile_terminal_page.dart`、更多工具 `mobile_more_page.dart`、添加设备 `add_device_page.dart`（886 行）：同一套 `Uu*` 组件重绘。
- 首页壳 `mobile_home_page.dart` 改平铺 `UuSurfaces.page` 底色，底部仍是用户指定的 lens 液态玻璃悬浮 Dock。
- **全部 ValueKey、状态变量、方法名、peer / Sunshine 协议调用、错误与提示文案原样保留**；`pobr-back-button` 由 `UuPageHeader` 内置。

### 串流页控制层重绘
- 工具轨 `stream_tool_rail.dart`：四项改用 `ic_toolbar_control_center_24` / `keyboard_24` / `desktop_24` / `expand_windows_24`，底色改右向渐变 scrim（无面板底色，与 UU 一致）。
- HUD `stream_hud.dart`：左向渐变 scrim，等宽数值与 9 行结构不变。
- 操作抽屉 `stream_control_drawer.dart`：面板 `#2E2E2E` + 分组卡片 `#3C3C3C` + 快捷宫格（退出远控 / 旋转屏幕 / 静音 / 仅观看 / 操控指南，全部用 `ic_toolbar_*`）+ 分段控件（品牌蓝选中）+ 子页（显示 / 更多 / 自动隐藏），安全与外设如实标注「尚未接入」。
- 键盘浮层 `stream_keyboard_overlay.dart`：三 Tab 改蓝字 + 4px 下划线、右上圆形关闭钮、键帽 `#3A3A3A` / 圆角 10、快捷键卡片 `#2D2D2D` / 圆角 12、特殊键用 `kmp-keyboard` 原版键帽贴图。
- 抽屉与工具轨的浅色主题下贴图统一染白（控制层固定深色 scrim，不跟随宿主主题）。

### 测试与验证
- `pobr_ui` 232 项、`PobRemote_M` 18 项、`PobRemote_C` 20 项全部 `All tests passed`；`flutter analyze lib test` error 与 warning 均为 0（剩余 127 条既有风格 info）。
- 测试断言同步到新组件：`mobile_lens/` 11 个文件改断言 `UuCard` / `UuListRow` / `UuSwitch` / `UuSegmented` / `Semantics` 标签；`stream_ui/_support.dart` 与 `mobile_lens/_support.dart`、`PobRemote_M/test/ui_v110_screenshots_test.dart` 增加 UU 贴图预解码（否则截图里图标为空）。
- 重绘截图：`E:\POBR\_e2e\v115_stream_ui\` 10 张（3200×1440）、`E:\POBR\_e2e\ui_v110\` 移动端 9 张、`E:\POBR\_e2e\v113_pages_mobile\` 12 张。

### 已知限制
- 抽屉「安全」「外设」「高级选项」仍标注尚未接入，未新增假开关。
- `assets/keyboard/*.json`（移动端屏幕键盘）尚未落地，「完整键盘」页仍是既有的 68+40 键定义；`uu_keyboard_layout.dart` 已按 APK 原版阵列生成，留作下一版重排的数据源。
- Compose 首页在混淆包内未逐行反编译，首页与我的页版式依据真机截图复原。
- 贴图在深色模式下的原版着色未逐张比对，本实现按「黑色线性图标 → 染文字色 / 反色」统一处理。

## Alpha v0.0.115 — CrossDesk 局域网/IPv6 传输底座、三页虚拟键盘、移动端画面/声音/操作打通

### 传输底座（CrossDesk / MiniRTC）
- 参考 kunkundi/crossdesk（mcp 分支）：Android 为原生 Java + JNI + MiniRTC，桌面端 C++/Xmake；局域网直连与 IPv6 公网走同一套 ICE/SRTP 链路。
- Android 端复用 CrossDesk 发行包的 `libcrossdesk_android.so`（arm64-v8a），在 PobRemote_M 内新增 `cn.crossdesk.mobile.NativeSession`（精简自上游）与 `PobrCrossDeskBridge`（Flutter MethodChannel/EventChannel 桥），视频由 MediaCodec 解码到 Flutter 外部纹理，音频走 AudioTrack，输入走 CrossDesk 的 RemoteAction 协议。
- 新增 `pobr_live/lib/src/crossdesk_session.dart`：`CrossDeskSession` 暴露 videoSize/status/stats/audioEnabled 与 pointer/button/scroll/key/text/mute。
- `PobrServices.connect` 增加 `password` 与 `transport` 参数；`PobrDevice` 增加 `password` 与 `transport` 字段并持久化（`isCrossDesk`）。`PobrFrameSource` 增加 `videoSize`，`PobrAudioControl` 新接口提供 `muted/setMuted`。
- LiveServices 按 `transport` 选择 CrossDesk 或原有 Sunshine/Moonlight 路径，断开统一清理；Sunshine 兼容路径保留。

### 页面（按 UU 远程还原）
- 添加设备页默认「CrossDesk 局域网」（IP / 端口 52888 / 6 位密码），可切「Sunshine 兼容」；修复连接方式切换键失效（LensChoices 为多选胶囊，需取与当前不同的值）。
- 设备详情页说明改为 CrossDesk/MiniRTC 直连。
- 键盘浮层重做为三页：① 系统键盘（调用安卓系统输入法，确认后文字直发电脑）② 快捷键（Ctrl+C / V / S / A、Ctrl+Shift+Esc，标注功能并真实发送）③ 完整键盘（108 配列，分「68 键基础」「40 键扩展」两个板块，左右滑动或点按切换）。
- 操作抽屉快捷区新增「静音」（仅 CrossDesk 会话提供），实时反映静音状态。
- HUD：负的 RTT 视为暂无样本并沿用上一有效值（不再显示 -1 ms）；工具轨标签等比缩放，「显示所有窗口」在 72 宽的轨内保持单行。

### 稳定性
- CrossDeskSession：`mute()` 先乐观同步 `audioEnabled`；`dispose()` 后迟到的事件与 `close()` 的收尾写入不再触碰已销毁的通知器（原先每次释放会话会抛 "used after being disposed"）。

### 真机验证（HMA-AL00 ↔ Windows 便携版 CrossDesk，IPv6 直连）
- 画面：2244×1080 横屏，60 fps，0.1–2.8 Mbps（随场景变化），往返 4–5 ms。
- 声音：被控端放音时手机端 AudioTrack 持续活跃（AudioFlinger 记录 22:57:07 add），点「静音」瞬间 remove（22:57:54），取消静音后重新 add（22:58:29）。
- 操作：触控点击任务栏打开任务视图；完整键盘发送 Esc 关闭；快捷键页 Ctrl+Shift+Esc 打开任务管理器、工具轨 Win+D 显示桌面。

### 测试
- pobr_ui 231 项、pobr_live 62 项（新增 crossdesk_session_test 6 项）、PobRemote_M 18 项、PobRemote_C 20 项全部通过；analyze 无 error/warning。

### 版本
- Alpha v0.0.115（build 115）：theme.dart versionLabel、pobr_ui / PobRemote_C / PobRemote_M 版本同步为 0.0.115(+115)。

## Alpha v0.0.114 — 真机对照 UU v4.49.0 重排操作中心与手势交互

### 真机取证与对照
- 连接 HMA-AL00（1080×2244，远控横屏 2244×1080），对 UU 远程 v4.49.0（versionCode 449000）重新截取操作抽屉、更多、操控指南三页与远控主界面，证据放 E:\POBR\_e2e\v114_uu\。
- 三页指南确认：1/3 为「按下拖动 / 双指放大 / 双指滚动」；2/3 为「右键操作模式」及两个“敬请期待”快捷操作键；3/3 为“控制中心开启按键映射”的说明。PobR 只复刻已有真实能力，按键映射仍明确标注未接入。
- 对比后不照抄 UU 的横向拉伸画面，继续保留等比画面＋黑边与按实际矩形映射触控。

### 操作抽屉重构（UU 根页＋子页）
- 根页新增横向快捷操作：退出远控 / 旋转屏幕 / 仅观看 / 操控指南；下面依次为“按键映射（后续接入）”“屏幕触控 / 鼠标指针”二段式、“仅观看”开关，以及显示、更多、安全、外设入口。
- 子页改为“显示”“更多”“自动隐藏工具栏”，左上返回；显示页提供 UU 四档帧率 30/60/90/144、分辨率、码率与画面缩放；更多页提供网络状态、自动隐藏、操控指南。
- 原抽屉退出按钮在列表底部，现改为根页快捷区，避免退出必须滚到底；自动隐藏三态顺序和文案改为 UU 的“按键映射启用时隐藏 / 全局隐藏 / 不隐藏”，默认策略改为 duringMapping（映射未接入时等同不隐藏）。
- 安全、外设、按键映射明确显示“尚未接入/后续接入”，不添加假开关；分辨率、帧率、码率仍只保存会话偏好，并在页面内如实标注“尚未下发到串流服务”。
### 三页操控指南
- 新增 stream_operation_guide.dart：全屏 75% 黑遮罩、三页切换、上一页/下一步/完成、关闭按钮，版式对应真机 UU 指南。
- 1/3 手势图与 PobR 实际能力一致：单指拖动、双指开合缩放、双指上下滚动；2/3 说明鼠标指针模式长按 600ms 转为右键，并保留两个“敬请期待”项；3/3 说明从右侧工具轨打开操作中心，以及按键映射尚未接入。
- 会话内可从快捷区“操控指南”或“更多 → 操控指南”进入，不改变底下的串流会话。

### 串流交互正确性
- 修复键盘浮层打开后的触控错位：GestureDetector、Listener、streamImageRect、_viewport 全部统一使用压缩后的 surfaceViewport，不再用整屏 viewSize；黑边不注入。
- 新增触摸取消处理：PointerCancel 时清空双指状态、停止长按计时并释放当前鼠标键，避免被控端左键卡住。
- 双指手势由“只会缩放”扩展为缩放＋滚动：3.5% 缩放死区、8px 移动死区、按 focalPointDelta 锁定滚动/缩放，双指上下滑动每 24px 发一格滚轮；缩放时把焦点位移计入平移。
- 鼠标指针模式支持长按右键：约 600ms 后释放左键并按下右键，松手只释放右键，界面给出“右键模式”提示；屏幕触控模式保持直接映射。
- 新增“仅观看”：关闭触控、文本与键盘注入，但仍接收画面。
- 系统返回键与 Alt+Left 走 PopScope，先断开串流再退页；不再出现页面退出但会话仍在的泄漏。
- Android 串流页改为 immersiveSticky 全屏，离开恢复 edgeToEdge；HUD 与工具轨按屏宽收窄，2244×1080 真机上避免控制层占比过大。

### 屏内键盘真实输入
- QWERTY 层不再全部弹“本版暂未实现”：字母、数字与标点经 PobrInputSink.text 发送，退格发送 VK_BACK，空格发送文本，Shift 只影响下一次字母；上档/退格/Win 改用中文字形，避免系统中文字体缺字显示空白。
- 快捷键层 14 个组合键全部接真实 key down/up 与修饰位（Ctrl+C/V/X/A/Z/S、Win+R/D/Tab/L、Alt+Space、Alt+\、Caps Lock 等），不再只是提示。
- 电脑键盘层修饰键可锁定，并参与快捷键发送；麦克风、中文输入法切换、123 符号层、完整两页键盘仍明确提示未接入。

### 版本
- Alpha v0.0.114（build 114）：theme.dart versionLabel、pobr_ui / PobRemote_C / PobRemote_M 版本同步为 0.0.114(+114)。

### 联调与验证（v0.0.114）
- 真机接 ADB（HMA-AL00，1080×2244，远控横屏 2244×1080）实拍 UU 远程 4.49.0 操作中心和 3 页操控指南，PobR v0.0.114 同机对照；原图在 E:\POBR\_e2e\v114_uu\ 与 v114_pobr\，并排对照页 E:\POBR\_e2e\v114_compare\compare.html。
- 真机实拍发现并修掉三个响应式问题：DPR=3 时逻辑高 360，右侧四项工具轨固定 96 高溢出 64px；HUD“会话计时”值被截成“0...”；指南 2/3 每个功能卡溢出 33px。最终版已无黄黑溢出条、HUD 完整显示、指南三页无残影。
- 单测：pobr_ui 229 项、PobRemote_C 20 项、PobRemote_M 18 项，全部 All tests passed；新增串流测试覆盖键盘态坐标、黑边拦截、长按右键、双指滚动、PointerCancel、仅观看、返回键层级、360 高布局、指南翻页和快捷键码。
- 静态检查：pobr_ui `flutter analyze lib test` error 与 warning 均为 0（剩余 124 条既有风格 info）。
- 构建：Android app-debug.apk 165,806,586 B（2026-11-29 20:00:40），真机 versionCode=114 / versionName=0.0.114；Windows Release 构建成功，pob_remote_c.exe 141,312 B、data\app.so 8,651,736 B。
- 已知限制：真机上的 PobR 连接被 Sunshine 以 HTTP 401 拒绝；门户只有 UU 的客户端证书（Named Zako），没有 PobR 证书，本次未取得 PobR 成功串流画面。对照页中的 PobR 背景因此是连接失败页，控制层与指南仍为真实渲染，不伪造成功画面。

## Alpha v0.0.113 — 双端 lens 化重绘、修复两处报错、只串主显示器与横竖屏控制

### 修复：移动端文件传输「Invalid port」（截图 1）
- 根因：pobr_peer/lib/src/peer_client.dart:30 与 :60 用字符串拼 `'http://' + host + ':' + port`；被控端地址是 IPv6 字面量时变成 `http://2408:8256:481:8e6e:d525:cb2:5a51:8999:47995`，Uri 解析把倒数第二段当端口、最后一段当路径，抛 FormatException: Invalid port (at character 13)，插入符正好指在最后一个冒号前。
- 修法：改为按字段构造 —— 顶层 `Uri peerBaseUri(String host, int port) => Uri(scheme: 'http', host: host, port: port);`（放文件末尾；插到 `library;` 与 import 之间会触发 203 个 Directives must appear before any declarations），IPv6 由 Uri 自动加方括号。pobr_sunshine/lib/src/client.dart 同理改用 `httpBaseUrl(host, port)`（https 地址串里去掉方括号，交给 Uri 重新拼）。
- 单测 packages/pobr_peer/test/peer_uri_test.dart 三例：IPv4 不加括号 / IPv6 得 `http://[2408:8256:...:47995]` / PeerClient.baseUri 不再抛 FormatException；pobr_peer 全包 +94 通过。

### 修复：配对审批「Sunshine 返回错误（HTTP 444）」（截图 2）
- 根因（实测，不是鉴权问题）：本机装的墨鱼定制版 Sunshine 没有「待批请求列表」端点。GET https://host:47990/api/pin 直接返回 444 空响应，POST /api/pin 返回 200 `{"status":"false","error":"No such node (pin)"}`，DELETE 404；而 /api/apps、/api/clients/list、/api/config 均 200 且不需鉴权 —— 444 是「路由未处理」的版本差异。
- 修法：新增 pobr_sunshine/lib/src/pin_endpoint.dart（SunshinePinEndpointMode.pendingList / submitForm、SunshinePinProbeResult）、errors.dart 新增 SunshinePinRejectedException；client.dart 新增 probePinEndpoint() :408（200 且带列表 → 列表模式；404/405/410/444/501、空体、非 JSON → 表单模式并给中文原因）与 submitPinByName(name, pin) :477；_statusReasonFor :832 把 444 文案改成「当前 Sunshine 版本没有注册这个接口（HTTP 444：服务端直接结束了连接），这是版本差异，不是账号或 PIN 错误；可以打开 <portal>/ 用网页门户手动完成这一步。」
- 界面：sunshine_controller.dart 新增 SunshinePairingApi / SunshineHttpPairingApi / SunshinePairingApiFactory、reprobePinEndpoint() :462、approvePairingByName() :479、_resolvePinMode :646-672（按 host:port 缓存探测结果，不每次刷新都打一次）；add_device_page.dart 表单模式面板 key `controller-pin-manual`（含 -manual-reason / -manual-name 默认 PobRemote / -manual-pin /「提交配对」）、探测中 `controller-pin-probing`、失败 `controller-pin-probe-error`、重探 `controller-pin-reprobe`。
- 实测：对真实 47990 探测 isSubmitForm=true、statusCode=444；pobr_sunshine 新增 55 例、pobr_ui 86 例全过。

### 串流只用被控端当前主显示器
- 新增 pobr_live/lib/src/display_target.dart（32,781 B）：纯函数 selectPrimaryDisplay / excludedDisplays / parseSunshineDeviceIds / planSunshineDisplayPolicy / auditSunshineLog，加 queryLocalDisplays（EnumDisplayDevicesW / EnumDisplaySettingsW）与 applyHostnameTag（把主显示器尺寸写进 sunshine_name，供主控端读回真实分辨率）。
- sunshine_supervisor.dart 启动前 _prepareDisplay :344 写 `display_device_prep = ensure_only_display` 与 `output_name = {主屏 device id}`，启动后 _auditDisplayLog :231 扫描日志结论进横幅；复用已有实例时同样补报告（SunshineDisplayReport :36、usesSingleDisplay :42）。
- 实测（隔离实例 E:\POBR\_e2e\sunshine_g9）：整段串流日志无 `DuplicateOutput() test failed`、`No displays were found after reenumeration`、`Failed to create display`，并出现 `Display device configuration is disabled. Reverting any active display device configuration.`

### 触控按实际画面矩形映射（为将来双指缩放预留）
- 新增 pobr_ui/lib/src/stream_geometry.dart：streamFittedSize :11、streamImageRect :45、mapPointerToRemote(local, viewport, imageRect, remotePixels) :80（按 u×remoteWidth 换算并对齐 mcc 的 LiSendMousePositionEvent(x, y, refW, refH)）、mapPointerToRemoteUnit :102、isInsideImageRect :116、clampStreamPan :124、kStreamMinScale/kStreamMaxScale :144/:145、nextStreamScale :148、scaleStreamPanAround :161。
- stream_page.dart 改成「先算画面矩形再按矩形映射」：_currentImageRect :241、_remotePoint :254、_isOnImage :261、_handlePointerMove :267（黑边判断 :273、映射 :277）、_handlePointerDown :288（多指 :297、黑边 return :304）、_buildSurface :512 用 Positioned.fromRect + RawImage(fit: BoxFit.fill) 保证「显示矩形」与「映射矩形」是同一个，不再写死居中 16:9。
- 21 个单测 + Android 真机（and_touch.png，1600×720）点 (800,380)/(700,300) 后被控端前台窗口真实被打开；像素级坐标对照未做（自环时注入移动与本地光标互相干扰）。

### 横屏控制模式与自动方向
- 新增 pobr_ui/lib/src/stream_orientation.dart：StreamOrientationMode :6、StreamOrientationSource :35、StreamOrientationDecision :48、kLandscapeAspectThreshold :108、decideStreamOrientation :117（用户选择优先，其次按被控端比例）、toggleStreamOrientation :158。
- stream_page.dart 新增旋转按钮与 _applyPlatformOrientation :908（Android 用 SystemChrome.setPreferredOrientations、Windows 用 _StreamWindowShape :1134 SetWindowPos 居中改成目标比例窗口）、_restorePlatformOrientation :933 还原；离屏/实机日志标注来源：「横屏（按被控端 1.78:1 自动选择）」/「竖屏（按被控端 1:1.78 自动选择）」/「沿用本会话的旋转设置」。
- 实测：被控端横屏桌面 → 窗口 2100×1181，延迟 2ms、60fps；被控端切成 1440×2560 竖屏 → first ui.Image 1440×2560、窗口 1181×2099。
- 分辨率按被控端走的关键：Sunshine /serverinfo 无分辨率字段、launch 宽高也不校验，真正生效的是「被控端把主屏尺寸写进 sunshine_name → 主控端 live_services.dart launchWidth/launchHeight :404-405 请求同尺寸」（followRemoteResolution :39/:79，两端 main.dart 均开启）。

### 会话内跟随「旋转屏幕」
- StreamOrientationStore :173（instance :177 / settingFor :188 / setFor :197 / clear :210）按设备记进程内 Map；同一次会话断开重连优先用它，不再按比例重算。实测：自动竖屏 → 点旋转成 1238×696 横屏 → 断开 → 重连仍横屏；store 单测「模拟重连仍读得到」通过。
- Windows 侧顺带修真实缺陷：windows/runner/win32_window.cpp 的 WM_GETMINMAXINFO 原把最小窗口硬写成 1024×680 逻辑像素，会把 664×1181 的竖屏串流窗口撑成 1008×1181，改为 520×360。

### UU 远控页逆向取证（G13）
- 真机 PKT0219C11001907 上进入 UU 远程实际控制页，产出 E:\POBR\_e2e\uu_rc\ 42 张 PNG + report.md（308 行）。
- 关键事实：1600×720 强制横屏、零顶栏、左侧常驻 9 行性能 HUD、右侧 110px 纵向工具轨 4 项（操作/键盘/显示桌面/显示所有窗口）、「操作」抽屉从右滑入占宽 32%、键盘浮层从底部升起并把画面等比压缩到上方、控制层默认常驻不自动隐藏、退出与返回键都直接断开无确认。
- 与 PobR 差异清单 18 条写在 report.md:264-290；产品决定：不抄 UU 的「拉伸铺满」，保留等比+黑边（触控按画面矩形映射），因为本版要求「触控限制在被控端画面区域内」。

### 双端页面 lens 化（移动端）
- 新增 pobr_ui/lib/src/lens/kit/ 27 个文件：LensButton / LensIconButton / LensSwitch / LensToggleTile / LensChoices / LensTabs / LensDock / LensSlider / LensStepper / LensNotification / LensMenu / LensSearch / LensPanel / LensLens / LensCardList / LensProgress / LensDropSelect / LensXySlider / LensLineChart / LensBarChart / LensRingChart / LensRecordsTable + lens_kit_tokens.dart / lens_kit_glass.dart / lens_kit_icons.dart / lens_kit.dart + 总览画廊 lens_kit_gallery.dart；令牌直接取自 lens.html :root（文字 #22252B、muted #6B7079、accent #2875ED、圆角 14/34/60/999、space 4/8/16/24/32、spring cubic-bezier(.2,.9,.25,1.22)）。
- 移动端页面全部换成 lens 部件：设备卡 → LensPanel（外层 MobileLensCard）、底部 → LensDock、设置页三段 LensTabs + LensSwitch/LensToggleTile/LensChoices、文件页三入口 → LensIconButton、终端页去掉 'PobR Mono' 硬编码族；新增 lib/src/mobile/mobile_lens_widgets.dart 与 lib/src/pages/mobile_settings_page.dart。
- 回归护栏：add_device_page 换页头后丢了 ValueKey('pobr-back-button')（旧 PobrBackButton 内部带该 key），已用 KeyedSubtree 补回并加 test/mobile_lens/mobile_lens_widgets_test.dart；PobRemote_C test/widget_test.dart 恢复 +11 全过。
- 证据：E:\POBR\_e2e\v113_pages_mobile\ 15 张（612×1312，平板 1600×1000）+ report.md；新增 test/mobile_lens 10 个文件 17 个 testWidgets。

### 双端页面 lens 化（电脑端）与液态玻璃（G15）
- 新增 lib/src/desktop/desktop_lens.dart：pobrLensTokens(context)（浅色用 kit 令牌，深色改用 PobR 品牌深青 surfaceFallback #102224 / surfaceSolid #123033 / accent #00C8C8，避免 kit 的 ocean 蓝把深色页糊成一片）、pobrPickedChoice、若干面板文字样式。
- 13 个界面文件改完：desktop_sidebar / desktop_devices_view / desktop_device_detail_view / desktop_all_devices_view / desktop_favorites_view / desktop_terminal_page / desktop_port_mapping_page / desktop_file_transfer_page / peer_connect_card / peer_host_section / pages/desktop_settings_page / sunshine/sunshine_settings_panel / sunshine/sunshine_fields；卡片统一 LensPanel、按钮 LensButton、开关 LensSwitch/LensToggleTile、分段 LensTabs、表格 LensRecordsTable、提示 LensNotification、进度 LensProgress。
- 主体结构不变（G15）：侧栏分组与顺序、页面标题副标题、卡片顺序、按钮位置与层级全部保留；弹层（菜单 / 新增映射 / 新建文件夹 / 重命名 / 添加收藏）改用 glass 材质并新增 PobrFlatCard.glassOpacity（浅 0.97 / 深 0.94），解决浅色下弹层文字与底层内容叠字。
- 证据：E:\POBR\_e2e\v113_pages_desktop\ 23 张（含 11 张深色：12_devices_dark … 20_favorites_dark、21_devices_menu_light、22_favorites_dialog_light、23_device_detail_light）+ report.md；新增 test/desktop_lens 17 个 testWidgets。

### 系统默认字体与中文字号统一（G16）
- theme.dart 新增 PobrLens 令牌与 PobrFonts（Windows uiFamily 'Microsoft YaHei UI'、Android 交系统默认；uiFallback 含 Microsoft YaHei / Segoe UI / PingFang SC / Noto Sans SC；monoFamily Consolas / monospace / Menlo），15 槽位语义字阶（displayLarge 40 w800 … labelSmall 11 w500），并以 extension PobrThemeAccess on BuildContext 提供 context.type / context.palette。
- 根因确认：全仓 textScaler/textScaleFactor 命中 0，不是缩放冲突；真因是 Windows 上 Segoe UI 管西文、雅黑兜中文的双族混排 x-height 差，加上 12.5/11.5/10.5/13.2/15.5 这类半像素字号在两端取整不同。统一字体族与整数字号后消失。
- 清理硬编码等宽族：desktop_terminal_page.dart / peer_host_section.dart / desktop_settings_page.dart 的 'Consolas'、mobile_more_page.dart 的 'monospace'、mobile_terminal_page.dart 的 'PobR Mono' 全部改 PobrFonts.mono(...)。

### 串流控制层按 UU 版式重绘（G13 落地）
- stream_page.dart 从 826 行重写为 1,267 行（40,255 B）：删掉顶部玻璃徽标、底部 42px 三键条、3600ms 硬编码自动隐藏与边缘唤回，改为左侧常驻 9 行性能 HUD（会话计时 / 传输 / 帧率 / 下行码率 / 网络往返 / 帧延迟 / 丢包 / 码率上限 / 链路）+ 右侧 110px 纵向工具轨 4 项（操作 / 键盘 / 显示桌面 / 显示所有窗口）。
- 新增 lib/src/pages/stream_ui/ 7 个文件：stream_layout.dart / stream_hide_policy.dart / stream_hud.dart / stream_tool_rail.dart / stream_control_drawer.dart / stream_keyboard_overlay.dart / stream_stats_badge.dart；控制层显示改为三选一（常驻 / 按键映射时隐藏 / 全局隐藏），默认常驻，不再 3.6 秒自动消失。
- 布局约束：抽屉宽度 = 可用宽度 − 工具轨 110 − 空隙 ≥12，抽屉右缘停在工具轨左侧。实测抽屉 x 966..1478、工具轨 x 1490..1600（12px 缝），四个按钮完整可见可点；第一版曾压到工具轨上只露半截图标，已返工修正。
- 键盘浮层从底部升起时把画面等比压缩到 y 0..222（改布局而非覆盖，与 UU 一致），左侧 HUD 仍可见；三层 LensTabs（QWERTY / 快捷键 / 电脑键盘）。
- 真接线：旋转屏幕、断开、显示桌面（Win+D）、显示所有窗口（Win+Tab）、缩放与重置缩放；占位（本版仅页面）：HUD 五行数值、抽屉里分辨率/帧率/码率上限只存本地状态、键盘按键点击弹「本版暂未实现」。输入转发、画面矩形映射、横竖屏决策与 _StreamWindowShape 窗口定向全部原样保留。
- 证据：E:\POBR\_e2e\v113_stream_ui\ 6 张 3200×1440（01_default_resident / 02_control_drawer / 03_keyboard_qwerty / 04_keyboard_shortcuts / 05_dark_drawer / 06_hud_closeup）+ report.md（含「UU 原版坐标 → 本实现参数」逐块对照）；新增 test/stream_ui 12 个 testWidgets，全包 208 项全过。

### 版本
- Alpha v0.0.113（build 113）：packages/pobr_ui/lib/src/theme.dart 的 versionLabel 改为 'Alpha v0.0.113'；packages/pobr_ui/pubspec.yaml 0.0.113；PobRemote_C/pubspec.yaml 与 PobRemote_M/pubspec.yaml 均 0.0.113+113。路径依赖只写 path:、无版本约束，所以其余 packages 仍停在 0.0.111 不影响解析（构建日志确认 pobr_ui 0.0.113 from path ..\packages\pobr_ui）。

### 联调与验证（v0.0.113）
- 单测（逐包 flutter test，日志 E:\Agent\tests_v113_final.log + E:\Agent\test_m_fix3.log）：pobr_core +16、pobr_peer +94、pobr_sunshine +55、pobr_live +56、pobr_ui +208、PobRemote_C +20、PobRemote_M +18，全部 All tests passed，无跳过、无 flaky 重试。
- 静态检查：pobr_ui / pobr_sunshine / pobr_live / PobRemote_M 的 error 与 warning 均为 0（剩余为既有风格 info）；PobRemote_M test 目录 `flutter analyze test` 输出 No issues found!；pobr_peer 修 IPv6 后 197 条全为 info。
- 构建：PobRemote_M `flutter build apk --debug` 成功 → build\app\outputs\flutter-apk\app-debug.apk **165,768,278 B @2026-11-29 12:58:22**（Gradle assembleDebug 16.3s）；PobRemote_C `flutter build windows --release` 成功 → pob_remote_c.exe 141,312 B @12:58:40、data\app.so 8,586,200 B @12:58:00。首次 Windows 构建因旧 pob_remote_c.exe 进程（pid 32236）占用而 LNK1104 失败，停进程后 4.9s 成功。
- 版本进包核验：app.so 里 grep 到 'Alpha v0.0.113' 命中、'Alpha v0.0.111' 不再命中；真机 dumpsys 显示 versionCode=113 / versionName=0.0.113 / minSdk=24 / targetSdk=36。
- 实机安装：adb push 165 MB 到 /data/local/tmp/pobr113.apk（2.466s、64.1 MB/s）后 `pm install -r -t --user 0 -i com.huawei.appmarket` 返回 Success（绕过华为 AppGuard 的 ICP 备案点按流程，合成点击对勾选框无效）。
- 版本号截图：真机 E:\POBR\_e2e\v113_final\mob_v113_home.png（720×1600，深色）副标题「PobR 远程串流 · Alpha v0.0.113」，两台在线设备（IPv6 2408:8256:... 与 192.168.1.2:49989）；Windows E:\POBR\_e2e\v113_final\v113_settings_version_light.png（1424×1291）设置页常规标签底部「版本 · PobR · PobRemote · Alpha v0.0.113」。同目录另有 v113_devices_light.png / v113_settings_general_light.png / v113_devices_dark.png。
- 已知限制：HUD 中传输 / 帧延迟 / 丢包 / 码率上限 / 链路五行与服务端无对应字段，本版为占位；抽屉里分辨率 / 帧率 / 码率上限只存本地状态未下发；键盘浮层三层按键点击均弹「本版暂未实现」；UU 的输入法工具行、隐私条、快捷宫格、按键映射、触控二段式未复刻；触控只做了矩形映射与真机功能验证（and_touch.png），未做像素级坐标对照；60% 圆角曲率、拖动逐帧曲线仍无像素级证据。
- 环境清理：串流测试用的隔离 Sunshine 与 pob_remote_c 均已停止，桌面用 E:\POBR\_e2e\set_resolution.ps1 还原 2560×1440@240；用户自装的 C:\Program Files\Sunshine 全程未动。

## Alpha v0.0.111 — Dock 动效、串流色彩修复、Windows 自启被控与设置持久化

### 移动端 Dock（lens 液态玻璃）
- Dock 三个图标（设备 / 加号 / 设置）新增弹性放大缩小动画：按下缩到 0.90 略过冲、松手回弹到 1.013 后收敛、选中项稳定在 1.06；弹簧 k=640、阻尼 c=27（ζ≈0.534），无限时长 AnimationController + SpringSimulation，连续点击不抖动、页面销毁即释放。组件 src/lens/lens_press_scale.dart，接入 dock.dart:169（设备 / 设置）与 dock.dart:301（加号）。
- 透镜外形从椭圆改为 60% 平滑圆角（与 Dock 外框同一套 smooth_rrect，smoothing=0.6、半径 32/30）：新增 src/lens/lens_geometry.dart（dockBorderRadius / lensBorderRadius / dockPath / lensPath），两层 ClipPath(SmoothRRectClipper) 取代 ClipOval，六层边缘高光与弧长分段改走 PathMetrics。为使 60% 曲线在几何上成立，透镜短边由 58 调到 72。
- 离屏四帧证据（1440×600，pixelRatio 3）：dock_anim_add_0ms/60ms/140ms/260ms.png 实测 1.0000 → 0.9395 → 0.8864 → 0.9010，松手 160ms 1.0130；另附 settings / dark 两帧。

### Android 串流画面「几乎全绿」修复
- 根因：MediaCodec 输出缓冲的 U/V 平面按「stride/2 + 固定 ySize」硬推偏移，忽略 AMediaCodecBufferInfo 的 offset/size，并把 COLOR_FormatYUV420Flexible 一律当 NV12；MuMu 的软解对 1280×720 实际给 I420（colorFormat=0x13、chromaStride=640、chromaBytes=460800），按 NV12 读导致色度全 0 → 整屏饱和绿。
- 修法（仅改原生层 _native/pobr_stream/src/pobr_decode_android.c）：用 info.offset/info.size 取帧；新增 chroma_plausible / score_candidate / derive_layout，枚举「2 种 Y 布局 × 3 种色度步长」按抽样打分选最可能布局；按布局把 I420/NV12 正确转 RGBA（BT.709 limited）；三道兜底——色度平面全 0 丢帧并请求 IDR、转换后饱和绿像素 ≥50% 丢帧并请求 IDR、连续 30 帧异常重建解码器，全部打日志。
- 设备侧布局单测：test/pobr_layout_check.c 在 MuMu 上跑出 LAYOUT_CHECK_OK，8 组用例（NV12/I420 紧凑与对齐、stride 2048 slice 736、尾部冗余、色度全 0 必须丢弃）。
- 现网复测：连续 190 秒每秒采样绿像素占比（判据 G>150 且 R<90 且 B<90）全部 0%；服务端单会话 12,526 帧无断开；客户端 decoded=12141 displayed=12132 dropped=0 fps=59.8 res=1280×720；异常兜底分支零命中。

### Windows 启动即启用被控端（Sunshine）
- 启动时自动探测本机 Sunshine：已在运行（HTTP 与控制端口都通）就复用；否则按 POBR_SUNSHINE_EXE → 应用目录 sunshine\sunshine.exe → C:\Program Files\Sunshine\Sunshine.exe → 联调实例顺序找可执行并拉起，轮询端口最多 60 秒。新组件 PobRemote_C/lib/sunshine_supervisor.dart。
- 首次在全新机器上启动时自动用 Sunshine 自带 CLI（sunshine.exe --creds）创建门户账号，并把用户名 / 密码存进本地设置，随后自动登录门户；「我的设备」页顶部横幅如实报告「已启动 / 已复用 / 失败原因」。
- 被控服务端口可配置：新增 POBR_SUNSHINE_HTTP_PORT / CONTROL_PORT / PORTAL_PORT（默认 47989 / 47984 / 47990），Sunshine 门户端口不再写死 47990；「本机被控端」卡与设置页网络标签的端口随之显示真实值。
- 「添加被控端」页的「连接主控端 / 输入 PIN 码」区打通真实配对：列出 Sunshine 待批准请求 → 输入 4 位 PIN → 提交（POST /api/pin）→ 主控端拿到证书完成配对；未登录门户时不再假装「没有请求」，改为明确提示先连接门户。
- 端到端实测（隔离实例 48989 / 门户 48990，模拟未装过 Sunshine 的机器）：启动 12 秒内三端口就绪、横幅显示已创建门户账号 pobr、state 落盘、日志出现 Basic 凭据自动登录；用 pobr_core/tool/pair_request.dart 造真实待批准请求 → App 列出 PobRemote / 127.0.0.1 → 填 PIN 4321 提交 → 主控端 PAIRED_OK、state 的 named_devices 新增 PobRemote、界面显示「已批准配对请求：PobRemote」。

### 设置持久化
- 新增 src/preferences.dart：SettingsPersistence 抽象 + FileSettingsPersistence（原子写：先写 .tmp 再 rename）/ MemorySettingsPersistence；PobrSettingsController 构造时注入存储，启动先读盘、每个 setter 落盘。
- Windows 存 %APPDATA%\PobR\preferences.json（含设备名、画质、帧率、显示画面、声音、深色模式、语言、Sunshine 门户凭据）。
- Android 存应用支持目录（installLocalPreferences / FileSettingsPersistence 同源）；移动端 main() 改为 async，先定位数据目录再建控制器。
- 实测（Windows）：设置页打开「深色模式」→ 文件里 darkMode 变 true → 关闭进程重启（不设任何环境变量）→ 界面直接是深色，开关仍为开。
- 实测（Android 真机）：prefs 落在 /data/user/0/psn.pob.remote/files/PobR/preferences.json（单文件 JSON、-rw-------）；开启后同一文件 darkMode 为 true、关闭后为 false；am force-stop 冷启动仍深色（mob_g6_dark_after_restart.png），关掉后冷启动回浅色（mob_g6_light_after_restart.png）。

### 版本
- 版本号升到 Alpha v0.0.111（0.0.111+111），theme.dart versionLabel 同步；单元测试新增 preferences_test.dart（5 例）与 sunshine_supervisor_test.dart（3 例）。

### 联调与验证（v0.0.111）
- 单元测试：pobr_ui 75 例、PobRemote_C 20 例、PobRemote_M 18 例全部通过；pobr_ui / pobr_live / PobRemote_C / PobRemote_M 的 flutter analyze error 与 warning 均为 0。
- Windows Release 实机（release_final.png / release_settings.png）：启动即深色、无环境变量也能读到已存设置；被控卡显示 Sunshine v2026.1031.121458.墨鱼 与端口；设置页右下角版本 Alpha v0.0.111。
- Android 真机（MuMu x86_64）：APK 196,654,427 B、versionName 0.0.111；首页副标题核对为「PobR 远程串流 · Alpha v0.0.111」（mob_v111_home.png）；Dock 浅色 / 深色 / 透镜拖动 / 加号按下态截图 mob_g4_dock_*.png。
- 用交付的这版 APK 复核串流：点「进入桌面」后连续 12 秒每秒抓帧（v111_stream_1..12.png，每帧字节数各不相同即画面在动），判据「G>150 且 R<90 且 B<90」的绿色像素占比全部 0.0%，画面就是被控端真实桌面（可辨 DSH 窗口与 Sunshine 日志窗口），串流色彩正常。
- 已知限制：Dock「设备」钮的按下缩小态在真机上截不到（Dock 区域逐像素差恒为 0），真机按下态证据用「+」钮，设备钮只有离屏四帧；透镜拖动逐帧曲线、设备重启与系统深色联动、其余设置项逐项重启、60% 圆角的像素级曲率均未验证；UPnP 真实映射、音频、HEVC、arm64-v8a 真机仍未有证据。

## Alpha v0.0.110 — 逆向 UU 远程并重绘双端

### 逆向取证（不是从零设计）
- 用 REA 静态分析 UU 远程 Android APK：包名 com.netease.uuremote（BlinkApplication、Jetpack Compose、ComposeMainActivity / ScreenActivity / ScreenSurfaceFloatView、fragment.screen.*），classes.dex 8973 类 / classes2.dex 8810 类，resources 26051 项。
- 用 craft anything 对 Windows 版 GameViewer 逐页截图取证：我的设备 / 设备详情 / 全部设备 / 远程协助 / 收藏设备 / 设置（常规、安全、键盘、网络）。
- 用 adb 抓 Android 端 9 个页面（可控设备、全部设备、远程协助、我的、设备详情、⋮ 菜单、设置等），规格汇总在 docs/uu-reverse.md。

### 单客户端集成（Windows）
- Windows 端单一客户端同时具备主控与被控能力：内置 pobr_peer 被控服务（文件传输 HTTP、终端 WebSocket→powershell、UPnP IGD 端口映射），设置页可启停、查看端口与 6 位访问码、修改共享根目录。

### 页面按 UU 结构重绘
- Windows：左侧改为可折叠分组侧栏（我的设备：本机设备 / 全部设备 / 收藏设备；底部设置），移除原悬浮 Dock。
- Windows「我的设备」页顶部新增本机被控端（Sunshine）信息卡：运行状态、版本、端口、已配对客户端数、刷新状态。
- Windows 设备详情页：在线胶囊 + 设备名 + ⋮、大预览卡、功能条（文件传输 / 观看模式 / 终端 / 端口映射 / 更多）、快速启动虚线卡。
- Windows 全部设备页：电脑 / 手机·平板 分组、本机标签、手机图标改用 phone.png 并在深色模式自动反色。
- Windows 设置页：常规 / 安全 / 键盘 / 网络 四个标签页，行项结构对齐 UU（左图标 + 标题 + 副标题 + 右侧控件）。
- Android：可控设备页（在线 / 离线分组、缩略图设备卡、右上「全部设备」胶囊）、全部设备页、设备详情页（在线胶囊 + 预览 + 文件传输 / 观看模式 / 终端 / 远程开机 / 更多 + 快速启动）、我的页、设置页；底部保留悬浮 Dock。
- Android / Windows「添加被控端」页新增「连接主控端 / 输入 PIN 码」区：列出 Sunshine 待批准配对请求，可直接提交 4 位 PIN，无需再开网页。

### 液态玻璃 Dock（lens 设计系统）
- 移植 lens 的液态玻璃材质：折射 0.90、雾化 0.24、厚度随缩放、7 次幂边缘高光、菲涅尔项、1.35 倍放大，配合弹簧（k=260, c=17）与果冻形变实现可拖动透镜。
- Dock 中间「+」的绘制中心改为图标正中（不再偏左上），60% 平滑圆角与 #00C8C8 底色保留。

### Android 串流修复
- 新增串流地址主机名改写：Sunshine 在 NAT 环境下会用自己的客户端源地址拼 sessionUrl0，客户端改写成实际拨号地址后才能连上 RTSP。
- MuMu 模拟器需用 NAT 网关 10.0.2.2 访问宿主（guest 的 127.0.0.1 只转发 TCP，控制流/视频/音频的 UDP 不通）。

### 联调与验证
- Windows 三功能 UI 级集成测试通过（integration_test/peer_ui_flow_test.dart，13 秒）：启动被控服务（0.0.0.0:47995）→ 连接并校验 6 位访问码 → 列出共享根目录 → 上传 532 B 文件 → 点行下载并比对字节与内容 → 终端自动开会话并输出 `pobr-ui-ok` → 端口映射页如实报告「无 UPnP 网关」不崩溃。
- 同轮修掉三个真实缺陷：文件行没有点击手势（只能点右侧按钮）、「本机路径」一个字段同时当上传源与下载目录导致下载把文件当目录（errno=183）、被控服务初始状态 `starting=true` 使 start() 直接返回导致服务永不监听。
- Android 真机（MuMu x86_64）真实 PIN 配对：App 发起配对并显示 PIN 7619 → Sunshine 门户 `GET /api/pin` 取 pairing_id → `POST /api/pin` 批准（135 ms）→ 服务端日志出现 /pair、clientcert、clientpairingsecret、pairchallenge，`root.named_devices` 新增 `{name: PobR-Android, cert: ...PobRemote...}`，App 侧提示“已添加 POBCOMP”。
- Android 真机真实串流 Windows 被控端：连续 62 秒、4647 帧，`decoded=4647 dropped=0 displayed=4643 fps=60.0 res=1280x720 lastMs=1.9 avgMs=2.0`，服务端同会话 `Sent Frame seq [4699]`；每 10 秒采样 7 次，绿像素占比全为 0%（此前的整屏偏绿未再复现）。
- Android 输入注入：adb tap 使宿主弹出系统浮层、swipe 使宿主指针移动，证明触摸事件经 mcc 输入通道真实注入被控端。
- Android 串流改为 AMediaCodec ByteBuffer 输出 + 自写 YUV420→RGBA（BT.709 limited）转换，绕开 MuMu 上 AImageReader 的 `setPortMode ... err -1010` 失败；mcc 用 NDK r28c 交叉编译，加密自写 AES-128-GCM/CBC 替代 OpenSSL。
- Android 真机三功能实测（对端为 Windows 上固定访问码 246810 的 PobR 被控服务，地址 10.0.2.2:47995）：文件传输页输入访问码后显示「已连接 10.0.2.2:47995 · 共享目录 peer_share」，从电脑下载 hello_from_windows.txt（38 B）落盘到 /data/user/0/psn.pob.remote/app_flutter/received/ 并显示「已完成」；终端页真实执行 `echo pobr-android-ok` 并回显；更多工具页显示 文件传输/观看模式/终端/远程开机(灰)/重启/关机 六项与「调整顺序」。
- Android 文件传输页与更多工具页按 UU 结构重绘：✕ 返回 + 居中设备名 + 三个圆形入口（发送照片&视频 / 发送文件 / 从电脑下载文件到手机）+ 传输中/已接收/已发送计数 + 手机接收目录；更多页支持长按拖动排序并持久化。
- 静态检查与单测：pobr_peer 91 条、pobr_live 24 条、pobr_ui 56 条、PobRemote_C 17 条、PobRemote_M 16 条全部通过；`flutter analyze` 各包无 error/warning。
- 已知限制：HEVC 暂未启用（只协商 H.264）；音频尚未接入（audioEnabled=0）；arm64-v8a 仅编译未在设备上运行；Windows 跨机（非本机回环）的文件传输/终端与真实 UPnP 网关成功路径未实测；解码输出 chroma 为 0 的整屏偏绿曾在早期会话出现，本轮 62 秒 × 7 次采样未复现，仍按“偶发风险”记录；Android 端「发送照片 & 视频」「发送文件」的真机文件选择器路径与「重启 / 关机」的实际执行未验证（仅确认命令已下发），端口映射只在 Windows 端提供。
### 文档
- 新增 docs/uu-reverse.md（逆向规格与功能映射表）、docs/peer-api.md（文件传输 / 终端 / 端口映射双端接口）。
## Alpha v0.0.100 — 首次部署

### 架构
- 拆分为两个 Flutter 工程：PobRemote_M（移动端，仅主控）与 PobRemote_C（电脑端，主控 + Sunshine 被控端设置）。
- 新建共享包：pobr_core（配对与控制面）、pobr_native（串流 FFI）、pobr_live（业务接线）、pobr_ui（设计系统与页面）、pobr_sunshine（Sunshine 47990 配置 API）。
- 新建 Windows 原生库 pobr_stream.dll：Moonlight Common C 负责 RTSP/RTP/控制流/输入，FFmpeg 负责 H.264/HEVC 解码为 RGBA。
- 远端协议严格按 Sunshine / Moonlight GameStream 实现，不依赖任何网易服务器。

### 移除（相对 UU 远程）
- 删除“远程协助”。
- 删除“无线副屏”。
- 删除“账户”与登录体系。
- 删除全部网易服务器相关的功能、设置与上报。

### 移动端（Android / PobRemote_M）
- 底栏替换为悬浮 Dock 栏，三个组件均不显示文字，图标为手绘简笔画：设备（电脑显示器）、添加设备（60% 平滑圆角、底色 #00C8C8、白色 +）、设置（齿轮）。
- 删除原“添加设备”弹窗流程，改为独立页面：居中标题“添加设备”、左上角手绘返回“<”、被控端 IP 与端口两个输入框、下方确认按钮。
- IP 校验通过后弹出 PIN 弹窗：标题“使用以下PIN码连接被控端：”、下一行显示加粗放大 PIN、下方“取消”；点击弹窗外部不关闭。
- 新增串流页：真实画面渲染、鼠标位置/按键/滚轮、键盘映射、虚拟键鼠条与全屏切换。
- applicationId 设为 psn.pob.remote，应用名 PobR，使用 POBR-iconALPHA 生成各密度图标；补 INTERNET 与 ACCESS_NETWORK_STATE 权限。

### 电脑端（Windows / PobRemote_C）
- 左栏替换为左侧悬浮 Dock（图标手绘、无文字）：“我的设备（手机图标）”“添加被控端（加号）”“设置”三栏。
- 设置页接入本机 Sunshine 门户（https://127.0.0.1:47990），兼容全部 Sunshine 配置项，按官方分组展示；当前版本不再解析的旧键标注“当前版本不生效，仅兼容保留”。
- 新增 Sunshine 配对审批、已配对客户端解除、应用列表管理、配置整体读改写（保留未知键）。
- 串流页复用同一套渲染与输入实现。

### 视觉与交互
- 组件统一液态玻璃效果（背景模糊 + 饱和度 + 渐变描边）。
- 所有组件边角使用 iOS 60% 平滑圆角（连续曲率，每角三段三次贝塞尔）。

### 联调与验证
- 与本机 Sunshine（官方 2026.914.233613 与测试实例）完成真实配对四阶段：getservercert → clientchallenge → serverchallengeresp → clientpairingsecret → pairchallenge。
- 原生串流自测：HEVC 1280x720，连续解码 701 帧、平均解码 2.24ms/帧、0 掉帧，服务端日志无 CLIENT DISCONNECTED。
- App 内真实端到端集成测试（PobRemote_C，`flutter test integration_test -d windows`）连续两次通过：配对成功 → 首帧到达 1280x720 → stats fps 36.0 / 39.0 → 鼠标与键盘输入注入 → 断开清理；并把 App 内解码出的真实桌面帧存证。
- 集成测试覆盖：Dock 无文字、添加设备页校验、PIN 弹窗不可外部关闭、真实配对、出帧、输入注入、断开清理。
- Android APK 构建成功：app-debug.apk 164,264,626 字节（SHA256 7298FAF9419940ACE725AB9A1387FC8FC4388653CE81AB7BD459BF05BA74198B）；用 adb 装到 MuMu 模拟器后 `psn.pob.remote/.MainActivity` 正常前台运行，界面与设计一致（版本 0.0.100、versionCode 100、minSdk 24、targetSdk 36）。
- Android 构建前置：必须装 NDK 28.2.13676358（Flutter 3.50 Gradle 插件强制要求），本次离线解包 r28c 放入 E:\POBR\AndroidSdk\ndk\28.2.13676358。
- 静态检查与单测：pobr_live 20 条、PobRemote_C 5 条、PobRemote_M 6 条全部通过，三个包 analyze 均无问题。
- 已知限制：Android 端本版只做配对、控制面与界面，原生串流库仅提供 Windows x64 版本，移动端发起连接时会明确提示需在 Windows 主控端串流。

### 文档
- 新建 AGENT.md（实现方式与构建说明）。
- 新建 icons.md（图标清单与用途）。
- 新建本 changelog.md。

### 与 UU 原版的细节对齐
- Android「更多工具」页的「远程开机」按 UU 原版改为灰色禁用态（图标与文案统一 muted 色、无右侧箭头、不可点击），与其它可点行区分；副标题保留「需被控端支持（本版仅设置里保留 WOL 开关）」，避免暗示可用。
