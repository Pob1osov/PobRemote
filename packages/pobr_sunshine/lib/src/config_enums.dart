import 'codec.dart';

/// HEVC 宣告模式（键 `hevc_mode`，config.cpp:1664，取值 0-3）。
enum HevcMode implements ConfigEnum {
  auto('0', '自动：按编码器能力决定（默认，推荐）'),
  disabled('1', '不宣告 HEVC：仅使用 H.264'),
  main('2', '宣告 HEVC Main：支持 8bit'),
  main10('3', '宣告 HEVC Main10：8bit + HDR 10bit');

  const HevcMode(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析，未知值返回 `null`（由调用方当作“未设置”）。
  static HevcMode? fromWire(Object? raw) => configEnumFrom(HevcMode.values, raw);
}

/// AV1 宣告模式（键 `av1_mode`，config.cpp:1665，取值 0-3）。
enum Av1Mode implements ConfigEnum {
  auto('0', '自动：按编码器能力决定（默认，推荐）'),
  disabled('1', '不宣告 AV1'),
  main('2', '宣告 AV1 Main：8bit'),
  main10('3', '宣告 AV1 Main：8bit + 10bit（HDR）');

  const Av1Mode(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static Av1Mode? fromWire(Object? raw) => configEnumFrom(Av1Mode.values, raw);
}

/// MPEG-2 宣告模式（键 `mpeg2_mode`，config.cpp:1666，取值 0-2）。
enum Mpeg2Mode implements ConfigEnum {
  auto('0', '自动：保持现代编码器自动选择且不宣告 MPEG-2（默认）'),
  disabled('1', '不宣告 MPEG-2'),
  enabled('2', '编码器探测成功后宣告 MPEG-2/H.262');

  const Mpeg2Mode(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static Mpeg2Mode? fromWire(Object? raw) => configEnumFrom(Mpeg2Mode.values, raw);
}

/// H.263+ 宣告模式（键 `h263p_mode`，config.cpp:1667，取值 0-2）。
enum H263pMode implements ConfigEnum {
  auto('0', '自动：保持现代编码器自动选择且不宣告 H.263+（默认）'),
  disabled('1', '不宣告 H.263+'),
  enabled('2', '编码器探测成功后宣告 H.263+');

  const H263pMode(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static H263pMode? fromWire(Object? raw) => configEnumFrom(H263pMode.values, raw);
}

/// NVENC 两次编码模式（键 `nvenc_twopass`，config.cpp:80-93）。
enum NvencTwopass implements ConfigEnum {
  disabled('disabled', '关闭两次编码：最快，画质最低'),
  quarterRes('quarter_res', '四分之一分辨率搜索：默认，画质与速度平衡'),
  fullRes('full_res', '全分辨率搜索：最慢，画质最好');

  const NvencTwopass(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static NvencTwopass? fromWire(Object? raw) => configEnumFrom(NvencTwopass.values, raw);
}

/// NVENC 分块编码模式（键 `nvenc_split_encode`，config.cpp:101-114）。
enum NvencSplitEncode implements ConfigEnum {
  disabled('disabled', '禁用分块编码'),
  driverDecides('driver_decides', '由驱动决定（默认）'),
  enabled('enabled', '启用分块编码：多 GPU 时提升吞吐');

  const NvencSplitEncode(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static NvencSplitEncode? fromWire(Object? raw) =>
      configEnumFrom(NvencSplitEncode.values, raw);
}

/// 软件编码器（SVT-AV1 / x264）速度预设（键 `sw_preset`，config.cpp:560-579）。
///
/// 注意：写入文件的是**名字**，Sunshine 内部再映射成 SVT-AV1 的 1-12 级；
/// 未知名字会被当成 `superfast`。
enum SwPreset implements ConfigEnum {
  veryslow('veryslow', '极慢（SVT-AV1 1 级，画质最好）'),
  slower('slower', '较慢（SVT-AV1 2 级）'),
  slow('slow', '慢（SVT-AV1 4 级）'),
  medium('medium', '中等（SVT-AV1 5 级）'),
  fast('fast', '快（SVT-AV1 7 级）'),
  faster('faster', '较快（SVT-AV1 9 级）'),
  veryfast('veryfast', '很快（SVT-AV1 10 级）'),
  superfast('superfast', '超快（SVT-AV1 11 级，默认）'),
  ultrafast('ultrafast', '极快（SVT-AV1 12 级，画质最低）');

