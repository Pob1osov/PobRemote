# UU 远程 v4.49.0 APK 解包规格（Alpha v0.0.115 界面重绘依据）

> 取证对象：`E:\POBR\AgentFiles\uuyc_4.49.0.apk`
> SHA256 `00E11E64198EA55825A14083927CB8D9B64D57CE03712A827D72C4B5E14179C1`
> 28,683,466 B；`com.netease.uuremote` versionCode 449000 / versionName 4.49.0；
> minSdk 26 / targetSdk 35 / compileSdk 37。
> 本文件只记录**解包得到的**事实与据此落地的映射；推断处标「（推断）」。

## 1. 解包产物

| 路径 | 内容 |
| --- | --- |
| `E:\POBR\_src\uu449\` | APK 原始解包（2,305 个文件）：`classes.dex` 9.35 MB、`classes2.dex` 9.15 MB、`resources.arsc` 2.94 MB、`AndroidManifest.xml`、`assets/`、`lib/arm64-v8a/` |
| `E:\POBR\_src\uu449_res\` | `aapt2 dump` 结果：`resources.txt`（42,674 行）、`strings.txt`（15,750 行）、`manifest.txt`（851 行）、`colors.txt`（483 条颜色）、`dimens.txt`（821 条尺寸）、`strings_app.txt`（1,808 条应用文案）、`strings_ui.txt`（905 条界面/串流文案）、`keyboards.txt`（键盘布局摘要）、`icons_inventory.csv`（374 张贴图清单） |
| `E:\POBR\_src\uu449_jadx\sources\` | jadx 1.5.2 反编译（15,153 个 .java，无资源）。页面主体在 `com.remote.app.ui.*`（XML/View 体系）；Compose 首页在混淆包内，未逐类还原 |

工具：`E:\POBR\AndroidSdk\build-tools\36.1.0\aapt2.exe`、`E:\POBR\_tools\jadx\bin\jadx.bat`（v1.5.2，本次新下载）。

## 2. 资源表（`resources.arsc`）

`type` 分布：anim 55、animator 43、array 2、attr 1585、bool 9、**color 1075**、**dimen 821**、drawable 817、font 1、fraction 6、id 1681、integer 78、interpolator 18、layout 252、mipmap 1、navigation 8、plurals 1、raw 4、**string 1992**、style 1333、transition 16、xml 5。

资源名与文件名均被混淆（`layout/ab`、`drawable/a0`），因此按**值**而非名字取证。

### 2.1 颜色（节选，完整见 `colors.txt`）

| 用途 | APK 条目 | 值 |
| --- | --- | --- |
| 品牌主色（选中 / 开关 ON / 分段选中 / 链接） | `color/brand1_2`、`Brand1`、`text_link` | `#3A7BFC` |
| 品牌深色（链接按下） | `color/brand2_font`、`Brand2` | `#0B66DD` |
| 品牌按下态 | `color/brand7` | `#275BD6` |
| 浅蓝填充（本机标签 / 选中胶囊底） | `color/brand1` | `#E8F2FF` |
| 浅蓝描边 | `color/brand3` | `#B5D3FF` |
| 浅蓝文字 | `color/brand4` | `#8CB8FF` |
| 在线 | `color/connect_status_connected` | `#00E569` |
| 警示橙 | `color/connect_status_ready` | `#F57C2C` |
| 危险 | `color/red1` | `#E63E2A` |
| 错误 | `color/error` | `#FA4B5A` |
| 页面底色 | `color/Brand6` | `#F0F4F7` |
| 卡片 | `color/white` | `#FFFFFF` |
| 次级卡片 | `color/grey8` | `#F2F4F8` |
| 胶囊 / 按下态 | `color/grey7` | `#E9ECF1` |
| 分隔线 | `color/grey6` | `#E5E7EA` |
| 禁用描边 | `color/grey5` | `#D0D2D6` |
| 禁用文字 / 右箭头 | `color/grey4` | `#B0B3B8` |
| 说明文字 | `color/grey3` | `#8A8D91` |
| 次要文字 | `color/grey2` | `#626269` |
| 主文字 | `color/grey1` | `#040B18` |
| 深色页面底 | `color/bg100` | `#111114` |
| 深色卡片 | `color/bg200` | `#16161A` |
| 深色次级卡片 | `color/bg300` | `#1C1C20` |
| 深色胶囊 | `color/bg400` | `#28282F` |
| 深色分隔线 | `color/custom_6` | `#585866` |

串流控制层（左侧 HUD、右侧工具轨、抽屉、键盘浮层）不在 `resources.arsc` 里着色，取自真机实测（`E:\POBR\_e2e\uu_rc\report.md` 第 6 节）：面板 `#2E2E2E`、分组卡片 `#3C3C3C`、次级卡片 `#4A4A4A`、快捷键卡片 `#2D2D2D`、键帽 `#3A3A3A`、主文字 `#FFFFFF`、次级 `#B0B0B0`、说明 `#9A9A9A`、警示描边 `#C8791E`、Tab 选中字 `#3D8BFD`。

