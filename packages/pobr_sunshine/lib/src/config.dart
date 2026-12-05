import 'dart:convert';

import 'codec.dart';
import 'config_enums.dart';

export 'config_enums.dart';

/// 全局准备命令中的一条（键 `global_prep_cmd`，config.cpp:1441-1465）。
///
/// 配置文件里保存为 JSON 数组字符串，例如：
/// `[{"do":"cmd /c echo hi","undo":"","elevated":false}]`
class GlobalPrepCmd {
  /// 构造一条全局准备命令。
  GlobalPrepCmd({this.doCommand = '', this.undoCommand = '', this.elevated = false});

  /// 串流开始前执行的命令（字段 `do`）。
  String doCommand;

  /// 串流结束后执行的撤销命令（字段 `undo`）。
  String undoCommand;

  /// 是否以管理员权限执行（字段 `elevated`）。
  bool elevated;

  /// 从 JSON 对象解析，缺失字段按 Sunshine 的默认值处理。
  factory GlobalPrepCmd.fromJson(Map<String, dynamic> json) => GlobalPrepCmd(
        doCommand: json['do']?.toString() ?? '',
        undoCommand: json['undo']?.toString() ?? '',
        elevated: parseConfigBool(json['elevated']) ?? false,
      );

  /// 序列化为 apps.json / sunshine.conf 里的 `{do,undo,elevated}` 结构。
  Map<String, dynamic> toJson() => <String, dynamic>{
        'do': doCommand,
        'undo': undoCommand,
        'elevated': elevated,
      };

  @override
  String toString() => 'GlobalPrepCmd(do: ' + doCommand + ', elevated: ' + elevated.toString() + ')';
}

/// 显示模式重映射中的一条规则（`dd_mode_remapping` 的元素）。
///
/// 表示“当客户端请求 requested_* 时，实际使用 final_*”。
class ModeRemappingEntry {
  /// 构造一条重映射规则。
  ModeRemappingEntry({
    this.requestedResolution,
    this.requestedFps,
    this.finalResolution,
    this.finalRefreshRate,
  });

  /// 客户端请求的分辨率，如 `1920x1080`（字段 `requested_resolution`）。
  String? requestedResolution;

  /// 客户端请求的刷新率，如 `60`（字段 `requested_fps`）。
  String? requestedFps;

  /// 实际下发的分辨率（字段 `final_resolution`）。
  String? finalResolution;

  /// 实际下发的刷新率（字段 `final_refresh_rate`）。
  String? finalRefreshRate;

  /// 从 JSON 对象解析。
  factory ModeRemappingEntry.fromJson(Map<String, dynamic> json) => ModeRemappingEntry(
        requestedResolution: json['requested_resolution']?.toString(),
        requestedFps: json['requested_fps']?.toString(),
        finalResolution: json['final_resolution']?.toString(),
        finalRefreshRate: json['final_refresh_rate']?.toString(),
      );

  /// 序列化为 Sunshine 认识的 JSON 对象。
  Map<String, dynamic> toJson() => <String, dynamic>{
        'requested_resolution': requestedResolution ?? '',
        'requested_fps': requestedFps ?? '',
        'final_resolution': finalResolution ?? '',
        'final_refresh_rate': finalRefreshRate ?? '',
      };
}

/// 显示模式重映射表（键 `dd_mode_remapping`，config.cpp:680-705）。
///
/// 三组规则分别作用于：混合模式、仅改分辨率、仅改刷新率。
class ModeRemapping {
  /// 构造空的（无重映射）表。
  ModeRemapping({
    List<ModeRemappingEntry>? mixed,
    List<ModeRemappingEntry>? resolutionOnly,
    List<ModeRemappingEntry>? refreshRateOnly,
  })  : mixed = mixed ?? <ModeRemappingEntry>[],
        resolutionOnly = resolutionOnly ?? <ModeRemappingEntry>[],
        refreshRateOnly = refreshRateOnly ?? <ModeRemappingEntry>[];

  /// 分辨率与刷新率都重映射时使用的规则。
  List<ModeRemappingEntry> mixed;

  /// 仅重映射分辨率时使用的规则。
  List<ModeRemappingEntry> resolutionOnly;

  /// 仅重映射刷新率时使用的规则。
  List<ModeRemappingEntry> refreshRateOnly;

  /// 是否一条规则都没有。
  bool get isEmpty =>
      mixed.isEmpty && resolutionOnly.isEmpty && refreshRateOnly.isEmpty;

  /// 从配置文件里的 JSON 字符串解析；非法内容返回空表。
  factory ModeRemapping.fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return ModeRemapping();
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return ModeRemapping();
      List<ModeRemappingEntry> read(String key) {
        final Object? list = decoded[key];
        if (list is! List) return <ModeRemappingEntry>[];
        return list
            .whereType<Map<String, dynamic>>()
            .map(ModeRemappingEntry.fromJson)
            .toList();
      }

      return ModeRemapping(
        mixed: read('mixed'),
        resolutionOnly: read('resolution_only'),
        refreshRateOnly: read('refresh_rate_only'),
      );
    } on FormatException {
      return ModeRemapping();
    }
  }

  /// 序列化为配置文件里的 JSON 字符串（与网页控制台完全一致的键名）。
  String toJsonString() => jsonEncode(<String, dynamic>{
        'mixed': mixed.map((ModeRemappingEntry e) => e.toJson()).toList(),
        'resolution_only':
            resolutionOnly.map((ModeRemappingEntry e) => e.toJson()).toList(),
        'refresh_rate_only':
            refreshRateOnly.map((ModeRemappingEntry e) => e.toJson()).toList(),
      });

  @override
  String toString() =>
      'ModeRemapping(mixed: ' + mixed.length.toString() + ', resolutionOnly: ' + resolutionOnly.length.toString() + ', refreshRateOnly: ' + refreshRateOnly.length.toString() + ')';
}

/// Sunshine 全量配置，对应被控端 `sunshine.conf` 与 `GET/POST /api/config`。
///
/// 编码约定（来自 confighttp.cpp:1570-1662 与 config.cpp 的真实实现）：
/// * 所有键都是**顶层字符串键值**，没有嵌套结构；
/// * 字段为 `null` 表示“配置文件里没有这个键”，此时提交配置不会写该键，
///   Sunshine 使用自己的默认值；
/// * 未知键（包括本机旧版遗留的 `resolutions`/`fps` 等之外的任意键）保存在
///   [extra] 里，保存时会原样写回，保证读-改-写不丢配置；
/// * 写入布尔值统一用 `enabled`/`disabled`，与网页控制台一致。
class SunshineConfig {
  /// 构造一份空配置（所有字段为 `null`，即全部使用 Sunshine 默认值）。
  SunshineConfig();

