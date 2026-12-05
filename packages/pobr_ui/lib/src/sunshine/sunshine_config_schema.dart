import 'package:pobr_sunshine/pobr_sunshine.dart';

/// 配置字段在界面上的控件形态。
enum SunshineFieldKind {
  /// 布尔开关（写回 enabled / disabled）。
  boolean,

  /// 整数输入框。
  integer,

  /// 小数输入框。
  decimal,

  /// 枚举选项，用 SunshineFieldSpec.options 渲染胶囊选项。
  choice,

  /// 单行文本。
  text,

  /// 字符串列表（逗号分隔或方括号格式）。
  stringList,

  /// 整数列表（keybindings 用 0x 十六进制写法）。
  intList,

  /// JSON 文本（dd_mode_remapping）。
  json,

  /// 全局准备命令列表，逐条编辑后序列化成 JSON。
  prepCommands,
}

/// 单个配置键的界面元数据：键名、中文标签、说明与控件形态。
class SunshineFieldSpec {
  /// 构造一条字段元数据。
  const SunshineFieldSpec({
    required this.key,
    required this.label,
    required this.description,
    required this.kind,
    this.options = const <ConfigEnum>[],
    this.min,
    this.max,
    this.deprecated = false,
    this.placeholder,
    this.multiline = false,
  });

  /// sunshine.conf 里的键名。
  final String key;

  /// 中文标签。
  final String label;

  /// 中文说明。
  final String description;

  /// 控件形态。
  final SunshineFieldKind kind;

  /// 枚举选项（仅 choice 有效）。
  final List<ConfigEnum> options;

  /// 数值下限（含）。
  final num? min;

  /// 数值上限（含）。
  final num? max;

  /// 旧版遗留键：当前版本不生效，只做兼容保留。
  final bool deprecated;

  /// 输入框占位提示（格式示例）。
  final String? placeholder;

  /// 是否多行文本（JSON 等长内容）。
  final bool multiline;

  /// 按 wire 值找枚举选项；未知值返回 null。
  ConfigEnum? optionForWire(String? wire) {
    if (wire == null || wire.trim().isEmpty) return null;
    for (final ConfigEnum option in options) {
      if (option.wire.toLowerCase() == wire.trim().toLowerCase()) return option;
    }
    return null;
  }
}

/// 一个官方设置分组（与 Sunshine 网页门户的分页一致）。
class SunshineConfigGroup {
  /// 构造一个分组。
  const SunshineConfigGroup({
    required this.id,
    required this.title,
    required this.description,
    required this.fields,
  });

  /// 分组标识（用于选中态）。
  final String id;

  /// 中文标题。
  final String title;

  /// 分组说明。
  final String description;

  /// 组内的字段。
  final List<SunshineFieldSpec> fields;
}