### 2.2 尺寸

`dimen` 共 821 条，值域集中在 0/1/2/4/6/8/10/12/14/16/18/20/24/28/32/36/40/44/48/56/60/64/72/80/96/120/128/167/180/238/264/270/280/296/320/400/584/600/720 dp 与 11/12/13/14/15/16/18/20/22/24/28/34/44 sp。

串流页版式（真机 1600×720 实测 → 逻辑像素）：

| 项 | 实测 | 逻辑 |
| --- | --- | --- |
| 左侧 HUD 宽 | 150 px | 75 |
| 右侧工具轨宽 | 110 px | 55 |
| 快捷宫格 | 118×88 px，间距 20 | 59×44，间距 10 |
| 抽屉宽度 | 519 px（32.4%） | 屏宽 × 0.32 |
| 抽屉列表行高 | 104 px | 52 |
| 卡片圆角 | 16 | 8 |
| 键帽圆角 | 10 | 5 |
| 快捷键卡片圆角 | 12 | 6 |

## 3. 贴图（`assets/composeRes/**/drawable/`）

共 374 张 png/webp，按模块分布：api-device 25、app 292、kmp-keyboard 19、kmp-widget 16、plugin-account 7、plugin-cloud 4、plugin-file 1、plugin-member 1、plugin-notification 5、plugin-scan 3、plugin-upgrade 1。

**复制进工程**：288 张 → `packages/pobr_ui/assets/uu/<模块>__<文件名>`（清单见 `_src\uu449_res\icons_inventory.csv`）。

**剔除 86 张**（与网易服务器 / 会员 / 支付 / 账号 / 云服务相关，全部未进入工程）：

- 会员与计费：`ic_vip_badge_18/20`、`ic_member_crown_15`、`ic_member_vip_15`、`ic_uu_coin`、`ic_toolbar_u_coin`、`ic_home_profile_ucoin`、`ic_limited_free_badge_18/20/22`、`ic_home_profile_coupon`、`ic_home_profile_balance_bg`、`ic_home_profile_consumption*`、`img_home_profile_member_bg`、`img_privilege_guide_header_*`、`img_campaign_dialog_*`、`ic_member_warn_36`
- 账号与登录：`ic_home_profile_avatar*`、`ic_home_mine*`、`ic_home_profile_*`（msg / customer / feedback / debug / file / scan / setting / plate_*）、`ic_wechat_login`、`splash_logo`、`logo`
- 云服务：`ic_cloud_disk_*`、`ic_cloud_pc_*`、`cloud_pc_queue`、`ic_add_cloud_pc`、`icon_cloud_pc_*`、`img_fallback_cloud_pc`、`ic_notify_cloud_*`、`icon_wow*`、`ic_wow_*`
- 远程协助 / 副屏 / 扫码 / 推送：`ic_assist_*`、`bg_remote_assistance`、`assist_saved_device*`、`ic_casting_controller_20`、`ic_controller_casting`、`ic_scan_*`、`ic_open_notify`、`ic_notification`
- 活动与其它：`ic_new_badge`、`icon_ai_assistant`、`ic_upgrade_app`、`ic_home_assist*`、`ic_home_cloud_pc*`

剔除后 `packages/pobr_ui/assets/uu/` 内 288 张全部为界面绘制用图（设备平台、壁纸、工具栏、功能条、键盘键帽、指针、文件类型、状态反馈）。

## 4. 键盘布局（`assets/fullkeyboard/*.json` 与 `assets/keyboard/*.json`）

`fullkeyboard`（完整 108 键）：

| 文件 | 行数 | 键数 |
| --- | --- | --- |
| `win_full_keyboard_main.json` | 6 | 74 |
| `full_keyboard_func.json` | 5 | 13 |
| `full_keyboard_num.json` | 5 | 14 |

每键字段：`keyCode`（Android KeyEvent 码）、`displayName`、`width`（相对单位）、`startMargin`（相对单位）；每行另有 `height` / `topMargin`。例如主键区首行 `Esc(111) F1..F12(131..142)`，F1/F5/F9 前 `startMargin=5.1117`；末行 `Ctrl(113) Win(117) Alt(57) Space(62, width=7.38) Alt(58) Win(118) Menu(82) Ctrl(114)`。

`keyboard`（移动端屏幕键盘）：`remote_keyboard_main_win`、`remote_keyboard_landscape_win`、`remote_keyboard_pad`、`remote_keyboard_symbol_win`、`remote_keyboard_fn`、`terminal_keyboard_page1/2`。