  /// 构造一份填充了 Sunshine 官方默认值的配置（用于“恢复默认”与 UI 初始值）。
  factory SunshineConfig.defaults() {
    final SunshineConfig c = SunshineConfig();
    // 视频编码
    c.qp = 28;
    c.hevcMode = HevcMode.auto;
    c.av1Mode = Av1Mode.auto;
    c.mpeg2Mode = Mpeg2Mode.auto;
    c.h263pMode = H263pMode.auto;
    c.minThreads = 2;
    c.maxStreamResolution = '';
    c.swPreset = SwPreset.superfast;
    c.swTune = 'zerolatency';
    c.nvencPreset = 1;
    c.nvencVbvIncrease = 0;
    c.nvencSpatialAq = false;
    c.nvencTwopass = NvencTwopass.quarterRes;
    c.nvencH264Cavlc = false;
    c.nvencSplitEncode = NvencSplitEncode.driverDecides;
    c.nvencRealtimeHags = true;
    c.nvencOpenglVulkanOnDxgi = true;
    c.nvencLatencyOverPower = true;
    c.qsvPreset = QsvPreset.medium;
    c.qsvCoder = EntropyCoder.auto;
    c.qsvSlowHevc = false;
    c.amdQuality = AmdQuality.balanced;
    c.amdRc = AmdRcMode.vbrLatency;
    c.amdCoder = EntropyCoder.auto;
    c.amdUsage = AmdUsage.ultralowlatency;
    c.amdPreanalysis = false;
    c.amdVbaq = true;
    c.amdEnforceHrd = false;
    c.amdMaxAuSize = null;
    c.vtCoder = EntropyCoder.auto;
    c.vtRealtime = true;
    c.vaapiQuality = VaapiQuality.auto;
    c.vaapiRc = VaapiRcMode.auto;
    c.vaapiBlbrc = false;
    c.vaapiStrictRcBuffer = false;
    c.vkTune = 2;
    c.vkRcMode = 2;
    c.vkQuality = VkQuality.balanced;
    c.capture = '';
    c.fp16SdrGammaEncoded = false;
    c.encoder = '';
    c.adapterName = '';
    c.outputName = '';
    c.ddConfigurationOption = DdConfigurationOption.disabled;
    c.ddResolutionOption = DdResolutionOption.automatic;
    c.ddManualResolution = '';
    c.ddRefreshRateOption = DdRefreshRateOption.automatic;
    c.ddManualRefreshRate = '';
    c.ddHdrOption = DdHdrOption.automatic;
    c.ddConfigRevertDelay = 3000;
    c.ddConfigRevertOnDisconnect = false;
    c.ddModeRemapping = ModeRemapping();
    c.ddWaHdrToggleDelay = 0;
    c.maxBitrate = 0;
    c.minimumFpsTarget = 0;
    // 音频 / 串流
    c.audioSink = '';
    c.virtualSink = '';
    c.streamAudio = true;
    c.installSteamAudioDrivers = true;
    c.externalAudio = false;
    c.originWebUiAllowed = OriginWebUiAllowed.lan;
    c.pingTimeout = 10000;
    c.fecPercentage = 20;
    c.lanEncryptionMode = EncryptionMode.never;
    c.wanEncryptionMode = EncryptionMode.opportunistic;
    c.packetsize = 0;
    c.dscpTagging = true;
    c.fileApps = '';
    // 输入
    c.keybindings = <int>[0x10, 0xA0, 0x11, 0xA2, 0x12, 0xA4];
    c.keyRightaltToKeyWin = false;
    c.backButtonTimeout = -1;
    c.keyRepeatFrequency = 24.9;
    c.keyRepeatDelay = 500;
    c.gamepad = 'auto';
    c.ds4BackAsTouchpadClick = true;
    c.motionAsDs4 = true;
    c.touchpadAsDs4 = true;
    c.virtualhidRandomizeMac = true;
    c.keyboard = true;
    c.mouse = true;
    c.controller = true;
    c.alwaysSendScancodes = true;
    c.highResolutionScrolling = true;
    c.nativePenTouch = true;
    // 服务
    c.locale = SunshineLocale.en;
    c.minLogLevel = MinLogLevel.info;
    c.port = 47989;
    c.addressFamily = SunshineAddressFamily.ipv4;
    c.bindAddress = '';
    c.upnp = false;
    c.notifyPreReleases = false;
    c.systemTray = true;
    c.globalPrepCmd = <GlobalPrepCmd>[];
    c.csrfAllowedOrigins = <String>[];
    return c;
  }

  // ==================== 服务端元数据（只读，不回写配置） ====================

  /// 被控端 Sunshine 版本号，仅 `GET /api/config` 响应里的 `version`。
  String? version;

  /// 被控端平台标识（如 `windows`），仅 `GET /api/config` 响应里的 `platform`。
  String? platform;

  // ==================== 视频编码（video_t） ====================

  /// 码率不够时的固定量化参数（键 `qp`）。默认 28，越大压缩越狠、画质越低。
  int? qp;

  /// HEVC 宣告模式（键 `hevc_mode`）。
  HevcMode? hevcMode;

  /// AV1 宣告模式（键 `av1_mode`）。
  Av1Mode? av1Mode;

  /// MPEG-2 宣告模式（键 `mpeg2_mode`）。
  Mpeg2Mode? mpeg2Mode;

  /// H.263+ 宣告模式（键 `h263p_mode`）。
  H263pMode? h263pMode;

  /// 软件编码至少使用的 CPU 线程数（键 `min_threads`）。默认 2。
  int? minThreads;

  /// 最大串流分辨率上限，格式 `宽x高`（键 `max_stream_resolution`）。
  ///
  /// 空串表示不限制；宽高都必须 ≥ 2（config.cpp:1670-1674）。
  String? maxStreamResolution;

  /// 软件编码器（SVT-AV1）速度预设（键 `sw_preset`）。默认 `superfast`。
  SwPreset? swPreset;

  /// 软件编码器调优参数（键 `sw_tune`），常用 `zerolatency`。
  String? swTune;

  /// NVENC 预设，1（最快）-7（最慢画质最好）（键 `nvenc_preset`）。默认 1。
  int? nvencPreset;

  /// NVENC VBR 码率上调百分比，0-400（键 `nvenc_vbv_increase`）。默认 0。
  int? nvencVbvIncrease;

  /// NVENC 是否启用空间自适应量化（键 `nvenc_spatial_aq`）。
  bool? nvencSpatialAq;

  /// NVENC 两次编码模式（键 `nvenc_twopass`）。
  NvencTwopass? nvencTwopass;