  const SwPreset(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static SwPreset? fromWire(Object? raw) => configEnumFrom(SwPreset.values, raw);
}

/// Intel QSV 预设（键 `qsv_preset`，config.cpp:358-400）。
enum QsvPreset implements ConfigEnum {
  veryslow('veryslow', '极慢（画质最好）'),
  slower('slower', '较慢'),
  slow('slow', '慢'),
  medium('medium', '中等（默认）'),
  fast('fast', '快'),
  faster('faster', '较快'),
  veryfast('veryfast', '极快（速度最快）');

  const QsvPreset(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static QsvPreset? fromWire(Object? raw) => configEnumFrom(QsvPreset.values, raw);
}

/// 熵编码方式（QSV / AMD / VideoToolbox 的 `*_coder` 键共用同一套取值）。
///
/// Sunshine 同时接受缩写：`ac` = cabac，`vlc` = cavlc（config.cpp:408-419）。
enum EntropyCoder implements ConfigEnum {
  auto('auto', '自动（默认，由编码器决定）'),
  cabac('cabac', 'CABAC：压缩率更高，计算稍重'),
  cavlc('cavlc', 'CAVLC：低复杂度熵编码');

  const EntropyCoder(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析，兼容 `ac` / `vlc` 缩写。
  static EntropyCoder? fromWire(Object? raw) {
    switch (raw?.toString().trim().toLowerCase()) {
      case 'auto':
        return EntropyCoder.auto;
      case 'cabac':
      case 'ac':
        return EntropyCoder.cabac;
      case 'cavlc':
      case 'vlc':
        return EntropyCoder.cavlc;
    }
    return null;
  }
}

/// AMD 编码器质量档（键 `amd_quality`，config.cpp:269-282）。
enum AmdQuality implements ConfigEnum {
  balanced('balanced', '平衡（默认）'),
  quality('quality', '偏画质'),
  speed('speed', '偏速度');

  const AmdQuality(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static AmdQuality? fromWire(Object? raw) => configEnumFrom(AmdQuality.values, raw);
}

/// AMD 码率控制模式（键 `amd_rc`，config.cpp:292-306）。
enum AmdRcMode implements ConfigEnum {
  cbr('cbr', 'CBR：固定码率'),
  cqp('cqp', 'CQP：固定量化参数'),
  vbrLatency('vbr_latency', 'VBR 低延迟（默认）'),
  vbrPeak('vbr_peak', 'VBR 峰值受限');

  const AmdRcMode(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static AmdRcMode? fromWire(Object? raw) => configEnumFrom(AmdRcMode.values, raw);
}

/// AMD 编码用途（键 `amd_usage`，config.cpp:316-331）。
enum AmdUsage implements ConfigEnum {
  lowlatency('lowlatency', '低延迟'),
  lowlatencyHighQuality('lowlatency_high_quality', '低延迟 + 高画质'),
  transcoding('transcoding', '转码'),
  ultralowlatency('ultralowlatency', '超低延迟（默认）'),
  webcam('webcam', '摄像头');

  const AmdUsage(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static AmdUsage? fromWire(Object? raw) => configEnumFrom(AmdUsage.values, raw);
}

/// VAAPI 质量档（键 `vaapi_quality`，config.cpp:435-476）。
enum VaapiQuality implements ConfigEnum {
  auto('auto', '自动（默认）'),
  speed('speed', '偏速度'),
  balanced('balanced', '平衡'),
  quality('quality', '偏画质');