`assets/key_codes.json`：Android 键码表（A=29 … 0=7、F1=131 … F12=142、Esc=111、Tab=61、Space=62、Enter=66、Back=67、Ctrl=113、Alt=57、Shift=59、Win=117 等）。

**落地**：`packages/pobr_ui/lib/src/uu/uu_keyboard_layout.dart` 由 `tools/gen_uu_keyboard.ps1` 从上述 JSON 生成，逐键保留四个字段，并给出 `uuWindowsVirtualKey(androidCode)` 换算 Windows 虚拟键码（无法映射时返回 null，界面如实提示）。键盘浮层第三页「电脑键盘」已按这套原版阵列排版（主键区 / 功能键 / 小键盘三板块，共 101 键），浮层占屏高 2/3、上方 1/3 留给被控端画面。

## 5. 清单与权限

- Application：`com.remote.app.BlinkApplication`；入口 `com.remote.app.ui.activity.LaunchActivity`。
- 页面 Activity：`ComposeMainActivity`、`ComposeHostActivity`、`ScreenActivity`（串流）、`ControlledStatusActivity`、`AiChatActivity`、`TerminalActivity`、`AndroidControlRequestActivity`。
- 与网易服务器相关的 Activity（**不落地**）：`WXPayEntryActivity` / `WXEntryActivity`、`AlipayResultActivity` / `H5PayActivity` / `H5AuthActivity` / `PayResultActivity` / `APayEntranceActivity`、`BridgeWebActivity` / `WebActivity`、`DeepLinkActivity`、`ScanCodeActivity`、`FeedbackActivity`、`com.netease.ntunisdk.CommonSdkProxyActivity`、各厂商 Push Activity。
- 权限中与网易服务绑定、本工程不申请：`com.netease.uuremote.push.permission.MESSAGE`、`com.netease.uuremote.permission.*`（ngpush / PROCESS_PUSH_MSG / PUSH_PROVIDER / MIPUSH_RECEIVE / C2D_MESSAGE）、`com.meizu.*`、`com.hihonor.push.*`、`com.asus.msa.SupplementaryDID.ACCESS`、`INSTALL_PACKAGES` / `REQUEST_INSTALL_PACKAGES`、`READ_PHONE_STATE`、`CAMERA`、`RECORD_AUDIO`、`SYSTEM_ALERT_WINDOW`、`FOREGROUND_SERVICE_MEDIA_PROJECTION`。

## 6. 文案

`strings_app.txt` 1,808 条中，与界面绘制直接相关的 905 条在 `strings_ui.txt`（工具栏、显示、安全、外设、更多、自动隐藏、键盘、快捷键、手势指南等）。

**落地时剔除的网易服务文案**：账号 / 登录 / 卡券 / U币余额 / 充值 / 会员 / 云电脑 / 云盘 / AI 云电脑 / 魔兽世界排队提醒 / 在线客服 / 消息中心 / 远程协助 / 设备 ID 与验证码 / 无线副屏 / 超级屏 / 安全中转连接 / 自动解锁被控端（网易侧加密存储）/ 隐私屏保上传 / 扫码 / 推送通知。

**保留并映射的文案**：可控设备 / 全部设备 / 在线设备 / 离线设备 / 本机 / 进入桌面 / 快速启动 / 文件传输 / 观看模式 / 终端 / 远程开机 / 更多 / 设置 / 常规 / 退出远控 / 旋转屏幕 / 声音 / 仅观看 / 屏幕触控 / 鼠标指针 / 按键映射 / 显示 / 更多 / 自动隐藏工具栏（按键映射启用时隐藏 / 全局隐藏 / 不隐藏）/ 操控指南 / 帧率与画面 / 30·60·90·144 帧 / 预设画质 / 自定义码率 / 极致省流 / 超清画质 / 多显示屏管理 / 网络状态 / 输入法 / 快捷键 / 电脑键盘。

## 7. PobR 落地映射