  /// NVENC H.264 是否强制 CAVLC（键 `nvenc_h264_cavlc`）。
  bool? nvencH264Cavlc;

  /// NVENC 分块编码模式（键 `nvenc_split_encode`）。
  NvencSplitEncode? nvencSplitEncode;

  /// NVENC 是否启用硬件加速 GPU 调度（HAGS）（键 `nvenc_realtime_hags`）。
  bool? nvencRealtimeHags;

  /// NVENC 是否允许在 DXGI 桌面上使用 OpenGL/Vulkan（键 `nvenc_opengl_vulkan_on_dxgi`）。
  bool? nvencOpenglVulkanOnDxgi;

  /// NVENC 低延迟优先于低功耗（键 `nvenc_latency_over_power`）。
  bool? nvencLatencyOverPower;

  /// Intel QSV 预设（键 `qsv_preset`）。
  QsvPreset? qsvPreset;

  /// Intel QSV 熵编码方式（键 `qsv_coder`）。
  EntropyCoder? qsvCoder;

  /// Intel QSV 是否启用较慢但画质更好的 HEVC 模式（键 `qsv_slow_hevc`）。
  bool? qsvSlowHevc;

  /// AMD 编码质量档（键 `amd_quality`）。
  AmdQuality? amdQuality;

  /// AMD 码率控制模式（键 `amd_rc`）。
  AmdRcMode? amdRc;

  /// AMD 熵编码方式（键 `amd_coder`）。
  EntropyCoder? amdCoder;

  /// AMD 编码用途（键 `amd_usage`）。
  AmdUsage? amdUsage;

  /// AMD 是否启用预分析（键 `amd_preanalysis`）。
  bool? amdPreanalysis;

  /// AMD 是否启用 VBAQ 自适应量化（键 `amd_vbaq`）。
  bool? amdVbaq;

  /// AMD 是否强制 HRD 码率约束（键 `amd_enforce_hrd`）。
  bool? amdEnforceHrd;

  /// AMD 单个 AU 的最大字节数（键 `amd_max_au_size`），`-1` 或 `null` 表示不限制。
  int? amdMaxAuSize;

  /// VideoToolbox 熵编码方式（键 `vt_coder`）。
  EntropyCoder? vtCoder;

  /// VideoToolbox 是否启用实时编码（键 `vt_realtime`）。
  bool? vtRealtime;

  /// VAAPI 质量档（键 `vaapi_quality`）。
  VaapiQuality? vaapiQuality;

  /// VAAPI 码率控制模式（键 `vaapi_rc`）。
  VaapiRcMode? vaapiRc;

  /// VAAPI 是否启用基于码率的码率控制（键 `vaapi_blbrc`）。
  bool? vaapiBlbrc;

  /// VAAPI 是否严格遵循码率缓冲区约束（键 `vaapi_strict_rc_buffer`）。
  bool? vaapiStrictRcBuffer;

  /// Vulkan 视频编码调优档（键 `vk_tune`）：0 驱动决定、1 hq、2 ll（默认）、3 ull、4 lossless。
  int? vkTune;

  /// Vulkan 视频编码码率控制：0 auto、1 CQP、2 CBR（默认）、4 VBR（没有 3）。
  int? vkRcMode;

  /// Vulkan 视频编码质量档（键 `vk_quality`）。
  VkQuality? vkQuality;

  /// 抓屏方式（键 `capture`），如 `wgc`、`ddx`、`nvfbc`；空表示自动。
  String? capture;

  /// 是否对 SDR 内容使用 fp16 gamma 编码（键 `fp16_sdr_gamma_encoded`）。
  bool? fp16SdrGammaEncoded;

  /// 强制使用的编码器名（键 `encoder`），空表示自动选择。
  String? encoder;

  /// 指定使用的显卡适配器名（键 `adapter_name`），空表示自动。
  String? adapterName;

  /// 指定使用的显示输出名（键 `output_name`），Windows 上是显示器设备路径（GUID 形式）。
  String? outputName;

  // ==================== 显示设备（video_t::dd_t） ====================

  /// 显示设备校验/准备模式（键 `dd_configuration_option`，仅 Windows 生效）。
  DdConfigurationOption? ddConfigurationOption;

  /// 分辨率策略（键 `dd_resolution_option`）。
  DdResolutionOption? ddResolutionOption;

  /// 手动分辨率，格式 `宽x高`（键 `dd_manual_resolution`）。
  String? ddManualResolution;

  /// 刷新率策略（键 `dd_refresh_rate_option`）。
  DdRefreshRateOption? ddRefreshRateOption;

  /// 手动刷新率，如 `60`（键 `dd_manual_refresh_rate`）。
  String? ddManualRefreshRate;

  /// HDR 策略（键 `dd_hdr_option`）。
  DdHdrOption? ddHdrOption;

  /// 显示配置改动后自动回滚的等待时间，单位毫秒（键 `dd_config_revert_delay`）。默认 3000。
  int? ddConfigRevertDelay;

  /// 客户端断开时是否回滚显示配置（键 `dd_config_revert_on_disconnect`）。
  bool? ddConfigRevertOnDisconnect;

  /// 显示模式重映射表（键 `dd_mode_remapping`，JSON 对象）。
  ModeRemapping? ddModeRemapping;

  /// HDR 切换后的额外等待时间，单位毫秒，0-3000（键 `dd_wa_hdr_toggle_delay`）。
  int? ddWaHdrToggleDelay;

  /// 最大码率上限，单位 kbps（键 `max_bitrate`），0 表示使用客户端请求值。
  int? maxBitrate;

  /// 最低帧率目标，0.0-1000.0（键 `minimum_fps_target`），0 表示不限制。
  double? minimumFpsTarget;

  // ==================== 文件路径与通用 ====================

  /// 服务端私钥路径（键 `pkey`），默认 `credentials/cakey.pem`。
  String? pkey;

  /// 服务端证书路径（键 `cert`），默认 `credentials/cacert.pem`。
  String? cert;

  /// 主机名（键 `sunshine_name`），默认取系统主机名。
  String? sunshineName;

  /// 日志文件路径（键 `log_path`）。
  String? logPath;

  /// 串流状态文件路径（键 `file_state`），默认 `sunshine_state.json`。
  String? fileState;

  /// 账号凭据文件路径（键 `credentials_file`）。
  String? credentialsFile;

  /// 对外宣告的公网地址（键 `external_ip`），仅用于显示。
  String? externalIp;

  /// 全局准备命令（键 `global_prep_cmd`，JSON 数组）。
  List<GlobalPrepCmd>? globalPrepCmd;

  // ==================== 音频 ====================

  /// 音频输出设备名（键 `audio_sink`），空表示默认设备。
  String? audioSink;