/// Sunshine 全部配置键的分组结构（14 组，共 108 个键）。
const List<SunshineConfigGroup> sunshineConfigGroups = <SunshineConfigGroup>[
  SunshineConfigGroup(
    id: 'general',
    title: '常规',
    description: '门户语言、主机名与启动行为。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'locale', label: '界面语言', description: 'Sunshine 网页门户与日志使用的语言。', kind: SunshineFieldKind.choice, options: SunshineLocale.values),
      SunshineFieldSpec(key: 'sunshine_name', label: '主机名', description: '客户端列表里显示的名称，留空则使用系统主机名。', kind: SunshineFieldKind.text, placeholder: '例如：我的游戏主机'),
      SunshineFieldSpec(key: 'min_log_level', label: '最低日志级别', description: '写入日志的最低级别，排查问题时可以调低。', kind: SunshineFieldKind.choice, options: MinLogLevel.values),
      SunshineFieldSpec(key: 'global_prep_cmd', label: '全局准备命令', description: '每次串流开始前执行、结束后撤销的外部命令，逐条增删。', kind: SunshineFieldKind.prepCommands),
      SunshineFieldSpec(key: 'notify_pre_releases', label: '接收预发布通知', description: '允许 Sunshine 提示新的预发布版本。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'system_tray', label: '显示系统托盘图标', description: '关闭后 Sunshine 不在托盘区显示图标。', kind: SunshineFieldKind.boolean),
    ],
  ),
  SunshineConfigGroup(
    id: 'input',
    title: '输入',
    description: '键鼠、手柄、触摸输入与按键映射。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'controller', label: '启用手柄输入', description: '关闭后客户端手柄输入会被忽略。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'gamepad_driver', label: '虚拟手柄驱动', description: '选择手柄虚拟化方案，不确定时保持默认。', kind: SunshineFieldKind.choice, options: GamepadDriver.values),
      SunshineFieldSpec(key: 'gamepad', label: '手柄类型', description: '通常保持 auto，由 Sunshine 按平台选择。', kind: SunshineFieldKind.text, placeholder: 'auto'),
      SunshineFieldSpec(key: 'ds4_back_as_touchpad_click', label: 'DS4 背键模拟触摸板点击', description: '把 DS4/DS5 的背键当作触摸板按下。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'motion_as_ds4', label: '体感模拟成 DS4', description: '把客户端的体感数据映射成 DS4 手柄。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'touchpad_as_ds4', label: '触摸板模拟成 DS4', description: '把触摸板手势映射成 DS4 触摸板。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'virtualhid_randomize_mac', label: 'VirtualHID 随机 MAC', description: '每次创建虚拟手柄时使用随机 MAC 地址。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'back_button_timeout', label: '长按 Back 模拟 Home（毫秒）', description: '长按 Back/Select 超过该时间模拟 Home/Guide 键，小于 0 表示不模拟。', kind: SunshineFieldKind.integer, min: -1),
      SunshineFieldSpec(key: 'keyboard', label: '启用键盘输入', description: '关闭后客户端键盘输入会被忽略。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'key_repeat_delay', label: '按键重复延迟（毫秒）', description: '按住按键到开始重复之间的等待时间。', kind: SunshineFieldKind.integer, min: 0),
      SunshineFieldSpec(key: 'key_repeat_frequency', label: '按键重复频率（Hz）', description: '按住按键后每秒重复多少次，默认 24.9。', kind: SunshineFieldKind.decimal, min: 0),
      SunshineFieldSpec(key: 'always_send_scancodes', label: '总是发送扫描码', description: '用扫描码而不是虚拟键发送键盘输入，兼容性更好。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'key_rightalt_to_key_win', label: '右 Alt 映射为 Win 键', description: '方便用右 Alt 呼出开始菜单。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'mouse', label: '启用鼠标输入', description: '关闭后客户端鼠标输入会被忽略。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'high_resolution_scrolling', label: '高精度滚动', description: '使用高精度滚动事件，滚轮更顺滑。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'native_pen_touch', label: '原生触控笔/触摸', description: '把客户端触摸屏输入当作原生触控笔事件。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'keybindings', label: '按键重映射表', description: '成对的 from,to 扫描码，支持 0x 十六进制，例如 [0x10,0xA0]。', kind: SunshineFieldKind.intList, placeholder: '[0x10,0xA0]'),
    ],
  ),
  SunshineConfigGroup(
    id: 'av',
    title: '音频与显示',
    description: '音频设备、显示设备切换与串流画质上限。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'audio_sink', label: '音频输出设备', description: '留空使用系统默认设备。', kind: SunshineFieldKind.text),
      SunshineFieldSpec(key: 'virtual_sink', label: '虚拟音频设备', description: 'Steam 音频驱动创建的虚拟设备名，留空表示不使用。', kind: SunshineFieldKind.text),
      SunshineFieldSpec(key: 'stream_audio', label: '串流音频', description: '把被控端音频传给客户端。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'install_steam_audio_drivers', label: '安装 Steam 音频驱动', description: '安装被控端虚拟音频设备驱动。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'external_audio', label: '使用外部音频设备', description: '允许使用非默认的外部音频设备。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'adapter_name', label: '显卡适配器', description: '指定抓屏与编码使用的显卡，留空自动选择。', kind: SunshineFieldKind.text),
      SunshineFieldSpec(key: 'output_name', label: '显示输出', description: 'Windows 上填写显示器设备路径，留空自动选择。', kind: SunshineFieldKind.text),
      SunshineFieldSpec(key: 'dd_configuration_option', label: '显示设备校验模式', description: '串流前如何校验或准备显示设备，仅 Windows 生效。', kind: SunshineFieldKind.choice, options: DdConfigurationOption.values),
      SunshineFieldSpec(key: 'dd_resolution_option', label: '分辨率策略', description: '串流时如何设置分辨率。', kind: SunshineFieldKind.choice, options: DdResolutionOption.values),
      SunshineFieldSpec(key: 'dd_manual_resolution', label: '手动分辨率', description: '格式 宽x高，仅在分辨率策略为 manual 时生效。', kind: SunshineFieldKind.text, placeholder: '2560x1440'),
      SunshineFieldSpec(key: 'dd_refresh_rate_option', label: '刷新率策略', description: '串流时如何设置刷新率。', kind: SunshineFieldKind.choice, options: DdRefreshRateOption.values),
      SunshineFieldSpec(key: 'dd_manual_refresh_rate', label: '手动刷新率', description: '例如 60 或 120，仅在刷新率策略为 manual 时生效。', kind: SunshineFieldKind.text, placeholder: '60'),
      SunshineFieldSpec(key: 'dd_hdr_option', label: 'HDR 策略', description: '串流时如何切换 HDR。', kind: SunshineFieldKind.choice, options: DdHdrOption.values),
      SunshineFieldSpec(key: 'dd_wa_hdr_toggle_delay', label: 'HDR 切换额外等待（毫秒）', description: '部分显示器切换 HDR 较慢，可以延长等待，0-3000。', kind: SunshineFieldKind.integer, min: 0, max: 3000),
      SunshineFieldSpec(key: 'dd_config_revert_delay', label: '显示配置回滚等待（毫秒）', description: '客户端没有确认新配置时自动回滚的等待时间。', kind: SunshineFieldKind.integer, min: 0),
      SunshineFieldSpec(key: 'dd_config_revert_on_disconnect', label: '断开时回滚显示配置', description: '客户端断开连接后恢复原来的分辨率与刷新率。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'dd_mode_remapping', label: '显示模式重映射', description: 'JSON 规则表：mixed / resolution_only / refresh_rate_only 三组，把客户端请求映射成实际下发。', kind: SunshineFieldKind.json, multiline: true),
      SunshineFieldSpec(key: 'max_bitrate', label: '最大码率上限（kbps）', description: '0 表示使用客户端请求的码率。', kind: SunshineFieldKind.integer, min: 0),
      SunshineFieldSpec(key: 'max_stream_resolution', label: '最大串流分辨率', description: '格式 宽x高，空表示不限制；宽高都必须不小于 2。', kind: SunshineFieldKind.text, placeholder: '2560x1440'),
      SunshineFieldSpec(key: 'minimum_fps_target', label: '最低帧率目标', description: '0 表示不限制，取值范围 0-1000。', kind: SunshineFieldKind.decimal, min: 0, max: 1000),
    ],
  ),
  SunshineConfigGroup(
    id: 'network',
    title: '网络',
    description: '监听地址、端口、加密与网络优化。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'upnp', label: '启用 UPnP 端口映射', description: '让路由器自动开放端口，方便外网串流。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'address_family', label: '监听地址族', description: '只接受 ipv4 或 both。', kind: SunshineFieldKind.choice, options: SunshineAddressFamily.values),
      SunshineFieldSpec(key: 'bind_address', label: '绑定地址', description: '留空监听所有地址。', kind: SunshineFieldKind.text, placeholder: '0.0.0.0'),
      SunshineFieldSpec(key: 'port', label: '基础端口', description: 'Web UI 与 API 端口为它加 1（默认 47989 与 47990），取值 1019-65514。', kind: SunshineFieldKind.integer, min: 1019, max: 65514),
      SunshineFieldSpec(key: 'origin_web_ui_allowed', label: '允许访问门户的来源', description: '限制谁能打开 Sunshine 网页门户。', kind: SunshineFieldKind.choice, options: OriginWebUiAllowed.values),
      SunshineFieldSpec(key: 'csrf_allowed_origins', label: '允许的跨域来源', description: '逗号分隔，每一项都必须以 https:// 开头。', kind: SunshineFieldKind.stringList, placeholder: 'https://example.com'),
      SunshineFieldSpec(key: 'external_ip', label: '对外宣告地址', description: '仅用于显示，留空由 Sunshine 自动判断。', kind: SunshineFieldKind.text),
      SunshineFieldSpec(key: 'lan_encryption_mode', label: '局域网加密模式', description: '默认不加密，改动后需要客户端重新配对。', kind: SunshineFieldKind.choice, options: EncryptionMode.values),
      SunshineFieldSpec(key: 'wan_encryption_mode', label: '广域网加密模式', description: '默认机会式加密。', kind: SunshineFieldKind.choice, options: EncryptionMode.values),
      SunshineFieldSpec(key: 'ping_timeout', label: '心跳超时（毫秒）', description: '-1 表示使用 Sunshine 默认值。', kind: SunshineFieldKind.integer, min: -1),
      SunshineFieldSpec(key: 'packetsize', label: 'RTP 包大小', description: '0 表示默认；否则 200-65535，常用 1456 或 1346。', kind: SunshineFieldKind.integer, min: 0, max: 65535),
      SunshineFieldSpec(key: 'dscp_tagging', label: '串流包 DSCP 标记', description: '给串流包打 DSCP 标记，路由器可以优先转发。', kind: SunshineFieldKind.boolean),
    ],
  ),
  SunshineConfigGroup(
    id: 'files',
    title: '文件与路径',
    description: '配置、证书、日志等文件路径。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'file_apps', label: '应用列表文件', description: '默认 apps.json。', kind: SunshineFieldKind.text, placeholder: 'apps.json'),
      SunshineFieldSpec(key: 'credentials_file', label: '账号凭据文件', description: '保存门户用户名与密码哈希的文件。', kind: SunshineFieldKind.text),
      SunshineFieldSpec(key: 'log_path', label: '日志文件路径', description: '留空使用默认日志位置。', kind: SunshineFieldKind.text),
      SunshineFieldSpec(key: 'pkey', label: '私钥路径', description: '默认 credentials/cakey.pem。', kind: SunshineFieldKind.text),
      SunshineFieldSpec(key: 'cert', label: '证书路径', description: '默认 credentials/cacert.pem。', kind: SunshineFieldKind.text),
      SunshineFieldSpec(key: 'file_state', label: '状态文件路径', description: '默认 sunshine_state.json。', kind: SunshineFieldKind.text),
    ],
  ),
  SunshineConfigGroup(
    id: 'advanced',
    title: '高级',
    description: '编码器之外的高级参数与抓屏方式。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'fec_percentage', label: '前向纠错冗余（%）', description: '丢包严重时可以调高，0-100。', kind: SunshineFieldKind.integer, min: 0, max: 100),
      SunshineFieldSpec(key: 'qp', label: '固定量化参数', description: '0-63，越大压缩越狠、画质越低，默认 28。', kind: SunshineFieldKind.integer, min: 0, max: 63),
      SunshineFieldSpec(key: 'min_threads', label: '软件编码线程数', description: '软件编码至少使用的 CPU 线程数，1-65535。', kind: SunshineFieldKind.integer, min: 1, max: 65535),
      SunshineFieldSpec(key: 'hevc_mode', label: 'HEVC 宣告模式', description: '决定是否向客户端宣告 HEVC 支持。', kind: SunshineFieldKind.choice, options: HevcMode.values),
      SunshineFieldSpec(key: 'av1_mode', label: 'AV1 宣告模式', description: '决定是否向客户端宣告 AV1 支持。', kind: SunshineFieldKind.choice, options: Av1Mode.values),
      SunshineFieldSpec(key: 'mpeg2_mode', label: 'MPEG-2 宣告模式', description: '决定是否向客户端宣告 MPEG-2 支持。', kind: SunshineFieldKind.choice, options: Mpeg2Mode.values),
      SunshineFieldSpec(key: 'h263p_mode', label: 'H.263+ 宣告模式', description: '决定是否向客户端宣告 H.263+ 支持。', kind: SunshineFieldKind.choice, options: H263pMode.values),
      SunshineFieldSpec(key: 'capture', label: '抓屏方式', description: '例如 wgc、ddx、nvfbc，留空自动选择。', kind: SunshineFieldKind.text, placeholder: 'wgc'),
      SunshineFieldSpec(key: 'fp16_sdr_gamma_encoded', label: 'SDR 使用 fp16 gamma 编码', description: '在支持 HDR 的链路上改善 SDR 画面的色阶。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'encoder', label: '强制编码器', description: '强制使用指定编码器，留空自动选择。', kind: SunshineFieldKind.text),
    ],
  ),
  SunshineConfigGroup(
    id: 'nvenc',
    title: 'NVENC（NVIDIA）',
    description: 'NVIDIA 显卡的硬件编码参数。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'nvenc_preset', label: '编码预设（1 最快 - 7 最好）', description: '1 最快、7 画质最好，默认 1。', kind: SunshineFieldKind.integer, min: 1, max: 7),
      SunshineFieldSpec(key: 'nvenc_twopass', label: '两次编码模式', description: '两次编码可以提升画质，但更慢。', kind: SunshineFieldKind.choice, options: NvencTwopass.values),
      SunshineFieldSpec(key: 'nvenc_spatial_aq', label: '空间自适应量化', description: '按画面复杂度分配码率。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'nvenc_vbv_increase', label: 'VBR 码率上调（%）', description: '0-400，给 VBR 留出更多码率余量。', kind: SunshineFieldKind.integer, min: 0, max: 400),
      SunshineFieldSpec(key: 'nvenc_realtime_hags', label: '实时 HAGS', description: '使用硬件加速 GPU 调度，需要系统支持。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'nvenc_split_encode', label: '分块编码模式', description: '把画面拆成多块并行编码。', kind: SunshineFieldKind.choice, options: NvencSplitEncode.values),
      SunshineFieldSpec(key: 'nvenc_latency_over_power', label: '延迟优先于功耗', description: '优先降低编码延迟而不是降低功耗。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'nvenc_opengl_vulkan_on_dxgi', label: 'DXGI 桌面使用 OpenGL/Vulkan', description: '允许在 DXGI 抓屏时走 OpenGL/Vulkan 路径。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'nvenc_h264_cavlc', label: 'H.264 强制 CAVLC', description: '兼容老客户端，通常不需要开启。', kind: SunshineFieldKind.boolean),
    ],
  ),
  SunshineConfigGroup(
    id: 'qsv',
    title: 'QSV（Intel）',
    description: 'Intel Quick Sync 硬件编码参数。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'qsv_preset', label: '编码预设', description: '越慢画质越好。', kind: SunshineFieldKind.choice, options: QsvPreset.values),
      SunshineFieldSpec(key: 'qsv_coder', label: '熵编码方式', description: 'CABAC 画质更好，CAVLC 兼容性更好。', kind: SunshineFieldKind.choice, options: EntropyCoder.values),
      SunshineFieldSpec(key: 'qsv_slow_hevc', label: '慢速 HEVC', description: '使用更慢但画质更好的 HEVC 编码路径。', kind: SunshineFieldKind.boolean),
    ],
  ),
  SunshineConfigGroup(
    id: 'amd',
    title: 'AMF（AMD）',
    description: 'AMD 显卡的硬件编码参数。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'amd_usage', label: '编码用途', description: '低延迟、转码或摄像头等预设用途。', kind: SunshineFieldKind.choice, options: AmdUsage.values),
      SunshineFieldSpec(key: 'amd_rc', label: '码率控制模式', description: '决定码率如何随画面变化。', kind: SunshineFieldKind.choice, options: AmdRcMode.values),
      SunshineFieldSpec(key: 'amd_enforce_hrd', label: '强制 HRD 码率约束', description: '严格遵循 HRD 缓冲区约束。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'amd_max_au_size', label: '单个 AU 最大字节数', description: '-1 表示不限制。', kind: SunshineFieldKind.integer, min: -1),
      SunshineFieldSpec(key: 'amd_quality', label: '质量档', description: '偏向速度还是偏向画质。', kind: SunshineFieldKind.choice, options: AmdQuality.values),
      SunshineFieldSpec(key: 'amd_preanalysis', label: '预分析', description: '编码前先分析画面，提升低码率画质。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'amd_vbaq', label: 'VBAQ 自适应量化', description: '按画面复杂度分配码率。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'amd_coder', label: '熵编码方式', description: 'CABAC 画质更好，CAVLC 兼容性更好。', kind: SunshineFieldKind.choice, options: EntropyCoder.values),
    ],
  ),
  SunshineConfigGroup(
    id: 'videotoolbox',
    title: 'VideoToolbox（macOS）',
    description: 'macOS 平台的硬件编码参数。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'vt_coder', label: '熵编码方式', description: 'CABAC 画质更好，CAVLC 兼容性更好。', kind: SunshineFieldKind.choice, options: EntropyCoder.values),
      SunshineFieldSpec(key: 'vt_realtime', label: '实时编码', description: '优先保证低延迟。', kind: SunshineFieldKind.boolean),
    ],
  ),
  SunshineConfigGroup(
    id: 'vaapi',
    title: 'VAAPI（Linux）',
    description: 'Linux 平台通过 VAAPI 的硬件编码参数。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'vaapi_quality', label: '质量档', description: '偏向速度还是偏向画质。', kind: SunshineFieldKind.choice, options: VaapiQuality.values),
      SunshineFieldSpec(key: 'vaapi_rc', label: '码率控制模式', description: '决定码率如何随画面变化。', kind: SunshineFieldKind.choice, options: VaapiRcMode.values),
      SunshineFieldSpec(key: 'vaapi_blbrc', label: '基于码率的码率控制', description: '按实际码率反馈调整编码。', kind: SunshineFieldKind.boolean),
      SunshineFieldSpec(key: 'vaapi_strict_rc_buffer', label: '严格码率缓冲约束', description: '严格遵循码率缓冲区上限。', kind: SunshineFieldKind.boolean),
    ],
  ),
  SunshineConfigGroup(
    id: 'vulkan',
    title: 'Vulkan 视频编码',
    description: '跨平台 Vulkan 视频编码参数。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'vk_tune', label: '调优档', description: '0 驱动决定、1 hq、2 ll（默认）、3 ull、4 lossless。', kind: SunshineFieldKind.integer, min: 0, max: 4),
      SunshineFieldSpec(key: 'vk_rc_mode', label: '码率控制模式', description: '0 auto、1 CQP、2 CBR（默认）、4 VBR，没有 3。', kind: SunshineFieldKind.integer, min: 0, max: 4),
      SunshineFieldSpec(key: 'vk_quality', label: '质量档', description: '偏向速度还是偏向画质。', kind: SunshineFieldKind.choice, options: VkQuality.values),
    ],
  ),
  SunshineConfigGroup(
    id: 'software',
    title: '软件编码',
    description: 'SVT-AV1 软件编码参数。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'sw_preset', label: 'SVT-AV1 速度预设', description: '越慢画质越好。', kind: SunshineFieldKind.choice, options: SwPreset.values),
      SunshineFieldSpec(key: 'sw_tune', label: '调优参数', description: '常用 zerolatency。', kind: SunshineFieldKind.text, placeholder: 'zerolatency'),
    ],
  ),
  SunshineConfigGroup(
    id: 'legacy',
    title: '旧版遗留（当前版本不生效）',
    description: 'Sunshine 早期分支留下的键，当前版本不生效，仅兼容保留并原样写回。',
    fields: <SunshineFieldSpec>[
      SunshineFieldSpec(key: 'resolutions', label: '分辨率列表', description: '旧版遗留键，当前版本不生效，仅兼容保留。', kind: SunshineFieldKind.stringList, deprecated: true, placeholder: '[1280x720,1920x1080]'),
      SunshineFieldSpec(key: 'fps', label: '帧率列表', description: '旧版遗留键，当前版本不生效，仅兼容保留。', kind: SunshineFieldKind.intList, deprecated: true, placeholder: '[60,90,120]'),
      SunshineFieldSpec(key: 'display_device_prep', label: '显示设备准备方式', description: '与 dd_configuration_option 同义，当前版本不生效，仅兼容保留。', kind: SunshineFieldKind.choice, options: DdConfigurationOption.values, deprecated: true),
      SunshineFieldSpec(key: 'usb_forwarding_enabled', label: 'USB 转发开关', description: '旧版遗留键，当前版本不生效，仅兼容保留。', kind: SunshineFieldKind.boolean, deprecated: true),
      SunshineFieldSpec(key: 'setup_wizard_completed', label: '设置向导完成标记', description: '旧版遗留键，当前版本不生效，仅兼容保留。', kind: SunshineFieldKind.boolean, deprecated: true),
      SunshineFieldSpec(key: 'widget_token_configured', label: 'Widget 令牌标记', description: '旧版遗留键，当前版本不生效，仅兼容保留。', kind: SunshineFieldKind.boolean, deprecated: true),
    ],
  ),
];

/// 打平后的全部字段（按分组顺序）。
final List<SunshineFieldSpec> sunshineAllFields = <SunshineFieldSpec>[
  for (final SunshineConfigGroup group in sunshineConfigGroups) ...group.fields,
];

/// 按配置键查字段元数据；不存在返回 null。
SunshineFieldSpec? sunshineFieldByKey(String key) {
  for (final SunshineFieldSpec field in sunshineAllFields) {
    if (field.key == key) return field;
  }
  return null;
}

/// 按配置键查所属分组；不存在返回 null。
SunshineConfigGroup? sunshineGroupByKey(String key) {
  for (final SunshineConfigGroup group in sunshineConfigGroups) {
    for (final SunshineFieldSpec field in group.fields) {
      if (field.key == key) return group;
    }
  }
  return null;
}

/// 全部配置键（按分组顺序）。
List<String> get sunshineConfigKeys =>
    sunshineAllFields.map((SunshineFieldSpec field) => field.key).toList(growable: false);

/// 旧版遗留键在界面上统一显示的提示。
const String sunshineLegacyNotice = '当前版本不生效，仅兼容保留';