| APK 事实 | PobR 落地 | 位置 |
| --- | --- | --- |
| `color/*` 令牌 | `UuTokens`（逐条抄录，未自造数值） | `lib/src/uu/uu_tokens.dart` |
| 页面骨架 / 卡片 / 列表行 / 开关 / 分段 / 弹层 | `UuPageScaffold` `UuCard` `UuListRow` `UuSwitch` `UuSegmented` `UuSheet` … | `lib/src/uu/uu_kit.dart` |
| 288 张原版贴图 | `UuAssets` 常量 + `UuAssetIcon`（可染色 / 反色） | `lib/src/uu/uu_assets.dart` |
| 设备平台图标与壁纸 | 缩略图、平台角标、平台图标 | `lib/src/mobile/mobile_device_thumb.dart` |
| 首页「可控设备」版式 | 大标题 + 全部设备胶囊 + 在线/离线分组 + 白卡 | `lib/src/mobile/mobile_devices_view.dart` |
| 全部设备页版式 | 返回 + 居中标题 + 平台分组 + 本机标签 | `lib/src/mobile/mobile_all_devices_page.dart` |
| 设备详情页版式 | 在线胶囊 + 16:9 预览卡 + 五格功能条 + 快速启动虚线卡 | `lib/src/mobile/mobile_device_detail_page.dart` |
| 我的页版式 | 头像 + 本机名 + 白卡列表（无账号体系、无退出登录） | `lib/src/mobile/mobile_mine_page.dart` |
| 设置页版式 | 返回 + 居中标题 + 三标签 + 行项（左图标/标题/副标题/控件） | `lib/src/pages/mobile_settings_page.dart` |
| 文件传输 / 终端 / 更多工具 / 添加设备 | 同一套 `Uu*` 组件重绘，逻辑与 key 原样保留 | `mobile_files_page.dart` `mobile_terminal_page.dart` `mobile_more_page.dart` `add_device_page.dart` |
| 串流工具轨 4 项图标 | `ic_toolbar_control_center_24` / `keyboard_24` / `desktop_24` / `expand_windows_24` | `lib/src/pages/stream_ui/stream_tool_rail.dart` |
| 串流 HUD 渐变暗化 | 左/右渐变 scrim，无面板底色 | `lib/src/pages/stream_ui/stream_hud.dart` |
| 操作抽屉版式 | `#2E2E2E` 面板 + `#3C3C3C` 卡片 + 快捷宫格 + 子页 | `lib/src/pages/stream_ui/stream_control_drawer.dart` |
| 键盘浮层版式 | 三 Tab（蓝字 + 4px 下划线）+ 圆形关闭钮 + `#3A3A3A` 键帽 | `lib/src/pages/stream_ui/stream_keyboard_overlay.dart` |

**保留的 PobR 自有形态**（用户指定，不改成 UU 版式）：底部悬浮 Dock（设备 / 加号 / 齿轮，lens 液态玻璃）、等比画面 + 黑边与按矩形映射触控、CrossDesk / Sunshine 双传输路径、真实 peer 文件传输与终端。

## 8. 输入模式取证（v0.0.115 界面重绘轮·续）

| APK 字符串 | 值 | 落地 |
| --- | --- | --- |
| `string/touch_mode` | 屏幕触控 | `StreamInputMode.touch`：落点直接映射，按住拖动等同左键拖动 |
| `string/pointer_mode` | 鼠标指针 | `StreamInputMode.mouse`：绝对定位 + 长按 600ms 转右键 |
| `string/multi_touch_mode` / `init_multi_touch` | 平板触控模式 / 已开启平板触控模式 | `StreamInputMode.tablet`：每指独立下发 `LI_TOUCH_EVENT_*`（`com.remote.proto.MultiTouchEvent`） |
| `string/virtual_mouse` | 虚拟鼠标 | `StreamInputMode.virtualMouse`：屏幕指针 + 左键/滚轮/右键浮条（`com.remote.proto.VirtualMouseSwitchReq`） |
| `string/multi_touch_unavailable` | 被控端系统平板模式功能不可用。 | 链路不支持时如实提示，不造假 |
| `string/open_multi_touch_mode_tip` | 支持多点触控，建议玩原神、杀戮尖塔等游戏触屏版时开启。 | 模式说明文案来源 |

实现要点：
- 平板触控走原生 `pobr_stream_send_touch`（转发 mcc `LiSendTouchEvent`），能力位查 `pobr_stream_host_feature_flags`（`x-ss-general.featureFlags` bit 0x01）。被控端 Sunshine 需 `native_pen_touch = true` 才置位（`Sunshine-master/src/platform/windows/input.cpp:1337`）。
- CrossDesk 链路（`libcrossdesk_android.so` 的 `nPointer` flag 0..8）只有单点指针，`supportsMultiTouch` 恒为 false。

## 9. 未取证 / 存疑

1. Compose 首页在混淆包内（`F0/C0485w.java` 是唯一命中 `Composable` 的文件），首页与「我的」页的精确布局靠真机截图 `E:\POBR\_e2e\uu_rc\00_home.png` 与 `docs/uu-reverse.md` 复原，未逐行反编译。
2. 抽屉「安全」「外设」「高级选项」三页的开关行为本次仍标注「尚未接入」，未新增假开关。
3. 键盘 `assets/keyboard/*.json`（原版移动端屏幕键盘，含输入法工具行与 123 符号层）尚未落地；当前键盘浮层第一页仍调用系统输入法。
4. 贴图在深色模式下的原版着色未逐张比对；本实现按「黑色线性图标 → 染文字色 / 反色」统一处理。