  /// 虚拟音频设备名（键 `virtual_sink`），空表示不使用。
  String? virtualSink;

  /// 是否串流音频（键 `stream_audio`）。默认开启。
  bool? streamAudio;

  /// 是否在安装时安装 Steam 音频驱动（键 `install_steam_audio_drivers`）。
  bool? installSteamAudioDrivers;

  /// 是否使用外部音频设备（键 `external_audio`）。
  bool? externalAudio;

  // ==================== 网络与串流 ====================

  /// 允许访问 Web UI/API 的来源（键 `origin_web_ui_allowed`）。默认 lan。
  OriginWebUiAllowed? originWebUiAllowed;

  /// 允许的跨域来源白名单（键 `csrf_allowed_origins`，纯逗号分隔、不带方括号）。
  List<String>? csrfAllowedOrigins;

  /// 客户端心跳超时，单位毫秒（键 `ping_timeout`），-1 表示使用默认值。
  int? pingTimeout;

  /// 局域网加密模式（键 `lan_encryption_mode`）。默认不加密。
  EncryptionMode? lanEncryptionMode;

  /// 广域网加密模式（键 `wan_encryption_mode`）。默认机会式加密。
  EncryptionMode? wanEncryptionMode;

  /// RTP 包大小（键 `packetsize`）：0 表示默认；否则 200-65535，常用 1456 或 1346。
  int? packetsize;

  /// 是否给串流包打 DSCP 标记（键 `dscp_tagging`）。
  bool? dscpTagging;

  /// 应用列表文件路径（键 `file_apps`），默认 `apps.json`。
  String? fileApps;

  /// 前向纠错冗余百分比，0-100（键 `fec_percentage`）。默认 20。
  int? fecPercentage;

  // ==================== 输入（input_t） ====================

  /// 按键重映射表，成对的 `[from, to, from, to, ...]`（键 `keybindings`，支持 0x 十六进制）。
  List<int>? keybindings;

  /// 是否把右 Alt 映射成 Windows 键（键 `key_rightalt_to_key_win`）。
  bool? keyRightaltToKeyWin;

  /// 长按 Back/Select 多少毫秒后模拟 Home/Guide 键（键 `back_button_timeout`），<0 表示不模拟。
  int? backButtonTimeout;

  /// 按键重复频率，单位 Hz（键 `key_repeat_frequency`）。默认 24.9。
  double? keyRepeatFrequency;

  /// 按键重复前的延迟，单位毫秒（键 `key_repeat_delay`）。默认 500。
  int? keyRepeatDelay;

  /// 虚拟手柄驱动方案（键 `gamepad_driver`）；`null` 表示由 Sunshine 按平台选择。
  GamepadDriver? gamepadDriver;

  /// 手柄类型（键 `gamepad`），Windows 默认 `auto`，具体取值取决于平台支持列表。
  String? gamepad;

  /// 是否把 DS4 触摸板点击映射成按下（键 `ds4_back_as_touchpad_click`）。
  bool? ds4BackAsTouchpadClick;

  /// 是否把体感数据模拟成 DS4 手柄（键 `motion_as_ds4`）。
  bool? motionAsDs4;

  /// 是否把触摸板模拟成 DS4 手柄（键 `touchpad_as_ds4`）。
  bool? touchpadAsDs4;

  /// 是否为 VirtualHID 手柄随机化 MAC 地址（键 `virtualhid_randomize_mac`）。
  bool? virtualhidRandomizeMac;

  /// 是否启用键盘输入（键 `keyboard`）。
  bool? keyboard;

  /// 是否启用鼠标输入（键 `mouse`）。
  bool? mouse;

  /// 是否启用手柄输入（键 `controller`）。
  bool? controller;

  /// 是否总是发送扫描码（键 `always_send_scancodes`）。
  bool? alwaysSendScancodes;

  /// 是否启用高精度滚动（键 `high_resolution_scrolling`）。
  bool? highResolutionScrolling;

  /// 是否启用原生触控笔/触摸支持（键 `native_pen_touch`）。
  bool? nativePenTouch;

  // ==================== 服务（sunshine_t） ====================

  /// 是否接收预发布版本通知（键 `notify_pre_releases`）。
  bool? notifyPreReleases;

  /// 是否显示系统托盘图标（键 `system_tray`）。
  bool? systemTray;

  /// HTTPS/RTSP 基础端口（键 `port`）。默认 47989，Web UI/API 端口为其 +1（即 47990）。
  ///
  /// 可取值范围来自 config.cpp:1933-1942：1019-65514。
  int? port;

  /// 监听地址族（键 `address_family`），只接受 ipv4 或 both。
  SunshineAddressFamily? addressFamily;

  /// 绑定的本地地址（键 `bind_address`），空表示所有地址。
  String? bindAddress;

  /// 是否启用 UPnP 端口映射（键 `upnp`）。
  bool? upnp;

  /// Web UI 界面语言（键 `locale`），白名单 22 项。
  SunshineLocale? locale;

  /// 最低日志级别（键 `min_log_level`）。
  MinLogLevel? minLogLevel;

  // ==================== 旧版/第三方残留键（Sunshine 不认识，但本机配置文件里有） ====================
  //
  // 这些键来自旧版 Sunshine / Apollo 分支。当前版本的 config.cpp 不再解析它们，
  // 但 getConfig 会把 sunshine.conf 里的原样内容返回（未识别键只在日志里告警），
  // 因此这里做成一等公民，保证“读出来 -> 改别的键 -> 写回去”不会丢配置。

  /// 可选分辨率列表（键 `resolutions`，如 `[1280x720,1920x1080]`）。旧版残留键。
  List<String>? resolutions;

  /// 可选帧率列表（键 `fps`，如 `[60,90,120,144]`）。旧版残留键。
  List<int>? fps;

  /// 显示设备准备方式（键 `display_device_prep`），与 `dd_configuration_option` 取值相同。旧版残留键。
  DdConfigurationOption? displayDevicePrep;

  /// 是否启用 USB 转发（键 `usb_forwarding_enabled`）。旧版残留键。
  bool? usbForwardingEnabled;

  /// 是否已完成首次设置向导（键 `setup_wizard_completed`）。旧版/本机分支残留键。
  bool? setupWizardCompleted;

  /// Widget 令牌是否已配置（键 `widget_token_configured`）。旧版/本机分支残留键。
  bool? widgetTokenConfigured;

  /// 其余未识别的键值对（原样保留，保存时原样写回）。
  final Map<String, String> extra = <String, String>{};

