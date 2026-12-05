# pobr_sunshine

Sunshine（被控端）网页控制台 HTTP API 的 Dart 封装。事实源是 Sunshine 源码
`src/confighttp.cpp` / `src/config.cpp` / `src/config.h`（本仓库工作副本：
`E:\POBR\_src\Sunshine-master\Sunshine-master\src`）。

## 安装 / 使用

```dart
import 'package:pobr_sunshine/pobr_sunshine.dart';

final client = SunshineClient('https://127.0.0.1:47990', 'admin', 'password');
try {
  final config = await client.getConfig();   // 全量配置（强类型 + extra 兜底）
  config.port = 47989;
  await client.saveConfig(config);           // 全量覆盖写回 sunshine.conf

  final apps = await client.getApps();
  await client.saveApps(apps);               // 按 name 对齐做增删改

  final state = await client.getState();     // 版本 + 已配对客户端
  final running = await client.isRunning(); // 轻量探测，连不上返回 false
  final pairings = await client.getPendingPairings();
  if (pairings.isNotEmpty) {
    await client.submitPin(pairings.first.id, '1234', 'MyPhone');
  }
  await client.deleteClient(state.clients.first.uuid); // 解配对
} finally {
  client.close();
}
```

## 鉴权与 CSRF（已核对源码，不是猜的）

* **HTTP Basic Auth**：`confighttp.cpp:648-689` 的 `authenticate()` 解析
  `Authorization: Basic base64(user:pass)`，用户名忽略大小写，密码比较
  `hex(sha256(密码 + salt))`。**没有 `/api/login`，没有 session cookie。**
* **CSRF**：`confighttp.cpp:849-906` 里，请求既没有 `Origin` 也没有 `Referer`
  时直接放行（源码注释明确点名 curl 这类非浏览器客户端）。本客户端不发这两个头，
  因此不需要 `X-CSRF-Token`。
* 未设置用户名时服务端会重定向到 `/welcome`（源码写 302，本机实测 307），
  客户端把它翻译成 `SunshineNotConfiguredException`（因此请求关闭了自动跟随重定向）。
* 所有带请求体的 POST/DELETE 都发送 `Content-Type: application/json`，
  否则服务端返回 400 "Content type mismatch"（`confighttp.cpp:737-761`）。

## 自签 HTTPS

Sunshine 默认用 `credentials/cacert.pem` 自签证书。客户端用 `dart:io HttpClient`，
默认 `badCertificateCallback` 接受任意证书；需要严格校验时传
`allowSelfSignedCertificates: false`。

## 保存配置的语义（重要）

`POST /api/config` 是**整体覆盖** `sunshine.conf`，不是增量合并
（`confighttp.cpp:1624-1662`，服务端跳过 null 与空字符串）。所以：

1. 先 `getConfig()`；
2. 只改需要的字段；
3. 再 `saveConfig()`。

`SunshineConfig` 会把当前版本**不认识**的键（包括本机旧版遗留的 `resolutions`、
`fps`、`display_device_prep`、`usb_forwarding_enabled`、`setup_wizard_completed`、
`widget_token_configured`）保存在 `extra` 或对应字段里，保存时原样写回，读-改-写不丢配置。

字段为 `null` 表示“文件里没有这个键，使用 Sunshine 默认值”；`SunshineConfig.defaults()`
会填充官方默认值，可用于“恢复默认”。

## 配置覆盖范围（108 个键）

`SunshineConfig` 的字段与 `sunshine.conf` 的键一一对应，全部强类型 + 中文注释：

* **102 个**是 `config.cpp:1663-2011` 真正解析的键（`qp`、`hevc_mode`、`nvenc_twopass`、
  `dd_configuration_option`、`ping_timeout`、`keybindings`、`port`、`locale` …）；
* **6 个**是本机旧版/Apollo 遗留、本版 Sunshine 不解析但会原样保留的键：
  `resolutions`、`fps`、`display_device_prep`、`usb_forwarding_enabled`、
  `setup_wizard_completed`、`widget_token_configured`，它们也有类型化字段，读-改-写不丢；
* 其余任何未知键进 `config.extra`（`Map<String, String>`），`toSunshineMap()` 原样写回。

写法与 Sunshine 完全一致：布尔写 `enabled`/`disabled`，列表写 `[a,b]`
（`resolutions`/`fps`/`keybindings`，扫描码用 `0x10` 十六进制），
`csrf_allowed_origins` 是纯逗号分隔（无方括号），`global_prep_cmd` 与
`dd_mode_remapping` 是 JSON 字符串。25 个枚举都带 `wire`（写盘字面量）与中文
`label`（可直接渲染下拉框），例如 `DdConfigurationOption.ensureOnlyDisplay.wire ==
'ensure_only_display'`。

`config.validate()` 返回中文问题列表（`saveConfig` 默认调用，失败抛
`SunshineValidationException` 且不发请求）：`port` 1019..65514、`packetsize`
0 或 200..65535、`fec_percentage` 0..100、`qp` 0..63、`min_threads` 1..65535、
`vk_rc_mode` ∈ {0,1,2,4}、`dd_wa_hdr_toggle_delay` 0..3000、
`max_stream_resolution` 必须 `<宽>x<高>`、`keybindings` 必须偶数个且 0..0xFFFF、
`csrf_allowed_origins` 必须 `https://` 开头等。

## 建议的 UI 分组

与 Sunshine 网页控制台的 `config_tabs.json` 一致，按 13 组渲染：