  const VaapiQuality(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static VaapiQuality? fromWire(Object? raw) =>
      configEnumFrom(VaapiQuality.values, raw);
}

/// VAAPI 码率控制模式（键 `vaapi_rc`，config.cpp:445-501）。
enum VaapiRcMode implements ConfigEnum {
  auto('auto', '自动（默认）'),
  avbr('avbr', 'AVBR：自适应可变码率'),
  cbr('cbr', 'CBR：固定码率'),
  cqp('cqp', 'CQP：固定量化参数'),
  icq('icq', 'ICQ：智能恒定质量'),
  qvbr('qvbr', 'QVBR：质量约束可变码率'),
  vbr('vbr', 'VBR：可变码率');

  const VaapiRcMode(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static VaapiRcMode? fromWire(Object? raw) =>
      configEnumFrom(VaapiRcMode.values, raw);
}

/// Vulkan 视频编码质量档（键 `vk_quality`，config.cpp:1761-1768）。
enum VkQuality implements ConfigEnum {
  speed('speed', '偏速度（1 级）'),
  balanced('balanced', '平衡（2 级，默认）'),
  quality('quality', '偏画质（3 级）');

  const VkQuality(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static VkQuality? fromWire(Object? raw) => configEnumFrom(VkQuality.values, raw);
}

/// 显示设备准备/校验模式（键 `dd_configuration_option`，config.cpp:589-604）。
///
/// 仅在 Windows 上生效；本机旧版配置里的 `display_device_prep` 也用同一套取值。
enum DdConfigurationOption implements ConfigEnum {
  disabled('disabled', '禁用：不校验也不修改显示设备（默认）'),
  verifyOnly('verify_only', '仅校验：配置不匹配时报警但不修改'),
  ensureActive('ensure_active', '确保显示设备处于启用状态'),
  ensurePrimary('ensure_primary', '确保使用主显示器'),
  ensureOnlyDisplay('ensure_only_display', '确保仅保留一块显示设备（会关闭其它屏）');

  const DdConfigurationOption(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static DdConfigurationOption? fromWire(Object? raw) =>
      configEnumFrom(DdConfigurationOption.values, raw);
}

/// 显示分辨率策略（键 `dd_resolution_option`，config.cpp:612-627）。
enum DdResolutionOption implements ConfigEnum {
  disabled('disabled', '禁用：不修改分辨率'),
  automatic('auto', '自动：使用客户端请求的分辨率（默认）'),
  manual('manual', '手动：使用 `dd_manual_resolution` 指定的分辨率');

  const DdResolutionOption(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static DdResolutionOption? fromWire(Object? raw) =>
      configEnumFrom(DdResolutionOption.values, raw);
}

/// 刷新率策略（键 `dd_refresh_rate_option`，config.cpp:635-650）。
enum DdRefreshRateOption implements ConfigEnum {
  disabled('disabled', '禁用：不修改刷新率'),
  automatic('auto', '自动：使用客户端请求的刷新率（默认）'),
  manual('manual', '手动：使用 `dd_manual_refresh_rate` 指定的刷新率');

  const DdRefreshRateOption(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static DdRefreshRateOption? fromWire(Object? raw) =>
      configEnumFrom(DdRefreshRateOption.values, raw);
}

/// HDR 策略（键 `dd_hdr_option`，config.cpp:658-672）。
enum DdHdrOption implements ConfigEnum {
  disabled('disabled', '禁用：不修改 HDR 状态'),
  automatic('auto', '自动：跟随客户端请求（默认）');

  const DdHdrOption(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static DdHdrOption? fromWire(Object? raw) =>
      configEnumFrom(DdHdrOption.values, raw);
}

/// Web UI / API 允许的来源网段（键 `origin_web_ui_allowed`，config.cpp:1819）。
enum OriginWebUiAllowed implements ConfigEnum {
  pc('pc', '仅本机'),
  lan('lan', '局域网（默认）'),
  wan('wan', '任意网络（不推荐，暴露到公网）');