  /// 从 `GET /api/config` 的响应 JSON 构造配置。
  ///
  /// 响应形如 `{"status":true,"platform":"windows","version":"...","qp":"28",...}`：
  /// 除 `status`/`platform`/`version` 外，其余键都是配置项原文（字符串）。
  factory SunshineConfig.fromSunshineMap(Map<String, dynamic> json) {
    final SunshineConfig cfg = SunshineConfig();
    cfg.version = json['version']?.toString();
    cfg.platform = json['platform']?.toString();

    final Map<String, String> rest = <String, String>{};
    json.forEach((String key, dynamic value) {
      if (key == 'status' || key == 'version' || key == 'platform') return;
      if (value == null) return;
      rest[key] = value is String ? value : value.toString();
    });

    void readString(String key, void Function(String) set) {
      final String? raw = rest.remove(key);
      if (raw != null) set(raw);
    }

    void readInt(String key, void Function(int) set) {
      final String? raw = rest.remove(key);
      if (raw == null) return;
      final int? value = parseIntValue(raw);
      if (value != null) {
        set(value);
      } else {
        rest[key] = raw;
      }
    }

    void readDouble(String key, void Function(double) set) {
      final String? raw = rest.remove(key);
      if (raw == null) return;
      final double? value = parseDoubleValue(raw);
      if (value != null) {
        set(value);
      } else {
        rest[key] = raw;
      }
    }

    void readBool(String key, void Function(bool) set) {
      final String? raw = rest.remove(key);
      if (raw == null) return;
      final bool? value = parseConfigBool(raw);
      if (value != null) {
        set(value);
      } else {
        rest[key] = raw;
      }
    }

    void readEnum<T extends ConfigEnum>(String key, T? Function(Object?) parse,
        void Function(T) set) {
      final String? raw = rest.remove(key);
      if (raw == null) return;
      final T? value = parse(raw);
      if (value != null) {
        set(value);
      } else {
        rest[key] = raw;
      }
    }

    // 视频编码
    readInt('qp', (int v) => cfg.qp = v);
    readEnum('hevc_mode', HevcMode.fromWire, (HevcMode v) => cfg.hevcMode = v);
    readEnum('av1_mode', Av1Mode.fromWire, (Av1Mode v) => cfg.av1Mode = v);
    readEnum('mpeg2_mode', Mpeg2Mode.fromWire, (Mpeg2Mode v) => cfg.mpeg2Mode = v);
    readEnum('h263p_mode', H263pMode.fromWire, (H263pMode v) => cfg.h263pMode = v);
    readInt('min_threads', (int v) => cfg.minThreads = v);
    readString('max_stream_resolution', (String v) => cfg.maxStreamResolution = v);
    readEnum('sw_preset', SwPreset.fromWire, (SwPreset v) => cfg.swPreset = v);
    readString('sw_tune', (String v) => cfg.swTune = v);
    readInt('nvenc_preset', (int v) => cfg.nvencPreset = v);
    readInt('nvenc_vbv_increase', (int v) => cfg.nvencVbvIncrease = v);
    readBool('nvenc_spatial_aq', (bool v) => cfg.nvencSpatialAq = v);
    readEnum('nvenc_twopass', NvencTwopass.fromWire, (NvencTwopass v) => cfg.nvencTwopass = v);
    readBool('nvenc_h264_cavlc', (bool v) => cfg.nvencH264Cavlc = v);
    readEnum('nvenc_split_encode', NvencSplitEncode.fromWire, (NvencSplitEncode v) => cfg.nvencSplitEncode = v);
    readBool('nvenc_realtime_hags', (bool v) => cfg.nvencRealtimeHags = v);
    readBool('nvenc_opengl_vulkan_on_dxgi', (bool v) => cfg.nvencOpenglVulkanOnDxgi = v);
    readBool('nvenc_latency_over_power', (bool v) => cfg.nvencLatencyOverPower = v);
    readEnum('qsv_preset', QsvPreset.fromWire, (QsvPreset v) => cfg.qsvPreset = v);
    readEnum('qsv_coder', EntropyCoder.fromWire, (EntropyCoder v) => cfg.qsvCoder = v);
    readBool('qsv_slow_hevc', (bool v) => cfg.qsvSlowHevc = v);
    readEnum('amd_quality', AmdQuality.fromWire, (AmdQuality v) => cfg.amdQuality = v);
    readEnum('amd_rc', AmdRcMode.fromWire, (AmdRcMode v) => cfg.amdRc = v);
    readEnum('amd_coder', EntropyCoder.fromWire, (EntropyCoder v) => cfg.amdCoder = v);
    readEnum('amd_usage', AmdUsage.fromWire, (AmdUsage v) => cfg.amdUsage = v);
    readBool('amd_preanalysis', (bool v) => cfg.amdPreanalysis = v);
    readBool('amd_vbaq', (bool v) => cfg.amdVbaq = v);
    readBool('amd_enforce_hrd', (bool v) => cfg.amdEnforceHrd = v);
    readInt('amd_max_au_size', (int v) => cfg.amdMaxAuSize = v);
    readEnum('vt_coder', EntropyCoder.fromWire, (EntropyCoder v) => cfg.vtCoder = v);
    readBool('vt_realtime', (bool v) => cfg.vtRealtime = v);
    readEnum('vaapi_quality', VaapiQuality.fromWire, (VaapiQuality v) => cfg.vaapiQuality = v);
    readEnum('vaapi_rc', VaapiRcMode.fromWire, (VaapiRcMode v) => cfg.vaapiRc = v);
    readBool('vaapi_blbrc', (bool v) => cfg.vaapiBlbrc = v);
    readBool('vaapi_strict_rc_buffer', (bool v) => cfg.vaapiStrictRcBuffer = v);
    readInt('vk_tune', (int v) => cfg.vkTune = v);
    readInt('vk_rc_mode', (int v) => cfg.vkRcMode = v);
    readEnum('vk_quality', VkQuality.fromWire, (VkQuality v) => cfg.vkQuality = v);
    readString('capture', (String v) => cfg.capture = v);
    readBool('fp16_sdr_gamma_encoded', (bool v) => cfg.fp16SdrGammaEncoded = v);
    readString('encoder', (String v) => cfg.encoder = v);
    readString('adapter_name', (String v) => cfg.adapterName = v);
    readString('output_name', (String v) => cfg.outputName = v);

    // 显示设备
    readEnum('dd_configuration_option', DdConfigurationOption.fromWire,
        (DdConfigurationOption v) => cfg.ddConfigurationOption = v);
    readEnum('dd_resolution_option', DdResolutionOption.fromWire,
        (DdResolutionOption v) => cfg.ddResolutionOption = v);
    readString('dd_manual_resolution', (String v) => cfg.ddManualResolution = v);
    readEnum('dd_refresh_rate_option', DdRefreshRateOption.fromWire,
        (DdRefreshRateOption v) => cfg.ddRefreshRateOption = v);
    readString('dd_manual_refresh_rate', (String v) => cfg.ddManualRefreshRate = v);
    readEnum('dd_hdr_option', DdHdrOption.fromWire, (DdHdrOption v) => cfg.ddHdrOption = v);
    readInt('dd_config_revert_delay', (int v) => cfg.ddConfigRevertDelay = v);
    readBool('dd_config_revert_on_disconnect', (bool v) => cfg.ddConfigRevertOnDisconnect = v);
    readString('dd_wa_hdr_toggle_delay', (String v) {
      final int? value = parseIntValue(v);
      if (value == null) {
        rest['dd_wa_hdr_toggle_delay'] = v;
      } else {
        cfg.ddWaHdrToggleDelay = value;
      }
    });
    readInt('max_bitrate', (int v) => cfg.maxBitrate = v);
    readDouble('minimum_fps_target', (double v) => cfg.minimumFpsTarget = v);

    // 文件路径 / 全局准备命令
    readString('pkey', (String v) => cfg.pkey = v);
    readString('cert', (String v) => cfg.cert = v);
    readString('sunshine_name', (String v) => cfg.sunshineName = v);
    readString('log_path', (String v) => cfg.logPath = v);
    readString('file_state', (String v) => cfg.fileState = v);
    readString('credentials_file', (String v) => cfg.credentialsFile = v);
    readString('external_ip', (String v) => cfg.externalIp = v);

    // 音频
    readString('audio_sink', (String v) => cfg.audioSink = v);
    readString('virtual_sink', (String v) => cfg.virtualSink = v);
    readBool('stream_audio', (bool v) => cfg.streamAudio = v);
    readBool('install_steam_audio_drivers', (bool v) => cfg.installSteamAudioDrivers = v);
    readBool('external_audio', (bool v) => cfg.externalAudio = v);

    // 网络
    readEnum('origin_web_ui_allowed', OriginWebUiAllowed.fromWire,
        (OriginWebUiAllowed v) => cfg.originWebUiAllowed = v);
    readInt('ping_timeout', (int v) => cfg.pingTimeout = v);
    readEnum('lan_encryption_mode', EncryptionMode.fromWire,
        (EncryptionMode v) => cfg.lanEncryptionMode = v);
    readEnum('wan_encryption_mode', EncryptionMode.fromWire,
        (EncryptionMode v) => cfg.wanEncryptionMode = v);
    readInt('packetsize', (int v) => cfg.packetsize = v);
    readBool('dscp_tagging', (bool v) => cfg.dscpTagging = v);
    readString('file_apps', (String v) => cfg.fileApps = v);
    readInt('fec_percentage', (int v) => cfg.fecPercentage = v);

    // 输入
    readBool('key_rightalt_to_key_win', (bool v) => cfg.keyRightaltToKeyWin = v);
    readInt('back_button_timeout', (int v) => cfg.backButtonTimeout = v);
    readDouble('key_repeat_frequency', (double v) => cfg.keyRepeatFrequency = v);
    readInt('key_repeat_delay', (int v) => cfg.keyRepeatDelay = v);
    readEnum('gamepad_driver', GamepadDriver.fromWire,
        (GamepadDriver v) => cfg.gamepadDriver = v);
    readString('gamepad', (String v) => cfg.gamepad = v);
    readBool('ds4_back_as_touchpad_click', (bool v) => cfg.ds4BackAsTouchpadClick = v);
    readBool('motion_as_ds4', (bool v) => cfg.motionAsDs4 = v);
    readBool('touchpad_as_ds4', (bool v) => cfg.touchpadAsDs4 = v);
    readBool('virtualhid_randomize_mac', (bool v) => cfg.virtualhidRandomizeMac = v);
    readBool('keyboard', (bool v) => cfg.keyboard = v);
    readBool('mouse', (bool v) => cfg.mouse = v);
    readBool('controller', (bool v) => cfg.controller = v);
    readBool('always_send_scancodes', (bool v) => cfg.alwaysSendScancodes = v);
    readBool('high_resolution_scrolling', (bool v) => cfg.highResolutionScrolling = v);
    readBool('native_pen_touch', (bool v) => cfg.nativePenTouch = v);

    // 服务
    readBool('notify_pre_releases', (bool v) => cfg.notifyPreReleases = v);
    readBool('system_tray', (bool v) => cfg.systemTray = v);
    readInt('port', (int v) => cfg.port = v);
    readEnum('address_family', SunshineAddressFamily.fromWire,
        (SunshineAddressFamily v) => cfg.addressFamily = v);
    readString('bind_address', (String v) => cfg.bindAddress = v);
    readBool('upnp', (bool v) => cfg.upnp = v);
    readEnum('locale', SunshineLocale.fromWire, (SunshineLocale v) => cfg.locale = v);
    readEnum('min_log_level', MinLogLevel.fromWire,
        (MinLogLevel v) => cfg.minLogLevel = v);

    // 旧版残留键（只在本机旧配置文件里出现）
    final String? resolutionsRaw = rest.remove('resolutions');
    if (resolutionsRaw != null) {
      if (resolutionsRaw.trim().isEmpty) {
        cfg.resolutions = <String>[];
      } else {
        cfg.resolutions = parseStringList(resolutionsRaw);
      }
    }
    final String? fpsRaw = rest.remove('fps');
    if (fpsRaw != null) {
      final List<int>? values = parseIntList(fpsRaw);
      if (values != null) {
        cfg.fps = values;
      } else {
        rest['fps'] = fpsRaw;
      }
    }
    readEnum('display_device_prep', DdConfigurationOption.fromWire,
        (DdConfigurationOption v) => cfg.displayDevicePrep = v);
    readBool('usb_forwarding_enabled', (bool v) => cfg.usbForwardingEnabled = v);
    readBool('setup_wizard_completed', (bool v) => cfg.setupWizardCompleted = v);
    readBool('widget_token_configured', (bool v) => cfg.widgetTokenConfigured = v);

    // 需要 JSON 解析的三个键：解析失败时保留原文进 extra，避免丢配置
    final String? prepRaw = rest.remove('global_prep_cmd');
    if (prepRaw != null) {
      final List<GlobalPrepCmd>? parsed = _parsePrepCmdList(prepRaw);
      if (parsed != null) {
        cfg.globalPrepCmd = parsed;
      } else {
        rest['global_prep_cmd'] = prepRaw;
      }
    }
    final String? remapRaw = rest.remove('dd_mode_remapping');
    if (remapRaw != null) {
      final ModeRemapping parsed = ModeRemapping.fromJsonString(remapRaw);
      if (parsed.isEmpty && remapRaw.trim() != '{}' && !remapRaw.contains('mixed')) {
        rest['dd_mode_remapping'] = remapRaw;
      } else {
        cfg.ddModeRemapping = parsed;
      }
    }
    final String? csrfRaw = rest.remove('csrf_allowed_origins');
    if (csrfRaw != null) {
      cfg.csrfAllowedOrigins = parseStringList(csrfRaw);
    }
    final String? keybindingsRaw = rest.remove('keybindings');
    if (keybindingsRaw != null) {
      final List<int>? values = parseIntList(keybindingsRaw);
      if (values != null && values.length.isEven) {
        cfg.keybindings = values;
      } else {
        rest['keybindings'] = keybindingsRaw;
      }
    }

    rest.forEach((String key, String value) {
      if (value.trim().isEmpty) return;
      cfg.extra[key] = value;
    });
    return cfg;
  }