| 分组 | 字段 |
| --- | --- |
| 常规 general | `locale`、`sunshine_name`、`min_log_level`、`global_prep_cmd`、`notify_pre_releases`、`system_tray` |
| 输入 input | `controller`、`gamepad_driver`、`gamepad`、`ds4_back_as_touchpad_click`、`motion_as_ds4`、`touchpad_as_ds4`、`virtualhid_randomize_mac`、`back_button_timeout`、`keyboard`、`key_repeat_delay`、`key_repeat_frequency`、`always_send_scancodes`、`key_rightalt_to_key_win`、`mouse`、`high_resolution_scrolling`、`native_pen_touch`、`keybindings` |
| 音频/显示 av | `audio_sink`、`virtual_sink`、`stream_audio`、`install_steam_audio_drivers`、`external_audio`、`adapter_name`、`output_name`、`dd_configuration_option`、`dd_resolution_option`、`dd_manual_resolution`、`dd_refresh_rate_option`、`dd_manual_refresh_rate`、`dd_hdr_option`、`dd_wa_hdr_toggle_delay`、`dd_config_revert_delay`、`dd_config_revert_on_disconnect`、`dd_mode_remapping`、`max_bitrate`、`max_stream_resolution`、`minimum_fps_target` |
| 网络 network | `upnp`、`address_family`、`bind_address`、`port`、`origin_web_ui_allowed`、`csrf_allowed_origins`、`external_ip`、`lan_encryption_mode`、`wan_encryption_mode`、`ping_timeout`、`packetsize`、`dscp_tagging` |
| 文件 files | `file_apps`、`credentials_file`、`log_path`、`pkey`、`cert`、`file_state` |
| 高级 advanced | `fec_percentage`、`qp`、`min_threads`、`hevc_mode`、`av1_mode`、`mpeg2_mode`、`h263p_mode`、`capture`、`fp16_sdr_gamma_encoded`、`encoder` |
| NVENC | `nvenc_preset`、`nvenc_twopass`、`nvenc_spatial_aq`、`nvenc_vbv_increase`、`nvenc_realtime_hags`、`nvenc_split_encode`、`nvenc_latency_over_power`、`nvenc_opengl_vulkan_on_dxgi`、`nvenc_h264_cavlc` |
| QSV | `qsv_preset`、`qsv_coder`、`qsv_slow_hevc` |
| AMD | `amd_usage`、`amd_rc`、`amd_enforce_hrd`、`amd_max_au_size`、`amd_quality`、`amd_preanalysis`、`amd_vbaq`、`amd_coder` |
| VideoToolbox | `vt_coder`、`vt_realtime` |
| VAAPI | `vaapi_blbrc`、`vaapi_quality`、`vaapi_rc`、`vaapi_strict_rc_buffer` |
| Vulkan | `vk_tune`、`vk_rc_mode`、`vk_quality` |
| 软件编码 sw | `sw_preset`、`sw_tune` |

旧版遗留键（`resolutions`、`fps`、`display_device_prep`、`usb_forwarding_enabled`）
建议放在“高级”分组底部并标注“旧版键，当前 Sunshine 不解析，仅原样保留”。

## 端点对照

| 方法 | 路径 | 客户端方法 | 源码 |
| --- | --- | --- | --- |
| GET | /api/config | `getConfig()` | confighttp.cpp:1570 |
| POST | /api/config | `saveConfig()` | confighttp.cpp:1624 |
| GET | /api/apps | `getApps()` / `getAppsFile()` | confighttp.cpp:1084 |
| POST | /api/apps | `saveApp()` / `saveApps()` | confighttp.cpp:1270 |
| DELETE | /api/apps/{index} | `deleteApp()` | confighttp.cpp:1365 |
| POST | /api/apps/close | `closeApp()` | confighttp.cpp:1339 |
| GET | /api/clients/list | `getClients()` | confighttp.cpp:1416 |
| POST | /api/clients/unpair | `deleteClient()` | confighttp.cpp:1499 |
| POST | /api/clients/unpair-all | `unpairAll()` | confighttp.cpp:1543 |
| POST | /api/clients/update | `updateClient()` | confighttp.cpp:1445 |
| GET | /api/pin | `getPendingPairings()` | confighttp.cpp:1900 |
| POST | /api/pin | `submitPin()` | confighttp.cpp:1981 |
| DELETE | /api/pin | `cancelPairing()` | confighttp.cpp:1930 |
| GET | /api/configLocale | `getLocale()` | confighttp.cpp:1598 |
| GET | /api/csrf-token | `getCsrfToken()` | confighttp.cpp:1062 |
| GET | /api/logs | `getLogs()` | confighttp.cpp:1799 |
| POST | /api/password | `savePassword()` | confighttp.cpp:1831 |
| POST | /api/reset-display-device-persistence | `resetDisplayDevicePersistence()` | confighttp.cpp:2032 |
| POST | /api/reset-portal-token | `resetPortalToken()` | confighttp.cpp:2058 |
| POST | /api/restart | `restart()` | confighttp.cpp:2093 |

> `isRunning()` 没有专用端点：用**免鉴权**的 `GET /api/configLocale` 探测，
> 收到任何 HTTP 响应（含 401/403）都算“在运行”，只有连接被拒绝/超时才返回 `false`。

没有封装（本包用不到）：`/api/browse`、`/api/covers/*`、`/api/permissions*`、
`/api/virtual-input/*`、`/assets/*`、`/images/*`、`/welcome`、`/logout`。

## 测试

```
set PUB_CACHE=E:\POBR\.pub-cache
E:\POBR\flutter\bin\cache\dart-sdk\bin\dart.exe pub get --offline
E:\POBR\flutter\bin\cache\dart-sdk\bin\dart.exe test
```

测试用 `dart:io HttpServer` 起假服务器，按 confighttp.cpp 的真实路由与 JSON
结构返回，覆盖 getConfig / saveConfig / getApps / saveApps / submitPin /
deleteClient / restart 等路径。