  const OriginWebUiAllowed(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static OriginWebUiAllowed? fromWire(Object? raw) =>
      configEnumFrom(OriginWebUiAllowed.values, raw);
}

/// 监听地址族（键 `address_family`，config.cpp:1944；只接受 ipv4 或 both）。
enum SunshineAddressFamily implements ConfigEnum {
  ipv4('ipv4', '仅 IPv4（默认）'),
  both('both', 'IPv4 + IPv6');

  const SunshineAddressFamily(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static SunshineAddressFamily? fromWire(Object? raw) =>
      configEnumFrom(SunshineAddressFamily.values, raw);
}

/// 串流加密模式（键 `lan_encryption_mode` / `wan_encryption_mode`，config.h:252-260）。
enum EncryptionMode implements ConfigEnum {
  never('0', '不加密（默认局域网）'),
  opportunistic('1', '机会式加密：客户端支持就加密（默认广域网）'),
  mandatory('2', '强制加密');

  const EncryptionMode(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析（配置文件里是数字 0/1/2）。
  static EncryptionMode? fromWire(Object? raw) =>
      configEnumFrom(EncryptionMode.values, raw);
}

/// 虚拟手柄驱动方案（键 `gamepad_driver`，config.cpp:1903，config.h:42-45）。
enum GamepadDriver implements ConfigEnum {
  all('all', '全部：按应用需要自动选择'),
  virtualhid('virtualhid', 'VirtualHID：免安装驱动，推荐'),
  vigembus('vigembus', 'ViGEmBus：需要先安装驱动'),
  none('none', '不使用虚拟手柄');

  const GamepadDriver(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static GamepadDriver? fromWire(Object? raw) =>
      configEnumFrom(GamepadDriver.values, raw);
}

/// 日志级别（键 `min_log_level`，config.cpp:1979-2004）。
///
/// Sunshine 同时接受名字与单个数字字符（`0`-`6`）。
enum MinLogLevel implements ConfigEnum {
  verbose('0', 'verbose：最详细'),
  debug('1', 'debug：调试'),
  info('2', 'info：常规信息（默认）'),
  warning('3', 'warning：警告'),
  error('4', 'error：错误'),
  fatal('5', 'fatal：致命错误'),
  none('6', 'none：完全静默');

  const MinLogLevel(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析：Sunshine 同时接受名字（`debug`）与数字（`1`），
  /// 两种写法都映射到同一个枚举值。
  static MinLogLevel? fromWire(Object? raw) {
    if (raw == null) return null;
    final String text = raw.toString().trim().toLowerCase();
    if (text.isEmpty) return null;
    for (final MinLogLevel value in MinLogLevel.values) {
      if (value.name.toLowerCase() == text) return value;
    }
    return configEnumFrom(MinLogLevel.values, text);
  }
}

/// 界面语言（键 `locale`，config.cpp:1954-1977，白名单共 22 项）。
enum SunshineLocale implements ConfigEnum {
  bg('bg', '保加利亚语'),
  cs('cs', '捷克语'),
  de('de', '德语'),
  en('en', '英语（默认）'),
  enGb('en_GB', '英语（英国）'),
  enUs('en_US', '英语（美国）'),
  es('es', '西班牙语'),
  fr('fr', '法语'),
  hu('hu', '匈牙利语'),
  it('it', '意大利语'),
  ja('ja', '日语'),
  ko('ko', '韩语'),
  pl('pl', '波兰语'),
  pt('pt', '葡萄牙语'),
  ptBr('pt_BR', '葡萄牙语（巴西）'),
  ru('ru', '俄语'),
  sv('sv', '瑞典语'),
  tr('tr', '土耳其语'),
  uk('uk', '乌克兰语'),
  vi('vi', '越南语'),
  zh('zh', '中文（简体）'),
  zhTw('zh_TW', '中文（繁体）');

  const SunshineLocale(this.wire, this.label);

  @override
  final String wire;
  @override
  final String label;

  /// 从配置文件原文解析。
  static SunshineLocale? fromWire(Object? raw) =>
      configEnumFrom(SunshineLocale.values, raw);
}