  static List<GlobalPrepCmd>? _parsePrepCmdList(String raw) {
    if (raw.trim().isEmpty) return <GlobalPrepCmd>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(GlobalPrepCmd.fromJson)
          .toList();
    } on FormatException {
      return null;
    }
  }

  /// 序列化成 `POST /api/config` 的请求体（键名与 Sunshine 完全一致）。
  ///
  /// 注意：值为 `null` 的字段不会出现；空字符串也会被服务端跳过
  /// （confighttp.cpp:1640-1650），所以空字段等价于“使用默认值”。
  Map<String, String> toSunshineMap() {
    final Map<String, String> out = <String, String>{};

    void putString(String key, String? value) {
      if (value != null && value.trim().isNotEmpty) out[key] = value;
    }

    void putBool(String key, bool? value) {
      if (value != null) out[key] = formatConfigBool(value);
    }

    void putInt(String key, int? value) {
      if (value != null) out[key] = value.toString();
    }

    void putDouble(String key, double? value) {
      if (value != null) out[key] = value.toString();
    }

    void putEnum(String key, ConfigEnum? value) {
      if (value != null) out[key] = value.wire;
    }

    // 视频编码
    putInt('qp', qp);
    putEnum('hevc_mode', hevcMode);
    putEnum('av1_mode', av1Mode);
    putEnum('mpeg2_mode', mpeg2Mode);
    putEnum('h263p_mode', h263pMode);
    putInt('min_threads', minThreads);
    putString('max_stream_resolution', maxStreamResolution);
    putEnum('sw_preset', swPreset);
    putString('sw_tune', swTune);
    putInt('nvenc_preset', nvencPreset);
    putInt('nvenc_vbv_increase', nvencVbvIncrease);
    putBool('nvenc_spatial_aq', nvencSpatialAq);
    putEnum('nvenc_twopass', nvencTwopass);
    putBool('nvenc_h264_cavlc', nvencH264Cavlc);
    putEnum('nvenc_split_encode', nvencSplitEncode);
    putBool('nvenc_realtime_hags', nvencRealtimeHags);
    putBool('nvenc_opengl_vulkan_on_dxgi', nvencOpenglVulkanOnDxgi);
    putBool('nvenc_latency_over_power', nvencLatencyOverPower);
    putEnum('qsv_preset', qsvPreset);
    putEnum('qsv_coder', qsvCoder);
    putBool('qsv_slow_hevc', qsvSlowHevc);
    putEnum('amd_quality', amdQuality);
    putEnum('amd_rc', amdRc);
    putEnum('amd_coder', amdCoder);
    putEnum('amd_usage', amdUsage);
    putBool('amd_preanalysis', amdPreanalysis);
    putBool('amd_vbaq', amdVbaq);
    putBool('amd_enforce_hrd', amdEnforceHrd);
    putInt('amd_max_au_size', amdMaxAuSize);
    putEnum('vt_coder', vtCoder);
    putBool('vt_realtime', vtRealtime);
    putEnum('vaapi_quality', vaapiQuality);
    putEnum('vaapi_rc', vaapiRc);
    putBool('vaapi_blbrc', vaapiBlbrc);
    putBool('vaapi_strict_rc_buffer', vaapiStrictRcBuffer);
    putInt('vk_tune', vkTune);
    putInt('vk_rc_mode', vkRcMode);
    putEnum('vk_quality', vkQuality);
    putString('capture', capture);
    putBool('fp16_sdr_gamma_encoded', fp16SdrGammaEncoded);
    putString('encoder', encoder);
    putString('adapter_name', adapterName);
    putString('output_name', outputName);

    // 显示设备
    putEnum('dd_configuration_option', ddConfigurationOption);
    putEnum('dd_resolution_option', ddResolutionOption);
    putString('dd_manual_resolution', ddManualResolution);
    putEnum('dd_refresh_rate_option', ddRefreshRateOption);
    putString('dd_manual_refresh_rate', ddManualRefreshRate);
    putEnum('dd_hdr_option', ddHdrOption);
    putInt('dd_config_revert_delay', ddConfigRevertDelay);
    putBool('dd_config_revert_on_disconnect', ddConfigRevertOnDisconnect);
    if (ddModeRemapping != null) {
      out['dd_mode_remapping'] = ddModeRemapping!.toJsonString();
    }
    putInt('dd_wa_hdr_toggle_delay', ddWaHdrToggleDelay);
    putInt('max_bitrate', maxBitrate);
    putDouble('minimum_fps_target', minimumFpsTarget);

    // 文件路径
    putString('pkey', pkey);
    putString('cert', cert);
    putString('sunshine_name', sunshineName);
    putString('log_path', logPath);
    putString('file_state', fileState);
    putString('credentials_file', credentialsFile);
    putString('external_ip', externalIp);
    if (globalPrepCmd != null) {
      out['global_prep_cmd'] = jsonEncode(
          globalPrepCmd!.map((GlobalPrepCmd e) => e.toJson()).toList());
    }

    // 音频
    putString('audio_sink', audioSink);
    putString('virtual_sink', virtualSink);
    putBool('stream_audio', streamAudio);
    putBool('install_steam_audio_drivers', installSteamAudioDrivers);
    putBool('external_audio', externalAudio);

    // 网络
    putEnum('origin_web_ui_allowed', originWebUiAllowed);
    if (csrfAllowedOrigins != null) {
      // 空列表等价于“不配置”，与 service 端跳过空字符串的行为保持一致。
      final String joined = formatCommaList(csrfAllowedOrigins!);
      if (joined.isNotEmpty) out['csrf_allowed_origins'] = joined;
    }
    putInt('ping_timeout', pingTimeout);
    putEnum('lan_encryption_mode', lanEncryptionMode);
    putEnum('wan_encryption_mode', wanEncryptionMode);
    putInt('packetsize', packetsize);
    putBool('dscp_tagging', dscpTagging);
    putString('file_apps', fileApps);
    putInt('fec_percentage', fecPercentage);

    // 输入
    if (keybindings != null) {
      out['keybindings'] = formatHexIntList(keybindings!);
    }
    putBool('key_rightalt_to_key_win', keyRightaltToKeyWin);
    putInt('back_button_timeout', backButtonTimeout);
    putDouble('key_repeat_frequency', keyRepeatFrequency);
    putInt('key_repeat_delay', keyRepeatDelay);
    putEnum('gamepad_driver', gamepadDriver);
    putString('gamepad', gamepad);
    putBool('ds4_back_as_touchpad_click', ds4BackAsTouchpadClick);
    putBool('motion_as_ds4', motionAsDs4);
    putBool('touchpad_as_ds4', touchpadAsDs4);
    putBool('virtualhid_randomize_mac', virtualhidRandomizeMac);
    putBool('keyboard', keyboard);
    putBool('mouse', mouse);
    putBool('controller', controller);
    putBool('always_send_scancodes', alwaysSendScancodes);
    putBool('high_resolution_scrolling', highResolutionScrolling);
    putBool('native_pen_touch', nativePenTouch);

    // 服务
    putBool('notify_pre_releases', notifyPreReleases);
    putBool('system_tray', systemTray);
    putInt('port', port);
    putEnum('address_family', addressFamily);
    putString('bind_address', bindAddress);
    putBool('upnp', upnp);
    putEnum('locale', locale);
    putEnum('min_log_level', minLogLevel);

    // 旧版残留键
    if (resolutions != null) {
      out['resolutions'] = formatStringList(resolutions!);
    }
    if (fps != null) {
      out['fps'] = formatIntList(fps!);
    }
    putEnum('display_device_prep', displayDevicePrep);
    putBool('usb_forwarding_enabled', usbForwardingEnabled);
    putBool('setup_wizard_completed', setupWizardCompleted);
    putBool('widget_token_configured', widgetTokenConfigured);

    // 未知键最后写入，且不覆盖已知键
    extra.forEach((String key, String value) {
      if (value.trim().isEmpty) return;
      out.putIfAbsent(key, () => value);
    });
    return out;
  }

  /// 校验各字段的取值是否在 Sunshine 接受的范围内。
  ///
  /// 返回中文错误说明列表；空列表表示通过。范围来自 config.cpp 里的
  /// `int_between_f` / `double_between_f` 与枚举解析函数。
  List<String> validate() {
    final List<String> issues = <String>[];

    void range(String name, num? value, num min, num max) {
      if (value == null) return;
      if (value < min || value > max) {
        issues.add('${name} 必须在 ${min}..${max} 之间，当前为 ${value}');
      }
    }

    void positiveOrZero(String name, num? value) {
      if (value != null && value < 0) {
        issues.add('${name} 不能为负数，当前为 ${value}');
      }
    }

    range('qp', qp, 0, 63);
    range('min_threads', minThreads, 1, 65535);
    range('nvenc_preset', nvencPreset, 1, 7);
    range('nvenc_vbv_increase', nvencVbvIncrease, 0, 400);
    range('amd_max_au_size', amdMaxAuSize, -1, 1 << 30);
    range('vk_tune', vkTune, 0, 4);
    if (vkRcMode != null && !<int>[0, 1, 2, 4].contains(vkRcMode)) {
      issues.add('vk_rc_mode 只能是 0(auto)/1(CQP)/2(CBR)/4(VBR)，当前为 $vkRcMode');
    }
    range('minimum_fps_target', minimumFpsTarget, 0.0, 1000.0);
    range('fec_percentage', fecPercentage, 0, 100);
    range('ping_timeout', pingTimeout, -1, 1 << 30);
    range('dd_config_revert_delay', ddConfigRevertDelay, 0, 1 << 30);
    range('dd_wa_hdr_toggle_delay', ddWaHdrToggleDelay, 0, 3000);
    range('back_button_timeout', backButtonTimeout, -1, 1 << 30);
    range('key_repeat_delay', keyRepeatDelay, 0, 1 << 30);
    positiveOrZero('key_repeat_frequency', keyRepeatFrequency);
    range('port', port, 1019, 65514);
    if (packetsize != null && packetsize != 0) {
      range('packetsize', packetsize, 200, 65535);
    }
    range('max_bitrate', maxBitrate, 0, 1 << 30);

    final String? maxRes = maxStreamResolution;
    if (maxRes != null && maxRes.trim().isNotEmpty) {
      final RegExpMatch? match = RegExp(r'^(\d+)x(\d+)$').firstMatch(maxRes.trim());
      if (match == null) {
        issues.add('max_stream_resolution 必须写成 <宽>x<高>，例如 2560x1440，当前为 "$maxRes"');
      } else {
        final int width = int.parse(match.group(1)!);
        final int height = int.parse(match.group(2)!);
        if (width < 2 || height < 2) {
          issues.add('max_stream_resolution 的宽高都必须 ≥ 2，当前为 "$maxRes"');
        }
      }
    }

    final List<int>? kb = keybindings;
    if (kb != null) {
      if (!kb.length.isEven) {
        issues.add('keybindings 必须是偶数个整数（成对的 from,to），当前有 ${kb.length} 个');
      }
      for (final int code in kb) {
        if (code < 0 || code > 0xFFFF) {
          issues.add('keybindings 里的扫描码必须在 0..0xFFFF 之间，当前有 ${code}');
          break;
        }
      }
    }

    final List<String>? origins = csrfAllowedOrigins;
    if (origins != null) {
      for (final String origin in origins) {
        if (origin.length <= 8 || !origin.startsWith('https://')) {
          issues.add('csrf_allowed_origins 里的每一项都必须以 https:// 开头且长度大于 8，当前有 "${origin}"');
        }
      }
    }

    final List<String>? res = resolutions;
    if (res != null) {
      for (final String item in res) {
        if (!RegExp(r'^\d+x\d+$').hasMatch(item)) {
          issues.add('resolutions 里的每一项都必须写成 <宽>x<高>，当前有 "${item}"');
        }
      }
    }

    final List<int>? f = fps;
    if (f != null) {
      for (final int item in f) {
        if (item <= 0) {
          issues.add('fps 里的帧率必须为正数，当前有 ${item}');
        }
      }
    }
    return issues;
  }

  @override
  String toString() =>
      'SunshineConfig(version: ${version ?? '-'}, platform: ${platform ?? '-'}, '
      'keys: ${toSunshineMap().length}, extra: ${extra.length})';
}
